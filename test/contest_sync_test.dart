import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:contest_tracker/core/utils/platform_utils.dart';
import 'package:contest_tracker/data/models/contest.dart';
import 'package:contest_tracker/data/models/notification_settings.dart';
import 'package:contest_tracker/data/models/user_profile.dart';
import 'package:contest_tracker/data/repositories/contest_repository.dart';
import 'package:contest_tracker/data/services/codechef_service.dart';
import 'package:contest_tracker/data/services/codeforces_service.dart';
import 'package:contest_tracker/data/services/leetcode_service.dart';
import 'package:contest_tracker/data/services/notification_service.dart';
import 'package:contest_tracker/main.dart';
import 'package:contest_tracker/providers/contest_provider.dart';
import 'package:contest_tracker/providers/profile_provider.dart';
import 'package:contest_tracker/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_notifications_platform_interface/flutter_local_notifications_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class _Notifications extends Fake implements FlutterLocalNotificationsPlugin {
  final scheduled = <int, PendingNotificationRequest>{};
  bool fail = false;

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() => null;
  @override
  Future<List<PendingNotificationRequest>>
  pendingNotificationRequests() async => scheduled.values.toList();
  @override
  Future<void> cancel(int id, {String? tag}) async {
    scheduled.remove(id);
  }

  @override
  Future<void> zonedSchedule(
    int id,
    String? title,
    String? body,
    tz.TZDateTime scheduledDate,
    NotificationDetails notificationDetails, {
    required UILocalNotificationDateInterpretation
    uiLocalNotificationDateInterpretation,
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    if (fail) throw StateError('Cannot schedule');
    scheduled[id] = PendingNotificationRequest(id, title, body, payload);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Notifications plugin;
  late NotificationService notifications;
  late Contest contest;
  late ContestRepository repository;
  var offline = false;
  var empty = false;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    offline = empty = false;
    plugin = _Notifications();
    notifications = NotificationService.withPlugin(plugin);
    contest = Contest(
      id: 'cf_1',
      name: 'Round',
      platform: Platform.codeforces,
      startTime: DateTime.now().toUtc().add(const Duration(days: 2)),
      duration: const Duration(hours: 2),
      url: 'https://codeforces.com/contest/1',
    );
    final client = MockClient((req) async {
      if (offline) return http.Response('offline', 503);
      if (req.url.host == 'leetcode.com') {
        return http.Response('{"data":{"topTwoContests":[]}}', 200);
      }
      if (req.url.host == 'www.codechef.com') return http.Response('{}', 200);
      final row = {
        'name': 'Round',
        'id': 1,
        'startTimeSeconds': contest.startTime.millisecondsSinceEpoch ~/ 1000,
        'durationSeconds': 7200,
      };
      return http.Response(
        jsonEncode({
          'status': 'OK',
          'result': empty ? [] : [row, row],
        }),
        200,
      );
    });
    addTearDown(client.close);
    repository = ContestRepository(
      cfService: CodeforcesService(client: client),
      lcService: LeetCodeService(client: client),
      ccService: CodeChefService(client: client),
    );
  });
  ContestProvider provider() {
    final p = ContestProvider(
      repository: repository,
      notificationService: notifications,
    );
    addTearDown(p.dispose);
    return p;
  }

  testWidgets(
    'onboarding without handles schedules reminders and restores them on restart',
    (tester) async {
      const channel = MethodChannel("codeneo/contests");
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      Future<void> launch() async {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(
                create:
                    (_) => ContestProvider(
                      repository: repository,
                      notificationService: notifications,
                    ),
              ),
              ChangeNotifierProvider(create: (_) => ProfileProvider()),
              ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ],
            child: const ContestTrackerApp(),
          ),
        );
        await tester.pumpAndSettle();
      }

      await launch();
      final start = find.text('GET STARTED');
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.text('REGISTER NOW'), findsOneWidget);
      expect(plugin.scheduled, hasLength(6));
      await tester.pumpWidget(const SizedBox());
      plugin.scheduled.clear();
      offline = true;
      await launch();
      expect(find.text('REGISTER NOW'), findsOneWidget);
      expect(plugin.scheduled, hasLength(6));
      await tester.pumpWidget(const SizedBox());
    },
  );

  test('phase rolls over exactly at start and end', () {
    expect(contest.phaseAt(contest.startTime), ContestPhase.running);
    expect(contest.phaseAt(contest.endTime), ContestPhase.finished);
  });
  test(
    'first fetch schedules once, isolates invalid feeds and accepts valid empty lists',
    () async {
      final p = provider();
      await p.fetchContests();
      expect(p.failed, {Platform.codechef});
      expect(p.upcomingContests, hasLength(1));
      expect(plugin.scheduled, hasLength(6));
      expect(plugin.scheduled.values.first.payload, contest.url);
      await p.fetchContests();
      expect(plugin.scheduled, hasLength(6));
      empty = true;
      await p.fetchContests();
      expect(p.contests, isEmpty);
      expect(plugin.scheduled, isEmpty);
    },
  );
  test(
    'offline restart retains data, sync time, preferences and alarms',
    () async {
      final p = provider();
      await p.fetchContests();
      final ids = plugin.scheduled.keys.toSet();
      offline = true;
      final restored = provider();
      await restored.fetchContests();
      expect(restored.failed, Platform.values.toSet());
      expect(
        restored.updated(Platform.codeforces),
        p.updated(Platform.codeforces),
      );
      expect(restored.nextContest, contest);
      expect(plugin.scheduled.keys.toSet(), ids);
      await restored.toggleContestNotification(
        restored.nextContest!,
        NotificationSettings(),
      );
      expect(plugin.scheduled, isEmpty);
      final another = provider();
      await another.fetchContests();
      expect(another.nextContest!.notificationsEnabled, isFalse);
      expect(plugin.scheduled, isEmpty);
    },
  );
  test(
    'unknown feed keeps existing alarms until explicitly disabled',
    () async {
      plugin.scheduled[1] = PendingNotificationRequest(1, '', '', contest.url);
      plugin.scheduled[2] = PendingNotificationRequest(2, '', '', null);
      offline = true;
      final p = provider();
      await p.fetchContests();
      expect(plugin.scheduled.keys, contains(1));
      await p.rescheduleNotifications(
        NotificationSettings(codeforcesEnabled: false),
      );
      expect(plugin.scheduled.keys, [2]);
    },
  );
  test(
    'failure while replacing schedules leaves previous alarms intact',
    () async {
      plugin.scheduled[1] = PendingNotificationRequest(1, '', '', contest.url);
      plugin.fail = true;
      final p = provider();
      await p.fetchContests();
      expect(p.alertWarning, isNotNull);
      expect(plugin.scheduled.keys, [1]);
    },
  );
  test('offsets in the past and disabled platforms are skipped', () {
    final now = contest.startTime.subtract(const Duration(minutes: 45));
    final plan = planReminders([contest], NotificationSettings(), now);
    expect(plan.map((r) => r.offset), [
      const Duration(minutes: 30),
      Duration.zero,
    ]);
    expect(
      planReminders([contest], NotificationSettings(masterEnabled: false), now),
      isEmpty,
    );
    expect(
      planReminders(
        [contest],
        NotificationSettings(codeforcesEnabled: false),
        now,
      ),
      isEmpty,
    );
  });
  test('tap payloads only open contest links on supported hosts', () {
    expect(contestPlatform(contest.url), Platform.codeforces);
    expect(
      contestPlatform('https://www.codechef.com/START123'),
      Platform.codechef,
    );
    expect(
      contestPlatform('https://leetcode.com/contest/weekly-contest-1'),
      Platform.leetcode,
    );
    expect(
      contestPlatform('https://leetcode.com.example.org/contest/1'),
      isNull,
    );
    expect(contestPlatform('http://codeforces.com/contest/1'), isNull);
    expect(contestPlatform(null), isNull);
  });
  test(
    'rolling summary compares UTC windows and keeps rating changes separate',
    () {
      final now = DateTime.utc(2026, 1, 4, 12);
      final activity = ActivityData(
        submissionCalendar: {
          DateTime.utc(2025, 12, 28): 5,
          DateTime.utc(2025, 12, 29): 3,
          DateTime.utc(2026, 1, 4): 8,
        },
      );
      final changes = [
        for (final p in Platform.values)
          RatingChange(
            contestName: 'Round',
            contestId: 1,
            newRating: 1490,
            oldRating: 1500,
            rank: 12,
            timestamp: now,
            platform: p,
          ),
      ];
      final week = WeeklySummary(now, activity, changes);
      expect(week.activeDays, 2);
      expect(week.attempts, 11);
      expect(week.difference, 6);
      expect(week.contests, 3);
      expect(week.changes[Platform.codechef], -10);
      expect(WeeklySummary(now, null, []).attempts, isNull);
    },
  );
  test('profile cache survives restart but does not cross handles', () async {
    final prefs = await SharedPreferences.getInstance();
    final profile = UserProfile(
      platform: Platform.leetcode,
      handle: 'coder',
      currentRating: 1501,
    );
    await prefs.setString(
      'profile_v1_leetcode',
      jsonEncode({'profile': profile, 'history': []}),
    );
    final p = ProfileProvider(
      cache: prefs,
      lcService: LeetCodeService(
        client: MockClient((_) async => http.Response('', 503)),
      ),
    );
    addTearDown(p.dispose);
    p.setHandles({'leetcode': 'coder'});
    await p.fetchAllProfiles();
    expect(p.error, isNotNull);
    expect(p.getProfile(Platform.leetcode)?.currentRating, 1501);
    p.setHandles({'leetcode': 'other'});
    expect(p.profiles, isEmpty);
    expect(prefs.containsKey('profile_v1_leetcode'), isFalse);
  });
  test(
    'CodeChef handles extra classes and rejects non-profile responses',
    () async {
      var body = '<span data-id="0" class="extra rating-number"> 1723 </span>';
      final service = CodeChefService(
        client: MockClient((_) async => http.Response(body, 200)),
      );
      expect((await service.fetchUserProfile('test'))?.currentRating, 1723);
      body = '<h1>Unavailable</h1>';
      expect(await service.fetchUserProfile('test'), isNull);
    },
  );
}

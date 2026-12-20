import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:contest_tracker/core/theme/app_typography.dart';
import 'package:contest_tracker/core/utils/platform_utils.dart';
import 'package:contest_tracker/data/models/user_profile.dart';
import 'package:contest_tracker/data/services/codechef_service.dart';
import 'package:contest_tracker/data/services/codeforces_service.dart';
import 'package:contest_tracker/data/services/leetcode_service.dart';
import 'package:contest_tracker/providers/profile_provider.dart';
import 'package:contest_tracker/providers/settings_provider.dart';
import 'package:contest_tracker/screens/profile/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _LeetCode extends LeetCodeService {
  Completer<ActivityData?>? pending;
  final activity = ActivityData(
    submissionCalendar: {DateTime.utc(2026, 10, 15): 1},
  );

  @override
  Future<UserProfile?> fetchUserProfile(String username) async => UserProfile(
    platform: Platform.leetcode,
    handle: username,
    problemsSolved: 3,
    submissionStats: const SubmissionStats(accepted: 4, total: 5),
  );

  @override
  Future<({UserProfile? profile, List<RatingChange> history})> fetchContestInfo(
    String username,
  ) async => (
    profile: UserProfile(
      platform: Platform.leetcode,
      handle: username,
      currentRating: 1700,
    ),
    history: <RatingChange>[],
  );

  @override
  Future<ActivityData?> fetchActivityCalendar(
    String username, {
    int? year,
    DateTime? now,
  }) => pending?.future ?? Future.value(activity);
}

class _Codeforces extends CodeforcesService {
  @override
  Future<UserProfile?> fetchUserInfo(String handle) async =>
      UserProfile(platform: Platform.codeforces, handle: handle);

  @override
  Future<({int solved, SubmissionStats stats, ActivityData activity})?>
  fetchSubmissionSummary(String handle) async => (
    solved: 1,
    stats: const SubmissionStats(accepted: 1, total: 15),
    activity: ActivityData(
      submissionCalendar: {
        DateTime.utc(2026, 10, 15): 3,
        DateTime.utc(2026, 10, 14): 2,
      },
    ),
  );

  @override
  Future<List<RatingChange>> fetchRatingHistory(String handle) async => [];
}

class _CodeChef extends CodeChefService {
  @override
  Future<SubmissionStats?> fetchSubmissionStats(
    String handle, {
    Duration budget = const Duration(seconds: 29),
  }) async => const SubmissionStats(accepted: 3, total: 4);

  @override
  Future<({UserProfile profile, List<RatingChange> history})>
  fetchProfileDetails(String handle) async => (
    profile: UserProfile(
      platform: Platform.codechef,
      handle: handle,
      problemsSolved: 44,
      activityData: ActivityData(
        submissionCalendar: {DateTime.utc(2026, 10, 15): 2},
      ),
    ),
    history: <RatingChange>[],
  );
}

const _profileHtml = """
<h3>Total Problems Solved: 50</h3>
<script>
var userDailySubmissionsStats = [{"date":"2026-12-20","value":3}];
var all_rating = [{"rating":"1655","end_date":"2026-12-19","name":"Round"}];
</script>
""";

void main() {
  test(
    'unchanged verified totals survive repeated refreshes and restart, then expire',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var documents = 0;
      var listings = 0;
      var activity = 3;
      final client = MockClient((request) async {
        if (request.url.path.startsWith('/users/')) {
          documents++;
          return http.Response(
            _profileHtml.replaceFirst('"value":3', '"value":$activity'),
            200,
          );
        }
        listings++;
        return http.Response('{"max_page":0,"content":"<table></table>"}', 200);
      });
      addTearDown(client.close);
      ProfileProvider start() {
        final p = ProfileProvider(
          cache: prefs,
          ccService: CodeChefService(client: client),
        )..setHandles({'codechef': 'coder'});
        addTearDown(p.dispose);
        return p;
      }

      var p = start();
      await p.fetchAllProfiles();
      expect(p.usingSavedCodeChefTotals, isFalse);
      await p.fetchAllProfiles();
      expect(p.usingSavedCodeChefTotals, isTrue);
      p = start();
      await p.fetchAllProfiles();
      expect(documents, 3);
      expect(listings, 1);
      expect(p.error, isNull);
      activity++;
      await p.fetchAllProfiles();
      expect(listings, 2);
      expect(p.usingSavedCodeChefTotals, isFalse);
      final stored = jsonDecode(prefs.getString('profile_v1_codechef')!);
      stored['profile']['submissionStats']['checkedAt'] =
          DateTime.now()
              .subtract(const Duration(minutes: 11))
              .toIso8601String();
      await prefs.setString('profile_v1_codechef', jsonEncode(stored));
      p = start();
      await p.fetchAllProfiles();
      expect(listings, 3);
      p.setHandles({'codechef': 'other'});
      await p.fetchAllProfiles();
      expect(listings, 4);
    },
  );

  test(
    '429 on the second page keeps complete totals and backs off across restarts',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var requests = 0;
      var documents = 0;
      var limited = false;
      final client = MockClient((request) async {
        if (request.url.path.startsWith('/users/')) {
          documents++;
          return http.Response(
            _profileHtml.replaceFirst('50', limited ? '51' : '50'),
            200,
          );
        }
        requests++;
        final page = request.url.queryParameters['page'];
        if (limited && page == '1') return http.Response('slow down', 429);
        return http.Response(
          jsonEncode({
            'max_page': 3,
            'content': """<table><tr><td><span title="accepted"></span>
        <a href="/viewsolution/1$page">View</a></td></tr></table>""",
          }),
          200,
        );
      });
      addTearDown(client.close);
      ProfileProvider start() {
        final p = ProfileProvider(
          cache: prefs,
          ccService: CodeChefService(client: client),
        )..setHandles({'codechef': 'coder'});
        addTearDown(p.dispose);
        return p;
      }

      var p = start();
      await p.fetchAllProfiles();
      expect(requests, 3);
      limited = true;
      await p.fetchAllProfiles();
      expect(requests, 5);
      expect(p.totalSolved, 51);
      expect(p.submissionStats?.total, 3);
      expect(p.usingSavedCodeChefTotals, isTrue);
      expect(p.error, contains('rate limited'));
      p = start();
      await p.fetchAllProfiles();
      expect(documents, 3);
      expect(requests, 5);
      expect(p.error, contains('rate limited'));
      expect(p.submissionStats?.total, 3);
      await prefs.setString(
        'codechef_submission_retry_at',
        DateTime.now().subtract(const Duration(seconds: 1)).toIso8601String(),
      );
      p = start();
      limited = false;
      await p.fetchAllProfiles();
      expect(requests, 8);
      expect(p.error, isNull);
      expect(p.usingSavedCodeChefTotals, isFalse);
    },
  );

  test(
    'one profile document per refresh, with independent submission failure and recovery',
    () async {
      var documents = 0;
      var failPage = false;
      final client = MockClient((request) async {
        if (request.url.path.startsWith('/users/')) {
          documents++;
          return http.Response(
            _profileHtml.replaceFirst('50', '${50 + documents}'),
            200,
          );
        }
        final page = request.url.queryParameters['page'];
        if (failPage && page == '1') return http.Response('unavailable', 403);
        return http.Response(
          jsonEncode({
            'max_page': 2,
            'content': """<table><tr><td><span title="accepted"></span>
        <a href="/viewsolution/1$page">View</a></td></tr></table>""",
          }),
          200,
        );
      });
      addTearDown(client.close);
      final provider = ProfileProvider(
        ccService: CodeChefService(client: client),
      )..setHandles({'codechef': 'coder'});
      addTearDown(provider.dispose);
      await Future.wait([
        provider.fetchAllProfiles(),
        provider.fetchAllProfiles(),
      ]);
      expect(documents, 1);
      expect(provider.history.single.newRating, 1655);
      expect(provider.submissionStats?.total, 2);
      expect(provider.error, isNull);
      failPage = true;
      await provider.fetchAllProfiles();
      expect(documents, 2);
      expect(provider.totalSolved, 52);
      expect(provider.submissionStats?.total, 2);
      expect(provider.error, contains('CodeChef submission totals'));
      failPage = false;
      await provider.fetchAllProfiles();
      expect(provider.error, isNull);
      expect(provider.totalSolved, 53);
    },
  );

  testWidgets(
    'refresh failure is visible by the bottom button and the pull indicator',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final response = Completer<http.Response>();
      var requests = 0;
      var recovered = false;
      final client = MockClient((request) async {
        requests++;
        if (!recovered) return response.future;
        if (request.url.path.startsWith('/users/')) {
          return http.Response(_profileHtml, 200);
        }
        return http.Response('{"max_page":0,"content":"<table></table>"}', 200);
      });
      addTearDown(client.close);
      final provider = ProfileProvider(
        ccService: CodeChefService(client: client),
      )..setHandles({'codechef': 'coder'});
      final settings = SettingsProvider();
      addTearDown(provider.dispose);
      addTearDown(settings.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: const MaterialApp(home: Scaffold(body: ProfileScreen())),
        ),
      );
      final button = find.text('REFRESH DATA');
      final scroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(button, 300, scrollable: scroll);
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -250),
        500,
      );
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      expect(find.text('REFRESHING…'), findsOneWidget);
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull,
      );
      response.complete(http.Response('slow down', 429));
      await tester.pumpAndSettle();
      expect(requests, 1);
      final warning = find.textContaining('CodeChef profile (rate limited)');
      expect(warning.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(warning).dy,
        lessThan(tester.getTopLeft(button).dy),
      );
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 2000),
        2000,
      );
      await tester.pumpAndSettle();
      expect(warning.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(warning).dy,
        lessThan(tester.getTopLeft(find.text('ACROSS PLATFORMS')).dy),
      );
      recovered = true;
      await tester.scrollUntilVisible(button, 300, scrollable: scroll);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(warning, findsNothing);
      expect(provider.error, isNull);
      expect(provider.totalSolved, 50);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'profile displays weighted acceptance with the contributing platforms',
    (tester) async {
      AppTypography.labelSmall = const TextStyle(fontSize: 11);
      AppTypography.labelMedium = const TextStyle(fontSize: 12);
      AppTypography.labelLarge = const TextStyle(fontSize: 14);
      AppTypography.bodySmall = const TextStyle(fontSize: 12);
      AppTypography.displayMedium = const TextStyle(fontSize: 44);
      AppTypography.headlineSmall = const TextStyle(fontSize: 24);
      AppTypography.statLabel = const TextStyle(fontSize: 10);
      AppTypography.statNumberMedium = const TextStyle(fontSize: 32);
      AppTypography.titleLarge = const TextStyle(fontSize: 22);
      final provider = ProfileProvider(
        lcService: _LeetCode(),
        cfService: _Codeforces(),
        ccService: _CodeChef(),
      );
      final settings = SettingsProvider();
      addTearDown(provider.dispose);
      addTearDown(settings.dispose);
      provider.setHandles({
        'leetcode': 'coder',
        'codeforces': 'coder',
        'codechef': 'coder',
      });
      await provider.fetchAllProfiles();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: const MaterialApp(home: Scaffold(body: ProfileScreen())),
        ),
      );
      await tester.scrollUntilVisible(
        find.text('TOTAL SUBMISSIONS'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('33.3%'), findsOneWidget);
      expect(
        find.text('Submission stats: LeetCode, Codeforces, CodeChef'),
        findsOneWidget,
      );
      expect(find.text('24'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'profile merge preserves attempts and aggregate acceptance is weighted',
    () async {
      final provider = ProfileProvider(
        lcService: _LeetCode(),
        cfService: _Codeforces(),
        ccService: _CodeChef(),
      );
      addTearDown(provider.dispose);
      provider.setHandles({
        'leetcode': 'coder',
        'codeforces': 'coder',
        'codechef': 'coder',
      });
      await provider.fetchAllProfiles();
      expect(provider.getProfile(Platform.leetcode)!.currentRating, 1700);
      expect(provider.getProfile(Platform.leetcode)!.submissionStats!.total, 5);
      expect(provider.totalSolved, 48);
      expect(provider.submissionStats!.total, 24);
      expect(provider.submissionStats!.acceptanceRate, closeTo(33.333, 0.001));
      expect(
        provider.activityData!.submissionCalendar[DateTime.utc(2026, 10, 15)],
        6,
      );
      expect(
        provider.activityData!.submissionCalendar[DateTime.utc(2026, 10, 14)],
        2,
      );
      expect(provider.activityData!.totalActiveDays, 2);
      expect(provider.activityPlatforms, unorderedEquals(Platform.values));
      expect(
        provider.submissionProfiles.map((profile) => profile.platform),
        unorderedEquals(Platform.values),
      );
    },
  );

  test('removing a handle clears its activity and submission stats', () async {
    final provider = ProfileProvider(lcService: _LeetCode());
    addTearDown(provider.dispose);
    provider.setHandles({'leetcode': 'old'});
    await provider.fetchAllProfiles();
    expect(provider.activityData, isNotNull);
    provider.setHandles({});
    await provider.fetchAllProfiles();
    expect(provider.activityData, isNull);
    expect(provider.profiles, isEmpty);
    expect(provider.submissionStats, isNull);
  });

  test(
    'a pending response cannot restore the previous account heatmap',
    () async {
      final service = _LeetCode()..pending = Completer<ActivityData?>();
      final provider = ProfileProvider(lcService: service);
      addTearDown(provider.dispose);
      provider.setHandles({'leetcode': 'old'});
      final request = provider.fetchAllProfiles();
      await Future<void>.delayed(Duration.zero);
      provider.setHandles({'leetcode': 'new'});
      service.pending!.complete(service.activity);
      await request;
      expect(provider.activityData, isNull);
      expect(provider.profiles, isEmpty);
    },
  );
}

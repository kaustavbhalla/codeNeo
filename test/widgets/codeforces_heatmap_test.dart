import 'dart:convert';
import 'package:contest_tracker/core/utils/platform_utils.dart';
import 'package:contest_tracker/data/models/codeforces_activity.dart';
import 'package:contest_tracker/data/models/heatmap_snapshot.dart';
import 'package:contest_tracker/data/models/user_profile.dart';
import 'package:contest_tracker/data/services/codeforces_service.dart';
import 'package:contest_tracker/providers/profile_provider.dart';
import 'package:contest_tracker/widgets/activity_heatmap.dart';
import 'package:contest_tracker/widgets/profile_activity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

CodeforcesEvent event(DateTime instant, String? key) =>
    CodeforcesEvent(instant.millisecondsSinceEpoch ~/ 1000, key);

void main() {
  final today = DateTime.utc(2026, 12, 20);
  final previous = today.subtract(const Duration(days: 1));
  final rows = [
    event(DateTime.utc(2026, 12, 19, 20, 59), '1-A'),
    event(DateTime.utc(2026, 12, 19, 21), '1-A'),
    event(DateTime.utc(2026, 12, 19, 22), '1-A'),
    event(today, '1-B'),
    event(DateTime.utc(2026, 12, 18), null),
    event(DateTime.utc(2026, 11, 20), '2-D'),
  ];
  final calendar = CodeforcesCalendar(rows, HeatmapZone.public);
  final snapshot = HeatmapSnapshot(
    activity: ActivityData(submissionCalendar: calendar.submissions),
    zone: HeatmapZone.public,
    platform: Platform.codeforces,
    codeforces: calendar,
  );

  test(
    'local midnight and public midnight have independent day boundaries',
    () {
      expect(
        HeatmapZone.local.date(DateTime(2026, 12, 20, 0, 27).toUtc()),
        today,
      );
      expect(
        HeatmapZone.public.date(DateTime.utc(2026, 12, 19, 20, 59)),
        previous,
      );
      expect(HeatmapZone.public.date(DateTime.utc(2026, 12, 19, 21)), today);
      expect(calendar.submissions[today], 3);
      expect(calendar.solvedOn(today), 2);
      expect(snapshot.level(today), 3);
      expect(snapshot.level(previous), 2);
      expect(snapshot.level(DateTime.utc(2026, 12, 18)), 1);
      expect(snapshot.level(DateTime.utc(2026, 12, 17)), 0);
      expect(calendar.summary(today, days: 30), (best: 3, solved: 2));
      expect(calendar.summary(today), (best: 3, solved: 3));
    },
  );

  test(
    'heatmap and widget use the same calendar and preserve offline timestamps',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'status': 'OK',
            'result': [
              for (final row in rows)
                {
                  'verdict': row.solvedKey == null ? 'WRONG_ANSWER' : 'OK',
                  'creationTimeSeconds': row.seconds,
                  'problem': {'contestId': 1, 'index': row.solvedKey},
                },
            ],
          }),
          200,
        ),
      );
      addTearDown(client.close);
      final result = await CodeforcesService(
        client: client,
      ).fetchSubmissionSummary('demo');
      final restored = ActivityData.fromJson(
        jsonDecode(jsonEncode(result!.activity)),
      );
      final reloaded = CodeforcesCalendar(
        restored.codeforcesEvents!,
        HeatmapZone.public,
      );
      expect(reloaded.submissions, calendar.submissions);
      expect(reloaded.solvedOn(today), 2);
      final widget = snapshot.widgetData(today);
      expect(widget['streak'], 3);
      expect(widget['levels']['2026-12-20'], 3);
      expect(widget['public'], true);
      expect(widget['title'], 'Codeforces');
    },
  );

  testWidgets(
    '365 days, duplicate solves and attempt-only days on a narrow screen',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 300,
                child: ActivityHeatmap(snapshot: snapshot, now: today),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(Tooltip), findsNWidgets(365));
      expect(find.text('3 DAY CURRENT STREAK'), findsOneWidget);
      expect(find.text('4 ACTIVE DAYS'), findsOneWidget);
      expect(find.text('3 days'), findsNWidgets(3));
      expect(
        find.byTooltip('Dec 20, 2026: 2 solved · 3 submissions'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('Dec 18, 2026: 0 solved · 1 submission'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'filter and time selection survive restart and clear when handle changes',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'profile_v1_codeforces': jsonEncode({
          'profile': UserProfile(
            handle: 'demo',
            platform: Platform.codeforces,
            activityData: ActivityData(
              submissionCalendar: calendar.submissions,
              codeforcesEvents: rows,
            ),
          ),
          'history': [],
        }),
      });
      final cache = await SharedPreferences.getInstance();
      final p = ProfileProvider(cache: cache)
        ..setHandles({'codeforces': 'demo'});
      addTearDown(p.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: p,
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SizedBox(width: 320, child: ProfileActivity()),
              ),
            ),
          ),
        ),
      );
      final combined = p.heatmap.activity!.currentStreakAt(
        HeatmapZone.local.date(today),
      );
      expect(p.combinedStreakAt(today), combined);
      await tester.tap(find.text('CF'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Public (UTC+3)'));
      await tester.pumpAndSettle();
      final restored = ProfileProvider(cache: cache)
        ..setHandles({'codeforces': 'demo'});
      addTearDown(restored.dispose);
      expect(restored.combinedStreakAt(today), combined);
      expect(restored.heatmap.platform, Platform.codeforces);
      expect(restored.heatmap.zone, HeatmapZone.public);
      expect(
        restored.heatmap.activity!.submissionCalendar,
        calendar.submissions,
      );
      restored.setHandles({'codeforces': 'new'});
      expect(restored.heatmap.activity, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

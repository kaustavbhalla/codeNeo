import 'package:contest_tracker/core/utils/platform_utils.dart';
import 'package:contest_tracker/data/models/contest.dart';
import 'package:contest_tracker/data/models/notification_settings.dart';
import 'package:contest_tracker/data/services/contest_actions.dart';
import 'package:contest_tracker/data/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android widget bridge and reminder lifecycle on a clean emulator',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      final service = NotificationService();
      await service.initialize();
      final contest = Contest(
        id: 'integration',
        name: 'Test round',
        platform: Platform.codeforces,
        startTime: DateTime.now().add(const Duration(minutes: 15)),
        duration: const Duration(hours: 2),
        url: 'https://codeforces.com/contest/1',
      );
      final plugin = FlutterLocalNotificationsPlugin();
      final id = Reminder(contest, Duration.zero).id;
      addTearDown(() => plugin.cancel(id));
      await ContestActions.updateWidget([contest]);
      await service.reconcile(
        [contest],
        NotificationSettings(),
        {Platform.codeforces},
      );
      expect(
        (await plugin.pendingNotificationRequests()).map((r) => r.id),
        contains(id),
      );
      await service.reconcile(
        [contest],
        NotificationSettings(codeforcesEnabled: false),
        {Platform.codeforces},
      );
      expect(
        (await plugin.pendingNotificationRequests()).map((r) => r.id),
        isNot(contains(id)),
      );
    },
  );
}

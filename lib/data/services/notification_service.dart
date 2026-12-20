import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';
import '../../core/utils/platform_utils.dart';
import '../models/contest.dart';
import '../models/notification_settings.dart';

Platform? contestPlatform(String? payload) {
  final uri = Uri.tryParse(payload ?? '');
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.port != 443 ||
      uri.pathSegments.isEmpty) {
    return null;
  }
  return switch (uri.host) {
    'codeforces.com' when uri.path.startsWith('/contest/') =>
      Platform.codeforces,
    'leetcode.com' when uri.path.startsWith('/contest/') => Platform.leetcode,
    'www.codechef.com' => Platform.codechef,
    _ => null,
  };
}

class Reminder {
  final Contest contest;
  final Duration offset;
  Reminder(this.contest, this.offset);

  DateTime get time => contest.startTime.subtract(offset);
  // Stable across process restarts and SDK upgrades.
  int get id {
    var hash = 17;
    for (final unit
        in '${contest.notificationKey}:${offset.inMinutes}'.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 99999 ? 0 : hash;
  }

  String get body =>
      offset == Duration.zero
          ? '${contest.name} is live.'
          : '${contest.name} starts in ${AppDateUtils.formatDuration(offset).toLowerCase()}.';
}

List<Reminder> planReminders(
  Iterable<Contest> contests,
  NotificationSettings settings,
  DateTime now,
) {
  final plan = [
    for (final contest in contests)
      if (contest.notificationsEnabled &&
          settings.isPlatformEnabled(contest.platform.name))
        for (final offset in settings.activeOffsets)
          if (contest.startTime.subtract(offset).isAfter(now))
            Reminder(contest, offset),
  ];
  return plan..sort((a, b) => a.time.compareTo(b.time));
}

class NotificationService {
  static final _instance = NotificationService._(
    FlutterLocalNotificationsPlugin(),
  );
  factory NotificationService() => _instance;
  NotificationService._(this._plugin);
  @visibleForTesting
  NotificationService.withPlugin(this._plugin);
  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  Future<void> initialize() async {
    if (_initialized) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/launcher_icon'),
      iOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (r) => _open(r.payload),
    );
    _initialized = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _open(launch?.notificationResponse?.payload),
      );
    }
  }

  Future<void> _open(String? payload) async {
    if (contestPlatform(payload) == null) return;
    try {
      await launchUrl(
        Uri.parse(payload!),
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('Unable to open contest: $error');
    }
  }

  Future<void> requestPermissions() async {
    await _android?.requestNotificationsPermission();
    await _android?.requestExactAlarmsPermission();
  }

  Future<AndroidScheduleMode> _mode() async =>
      await _android?.canScheduleExactNotifications() == false
          ? AndroidScheduleMode.inexactAllowWhileIdle
          : AndroidScheduleMode.exactAllowWhileIdle;

  Future<void> _schedule(
    int id,
    String title,
    String body,
    DateTime time,
    String? payload,
    AndroidScheduleMode mode,
  ) async {
    // Contests represent absolute instants, even on a trip or DST boundary.
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(time, tz.UTC),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'contest_alerts',
          'Contest Alerts',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/launcher_icon',
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: mode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );
  }

  /// Replace only known feeds. A failed fetch must not erase pending alarms.
  Future<String?> reconcile(
    List<Contest> contests,
    NotificationSettings settings,
    Set<Platform> known,
  ) async {
    final pending = await _plugin.pendingNotificationRequests();
    final mode = await _mode();
    final plan = planReminders(contests, settings, DateTime.now());
    final keep = <int>{};
    for (final reminder in plan) {
      if (!reminder.time.isAfter(DateTime.now())) continue;
      final contest = reminder.contest;
      await _schedule(
        reminder.id,
        'CodeNeo · ${contest.platform.displayName}',
        reminder.body,
        reminder.time,
        contest.url,
        mode,
      );
      keep.add(reminder.id);
    }
    for (final request in pending) {
      if (request.id == 99999) continue;
      final platform = contestPlatform(request.payload);
      if (platform == null || keep.contains(request.id)) continue;
      if (known.contains(platform) ||
          settings.activeOffsets.isEmpty ||
          !settings.isPlatformEnabled(platform.name)) {
        await _plugin.cancel(request.id);
      }
    }
    if (!settings.masterEnabled) return null;
    if (await _android?.areNotificationsEnabled() == false) {
      return 'Notifications are disabled in Android settings.';
    }
    if (mode == AndroidScheduleMode.inexactAllowWhileIdle) {
      return 'Allow exact alarms in Android settings for precise reminders.';
    }
    return null;
  }

  Future<void> testNotification({Contest? preview}) async {
    if (await _android?.areNotificationsEnabled() == false) {
      throw StateError('Notifications are disabled');
    }
    await _schedule(
      99999,
      'CodeNeo',
      preview == null
          ? 'Your contest reminders are working.'
          : 'Test reminder · Tap to open ${preview.name}.',
      DateTime.now().add(const Duration(seconds: 5)),
      preview?.url,
      await _mode(),
    );
  }
}

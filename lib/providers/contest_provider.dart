import 'dart:async';
import 'package:flutter/material.dart';
import '../data/models/contest.dart';
import '../data/models/notification_settings.dart';
import '../data/repositories/contest_repository.dart';
import '../data/services/contest_actions.dart';
import '../data/services/notification_service.dart';
import '../core/utils/platform_utils.dart';

class ContestProvider extends ChangeNotifier {
  final ContestRepository _repository;
  final NotificationService _notifications;
  final _feeds = <Platform, ContestFeed>{};
  final failed = <Platform>{};
  final _preferences = <String, bool>{};
  bool _loading = false;
  bool _disposed = false;
  void _changed() {
    if (!_disposed) super.notifyListeners();
  }

  Platform? _filter;
  NotificationSettings _settings = NotificationSettings();
  String? alertWarning;
  Future<void> _queue = Future.value();
  Timer? _transition;

  ContestProvider({
    ContestRepository? repository,
    NotificationService? notificationService,
  }) : _repository = repository ?? ContestRepository(),
       _notifications = notificationService ?? NotificationService();

  List<Contest> get _all =>
      _feeds.values.expand((f) => f.contests).toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
  List<Contest> get contests =>
      _all.where((c) => _filter == null || c.platform == _filter).toList();
  List<Contest> get upcomingContests =>
      contests.where((c) => !c.isFinished).toList();
  List<Contest> get pastContests =>
      contests.reversed.where((c) => c.isFinished).toList();
  Contest? get nextContest =>
      upcomingContests.where((c) => c.isUpcoming).firstOrNull ??
      upcomingContests.firstOrNull;
  bool get isLoading => _loading;
  Platform? get filterPlatform => _filter;
  DateTime? updated(Platform platform) => _feeds[platform]?.updated;
  void setFilter(Platform? platform) {
    _filter = platform;
    _changed();
  }

  Future<void> fetchContests([NotificationSettings? settings]) async {
    if (settings != null) _settings = settings;
    if (_loading) return;
    _loading = true;
    _changed();
    await Future.wait(
      Platform.values.map((p) async {
        if (!_feeds.containsKey(p)) {
          final cached = await _repository.cached(p);
          if (cached != null) {
            _feeds[p] = cached;
            _changed();
          }
        }
        try {
          final feed = await _repository.refresh(p);
          for (final c in feed.contests) {
            c.notificationsEnabled =
                _preferences[c.notificationKey] ?? c.notificationsEnabled;
          }
          _feeds[p] = feed;
          failed.remove(p);
        } catch (_) {
          failed.add(p);
        }
        _changed();
      }),
    );
    if (_disposed) return;
    _loading = false;
    _trackTransitions();
    _changed();
    if (_feeds.isNotEmpty) {
      unawaited(
        ContestActions.updateWidget(_all).catchError((Object error) {
          debugPrint('Widget refresh failed: $error');
        }),
      );
    }
    await rescheduleNotifications(_settings);
  }

  Future<void> requestAlertPermissions() async {
    try {
      await _notifications.requestPermissions();
    } catch (error) {
      debugPrint('Permissions unavailable: $error');
    }
  }

  void _trackTransitions() {
    _transition?.cancel();
    final now = DateTime.now();
    final dates =
        _all
            .expand((c) => [c.startTime, c.endTime])
            .where((time) => time.isAfter(now))
            .toList()
          ..sort();
    if (dates.isEmpty) return;
    _transition = Timer(
      dates.first.difference(now) + const Duration(milliseconds: 50),
      () {
        _changed();
        _trackTransitions();
      },
    );
  }

  Future<void> toggleContestNotification(
    Contest contest,
    NotificationSettings settings,
  ) async {
    contest.notificationsEnabled = !contest.notificationsEnabled;
    _preferences[contest.notificationKey] = contest.notificationsEnabled;
    _changed();
    await _repository.saveNotificationPref(
      contest,
      contest.notificationsEnabled,
    );
    await rescheduleNotifications(settings);
  }

  Future<void> rescheduleNotifications(NotificationSettings settings) {
    _settings = settings;
    // Serialize changes so an older refresh cannot undo a newer toggle.
    return _queue = _queue.then((_) async {
      try {
        alertWarning = await _notifications.reconcile(
          _all,
          NotificationSettings.fromJson(_settings.toJson()),
          _feeds.keys.toSet(),
        );
      } catch (error) {
        alertWarning =
            'Some reminders could not be updated. Check permissions and refresh.';
        debugPrint('Scheduling failed: $error');
      }
      _changed();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _transition?.cancel();
    super.dispose();
  }
}

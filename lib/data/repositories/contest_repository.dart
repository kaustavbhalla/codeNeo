import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils/platform_utils.dart';
import '../models/contest.dart';
import '../models/notification_settings.dart';
import '../services/codeforces_service.dart';
import '../services/leetcode_service.dart';
import '../services/codechef_service.dart';

class ContestFeed {
  final List<Contest> contests;
  final DateTime updated;
  const ContestFeed(this.contests, this.updated);
}

/// Aggregates contests from all platforms.
class ContestRepository {
  final CodeforcesService _cfService;
  final LeetCodeService _lcService;
  final CodeChefService _ccService;

  ContestRepository({
    CodeforcesService? cfService,
    LeetCodeService? lcService,
    CodeChefService? ccService,
  }) : _cfService = cfService ?? CodeforcesService(),
       _lcService = lcService ?? LeetCodeService(),
       _ccService = ccService ?? CodeChefService();

  String _key(Platform platform) => 'contests_v1_${platform.name}';

  Future<ContestFeed?> cached(Platform platform) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(platform));
      if (raw == null) return null;
      final data = jsonDecode(raw);
      final contests =
          (data['items'] as List).map((c) => Contest.fromJson(c)).toList();
      await _loadNotificationPrefs(contests);
      return ContestFeed(contests, DateTime.parse(data['time']));
    } catch (_) {
      return null;
    }
  }

  Future<ContestFeed> refresh(Platform platform) async {
    final request = switch (platform) {
      Platform.codeforces => _cfService.fetchContests(),
      Platform.leetcode => _lcService.fetchContests(),
      Platform.codechef => _ccService.fetchContests(),
    };
    final contests = await request.timeout(const Duration(seconds: 15));
    final seen = <(String, DateTime)>{};
    contests.retainWhere((c) => seen.add((c.name, c.startTime)));
    contests.sort((a, b) => b.startTime.compareTo(a.startTime));
    var past = 0;
    contests.removeWhere((c) => c.isFinished && ++past > 10);
    await _loadNotificationPrefs(contests);
    final time = DateTime.now().toUtc();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(platform),
      jsonEncode({'time': time.toIso8601String(), 'items': contests}),
    );
    return ContestFeed(contests, time);
  }

  /// Save notification preference for a contest.
  Future<void> saveNotificationPref(Contest contest, bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'notif_${contest.notificationKey}';
    await prefs.setBool(key, enabled);
  }

  Future<void> _loadNotificationPrefs(List<Contest> contests) async {
    final prefs = await SharedPreferences.getInstance();
    for (final contest in contests) {
      final key = 'notif_${contest.notificationKey}';
      contest.notificationsEnabled = prefs.getBool(key) ?? true;
    }
  }
}

/// Settings repository for notification preferences and user handles.
class SettingsRepository {
  static const _settingsKey = 'notification_settings';
  static const _handlesKey = 'user_handles';
  static const _onboardingKey = 'onboarding_complete';

  Future<NotificationSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_settingsKey);
    if (json != null) {
      return NotificationSettings.fromJson(jsonDecode(json));
    }
    return NotificationSettings();
  }

  Future<void> saveSettings(NotificationSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<Map<String, String>> loadHandles() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_handlesKey);
    if (json != null) {
      return Map<String, String>.from(jsonDecode(json));
    }
    return {};
  }

  Future<void> saveHandles(Map<String, String> handles) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_handlesKey, jsonEncode(handles));
  }

  Future<bool> isOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardingKey) ?? false;
  }

  Future<void> setOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingKey, true);
  }
}

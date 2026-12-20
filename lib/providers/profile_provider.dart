import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import '../data/models/user_profile.dart';
import '../data/models/heatmap_snapshot.dart';
import '../data/models/codeforces_activity.dart';
import '../data/services/heatmap_widget.dart';
import '../data/services/codeforces_service.dart';
import '../data/services/leetcode_service.dart';
import '../data/services/codechef_service.dart';
import '../core/utils/platform_utils.dart';

/// State management for user profiles across platforms.
class ProfileProvider extends ChangeNotifier {
  final CodeforcesService _cfService;
  final LeetCodeService _lcService;
  final CodeChefService _ccService;

  final Map<Platform, UserProfile> _profiles = {};
  final Map<Platform, List<RatingChange>> _ratingHistories = {};
  bool _isLoading = false;
  final SharedPreferences? cache;
  int _generation = 0;
  final _failures = <Platform, String>{};
  Future<void>? _pending;
  static const _retryKey = 'codechef_submission_retry_at';
  static const _totalsLifetime = Duration(minutes: 10);
  DateTime? _submissionRetryAt;
  bool _savedTotals = false;
  bool get usingSavedCodeChefTotals => _savedTotals;
  String _key(Platform p) => 'profile_v1_${p.name}';
  Map<String, String> _handles = {};

  ProfileProvider({
    this.cache,
    CodeforcesService? cfService,
    LeetCodeService? lcService,
    CodeChefService? ccService,
  }) : _cfService = cfService ?? CodeforcesService(),
       _lcService = lcService ?? LeetCodeService(),
       _ccService = ccService ?? CodeChefService() {
    _submissionRetryAt = DateTime.tryParse(cache?.getString(_retryKey) ?? '');
    final selected = cache?.getString('heatmap_platform');
    _filter = Platform.values.where((p) => p.name == selected).firstOrNull;
    _zone =
        cache?.getBool('heatmap_public') == true
            ? HeatmapZone.public
            : HeatmapZone.local;
  }

  Platform? _filter;
  late HeatmapZone _zone;
  HeatmapSnapshot? _snapshot;
  HeatmapSnapshot get heatmap => _snapshot ??= _buildHeatmap(_filter);

  // The summary always describes all platforms, independent of the selected chip.
  int? combinedStreakAt(DateTime now) {
    final combined = _filter == null ? heatmap : _buildHeatmap(null);
    return combined.activity?.currentStreakAt(combined.zone.date(now));
  }

  void selectHeatmap(Platform? platform, {HeatmapZone? zone}) {
    _filter = platform;
    if (zone != null) _zone = zone;
    cache?.setString('heatmap_platform', platform?.name ?? 'all');
    cache?.setBool('heatmap_public', _zone == HeatmapZone.public);
    refreshHeatmap();
  }

  HeatmapSnapshot _buildHeatmap(Platform? filter) {
    final cf = filter == Platform.codeforces;
    final zone = cf ? _zone : HeatmapZone.local;
    final events =
        getProfile(Platform.codeforces)?.activityData?.codeforcesEvents;
    final calendar =
        events == null || (filter != null && !cf)
            ? null
            : CodeforcesCalendar(events, zone);
    final ActivityData? activity;
    if (filter == null) {
      activity = mergedActivity(codeforcesDays: calendar?.submissions);
    } else if (cf) {
      activity =
          calendar == null
              ? null
              : ActivityData(submissionCalendar: calendar.submissions);
    } else {
      activity = getProfile(filter)?.activityData;
    }
    return HeatmapSnapshot(
      platform: filter,
      zone: zone,
      activity: activity,
      codeforces: cf ? calendar : null,
    );
  }

  void refreshHeatmap() {
    _snapshot = null;
    if (cache != null) HeatmapWidget.sync(heatmap);
    notifyListeners();
  }

  Map<Platform, UserProfile> get profiles => _profiles;
  Map<Platform, List<RatingChange>> get ratingHistories => _ratingHistories;
  List<Platform> get activityPlatforms =>
      Platform.values
          .where((platform) => _profiles[platform]?.activityData != null)
          .toList();

  List<Platform> get missingActivityPlatforms =>
      Platform.values
          .where(
            (platform) =>
                (_handles[platform.name]?.isNotEmpty ?? false) &&
                !activityPlatforms.contains(platform),
          )
          .toList();

  ActivityData? get activityData => mergedActivity();

  ActivityData? mergedActivity({Map<DateTime, int>? codeforcesDays}) {
    if (activityPlatforms.isEmpty) return null;
    final merged = <DateTime, int>{};
    for (final platform in activityPlatforms) {
      final calendar =
          platform == Platform.codeforces && codeforcesDays != null
              ? codeforcesDays
              : _profiles[platform]!.activityData!.submissionCalendar;
      for (final entry in calendar.entries) {
        merged.update(
          entry.key,
          (count) => count + entry.value,
          ifAbsent: () => entry.value,
        );
      }
    }
    return ActivityData(
      submissionCalendar: merged,
      totalActiveDays: merged.values.where((count) => count > 0).length,
    );
  }

  bool get isLoading => _isLoading;
  String? get error {
    if (_failures.isEmpty) return null;
    final details = [
      for (final p in Platform.values)
        if (_failures.containsKey(p)) '${p.displayName} ${_failures[p]}',
    ];
    return 'Couldn’t refresh ${details.join(', ')}. Showing saved data where available.';
  }

  Map<String, String> get handles => _handles;

  UserProfile? getProfile(Platform platform) => _profiles[platform];
  List<RatingChange> getRatingHistory(Platform platform) =>
      _ratingHistories[platform] ?? [];

  /// Total problems solved across all platforms.
  int get totalSolved =>
      _profiles.values.fold(0, (sum, p) => sum + p.problemsSolved);

  /// Total contests attended across all platforms.
  int get totalContests =>
      _profiles.values.fold(0, (sum, p) => sum + p.contestsAttended);

  List<UserProfile> get submissionProfiles =>
      Platform.values
          .map((platform) => _profiles[platform])
          .whereType<UserProfile>()
          .where((profile) => profile.submissionStats != null)
          .toList();

  SubmissionStats? get submissionStats {
    final available = submissionProfiles;
    if (available.isEmpty) return null;
    return SubmissionStats(
      accepted: available.fold(
        0,
        (sum, profile) => sum + profile.submissionStats!.accepted,
      ),
      total: available.fold(
        0,
        (sum, profile) => sum + profile.submissionStats!.total,
      ),
    );
  }

  List<RatingChange> get history =>
      _ratingHistories.values.expand((rows) => rows).toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

  WeeklySummary summaryAt(DateTime now) =>
      WeeklySummary(now, activityData, history);

  void setHandles(Map<String, String> handles) {
    _generation++;
    _pending = null;
    _savedTotals = false;
    _isLoading = false;
    _failures.clear();
    for (final p in Platform.values) {
      final handle = handles[p.name];
      if (_handles[p.name] == handle) continue;
      _profiles.remove(p);
      _ratingHistories.remove(p);
      final raw = cache?.getString(_key(p));
      if (raw == null) continue;
      try {
        final data = jsonDecode(raw);
        final profile = UserProfile.fromJson(data['profile']);
        if (profile.handle != handle || profile.platform != p) {
          cache?.remove(_key(p));
          continue;
        }
        _ratingHistories[p] =
            (data['history'] as List)
                .map((r) => RatingChange.fromJson(r))
                .toList();
        _profiles[p] = profile;
      } catch (_) {
        cache?.remove(_key(p));
      }
    }
    _handles = Map.of(handles);
    refreshHeatmap();
  }

  // Pull-to-refresh, the button and resume can all fire for the same handles.
  Future<void> fetchAllProfiles() {
    final generation = _generation;
    return _pending ??= _refreshProfiles(generation).whenComplete(() {
      if (_generation == generation) _pending = null;
    });
  }

  Future<void> _refreshProfiles(int generation) async {
    _isLoading = _handles.isNotEmpty;
    _failures.clear();
    notifyListeners();
    await Future.wait(
      Platform.values.map((p) async {
        final handle = _handles[p.name];
        if (handle == null || handle.isEmpty) return;
        try {
          final result = await _load(
            p,
            handle,
          ).timeout(const Duration(seconds: 30));
          if (_generation != generation) return;
          final old = _profiles[p];
          final previous = getRatingHistory(p);
          var profile = result.profile;
          final history =
              result.history.isEmpty && previous.isNotEmpty
                  ? previous
                  : result.history;
          final retryAt = _submissionRetryAt;
          final limited =
              p == Platform.codechef &&
              retryAt != null &&
              retryAt.isAfter(DateTime.now());
          final missing = [
            if (profile.activityData == null) 'activity',
            if (history != result.history) 'rating history',
            if (profile.submissionStats == null &&
                (p == Platform.codechef || old?.submissionStats != null))
              limited
                  ? 'submission totals (rate limited until ${AppDateUtils.formatTime(retryAt.add(const Duration(seconds: 59)))})'
                  : 'submission totals',
          ];
          if (missing.isNotEmpty) _failures[p] = missing.join(' and ');
          var totals = profile.submissionStats;
          final saved = old?.submissionStats;
          if (p == Platform.codechef) {
            _savedTotals =
                saved != null && (totals == null || identical(totals, saved));
            // If the calendar advanced but the listing failed, never treat
            // the old totals as verified against the new calendar.
            if (totals == null || profile.activityData == null) {
              final unverified = totals ?? saved;
              if (unverified != null) {
                totals = SubmissionStats(
                  accepted: unverified.accepted,
                  total: unverified.total,
                );
              }
            }
          }
          profile = profile.copyWith(
            activityData: profile.activityData ?? old?.activityData,
            submissionStats: totals ?? saved,
            problemsSolved:
                p == Platform.codeforces && profile.submissionStats == null
                    ? old?.problemsSolved
                    : null,
            contestsAttended: p == Platform.codeforces ? history.length : null,
            lastUpdated: DateTime.now(),
          );
          _profiles[p] = profile;
          _ratingHistories[p] = history;
          await cache?.setString(
            _key(p),
            jsonEncode({'profile': profile, 'history': history}),
          );
        } catch (error) {
          if (_generation != generation) return;
          if (p == Platform.codechef) {
            _savedTotals = _profiles[p]?.submissionStats != null;
          }
          _failures[p] = switch (error) {
            CodeChefFailure(:final reason) => 'profile ($reason)',
            TimeoutException() => 'profile (timed out)',
            _ => 'profile',
          };
        }
        if (_generation == generation) refreshHeatmap();
      }),
    );
    if (_generation != generation) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<({UserProfile profile, List<RatingChange> history})> _load(
    Platform p,
    String handle,
  ) async {
    switch (p) {
      case Platform.codeforces:
        final user = await _cfService.fetchUserInfo(handle);
        if (user == null) throw StateError('Missing profile');
        final summary = await _cfService.fetchSubmissionSummary(handle);
        final history = await _cfService.fetchRatingHistory(handle);
        return (
          profile: user.copyWith(
            problemsSolved: summary?.solved,
            activityData: summary?.activity,
            submissionStats: summary?.stats,
          ),
          history: history,
        );
      case Platform.leetcode:
        final user = await _lcService.fetchUserProfile(handle);
        if (user == null) throw StateError('Missing profile');
        final info = await _lcService.fetchContestInfo(handle);
        final activity = await _lcService.fetchActivityCalendar(handle);
        final ranking = info.profile ?? _profiles[p];
        final peak = info.history.fold(
          info.history.isEmpty
              ? ranking?.maxRating ?? 0
              : ranking?.currentRating ?? 0,
          (best, row) => row.newRating > best ? row.newRating : best,
        );
        return (
          profile: user.copyWith(
            currentRating: ranking?.currentRating,
            maxRating: peak,
            rank: ranking?.rank,
            contestsAttended: ranking?.contestsAttended,
            activityData: activity,
          ),
          history: info.history,
        );
      case Platform.codechef:
        final elapsed = Stopwatch()..start();
        final details = await _ccService.fetchProfileDetails(handle);
        final stats = await _codeChefTotals(details.profile, elapsed);
        return (
          profile: details.profile.copyWith(submissionStats: stats),
          history: details.history,
        );
    }
  }

  Future<SubmissionStats?> _codeChefTotals(
    UserProfile fresh,
    Stopwatch elapsed,
  ) async {
    final old = _profiles[Platform.codechef];
    final saved = old?.submissionStats;
    final now = DateTime.now();
    final checked = saved?.checkedAt;
    if (old != null &&
        old.handle == fresh.handle &&
        checked != null &&
        !checked.isAfter(now) &&
        now.difference(checked) < _totalsLifetime &&
        old.problemsSolved == fresh.problemsSolved &&
        fresh.activityData != null &&
        mapEquals(
          old.activityData?.submissionCalendar,
          fresh.activityData!.submissionCalendar,
        )) {
      return saved;
    }

    // Rate limits apply to the listing, so continue refreshing the profile.
    if (_submissionRetryAt?.isAfter(now) == true) return null;
    try {
      return await _ccService.fetchSubmissionStats(
        fresh.handle,
        budget: const Duration(seconds: 29) - elapsed.elapsed,
      );
    } on CodeChefRateLimit catch (error) {
      _submissionRetryAt = error.retryAt;
      await cache?.setString(_retryKey, error.retryAt.toIso8601String());
      return null;
    }
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }
}

class WeeklySummary {
  final days = <int>[];
  final changes = <Platform, int>{};
  int contests = 0;
  int? attempts;
  int difference = 0;

  WeeklySummary(
    DateTime now,
    ActivityData? activity,
    List<RatingChange> history,
  ) {
    final today = ActivityData.day(now);
    final start = today.subtract(const Duration(days: 6));
    if (activity != null) {
      int count(DateTime day) => activity.submissionCalendar[day] ?? 0;
      var previous = 0;
      for (var i = 0; i < 7; i++) {
        final day = start.add(Duration(days: i));
        days.add(count(day));
        previous += count(day.subtract(const Duration(days: 7)));
      }
      attempts = days.reduce((a, b) => a + b);
      difference = attempts! - previous;
    }
    for (final row in history) {
      if (row.timestamp.isBefore(start) || row.timestamp.isAfter(now)) continue;
      contests++;
      changes.update(
        row.platform,
        (n) => n + row.ratingChange,
        ifAbsent: () => row.ratingChange,
      );
    }
  }
  int get activeDays => days.where((n) => n > 0).length;
}

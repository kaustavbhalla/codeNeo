import '../../core/utils/platform_utils.dart';
import 'codeforces_activity.dart';
import 'user_profile.dart';

/// One calendar shared by the Profile tab and the Android widget.
class HeatmapSnapshot {
  final Platform? platform;
  final HeatmapZone zone;
  final ActivityData? activity;
  final CodeforcesCalendar? codeforces;

  const HeatmapSnapshot({
    required this.activity,
    this.platform,
    this.zone = HeatmapZone.local,
    this.codeforces,
  });

  static const greens = [
    0xff343836,
    0xff91da9e,
    0xff40c463,
    0xff30a14e,
    0xff216e39,
  ];
  static const grays = [
    0xff303030,
    0xff505050,
    0xff808080,
    0xffb0b0b0,
    0xffeeeeee,
  ];
  List<int> get colors => codeforces == null ? grays : greens;

  int level(DateTime day) {
    final count = activity?.submissionCalendar[day] ?? 0;
    if (count <= 0) return 0;
    if (codeforces != null) return 1 + codeforces!.solvedOn(day).clamp(0, 3);
    if (count == 1) return 1;
    if (count <= 3) return 2;
    if (count <= 5) return 3;
    return 4;
  }

  Map<String, dynamic> widgetData(DateTime now) {
    final today = zone.date(now);
    return {
      'title': platform?.displayName ?? 'All platforms',
      'public': zone == HeatmapZone.public,
      'available': activity != null,
      'colors': colors,
      'streak': activity?.currentStreakAt(today) ?? 0,
      'today': today.toIso8601String().split('T').first,
      'levels': {
        for (final day
            in activity?.submissionCalendar.keys ?? const <DateTime>[])
          if (today.difference(day).inDays < 180)
            day.toIso8601String().split('T').first: level(day),
      },
    };
  }
}

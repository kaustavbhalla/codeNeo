/// Only the timestamp and a successful problem's key are needed to rebuild
/// calendar days after a timezone change, including while offline.
class CodeforcesEvent {
  final int seconds;
  final String? solvedKey;
  const CodeforcesEvent(this.seconds, this.solvedKey);

  List<Object?> toJson() => [seconds, solvedKey];
  factory CodeforcesEvent.fromJson(List<dynamic> row) =>
      CodeforcesEvent(row[0] as int, row[1] as String?);
}

enum HeatmapZone {
  local,
  public;

  // Use the offset of each individual instant for local daylight saving time.
  // A UTC midnight represents a civil date, never a converted local midnight.
  DateTime date(DateTime instant) {
    final wall =
        this == local
            ? instant.toLocal()
            : instant.toUtc().add(const Duration(hours: 3));
    return DateTime.utc(wall.year, wall.month, wall.day);
  }
}

class CodeforcesCalendar {
  final Map<DateTime, int> submissions = {};
  final Map<DateTime, Set<String>> _solved = {};

  CodeforcesCalendar(Iterable<CodeforcesEvent> events, HeatmapZone zone) {
    for (final event in events) {
      final instant = DateTime.fromMillisecondsSinceEpoch(
        event.seconds * 1000,
        isUtc: true,
      );
      final day = zone.date(instant);
      submissions.update(day, (count) => count + 1, ifAbsent: () => 1);
      if (event.solvedKey case final key?) {
        (_solved[day] ??= {}).add(key);
      }
    }
  }

  int solvedOn(DateTime date) => _solved[date]?.length ?? 0;

  /// Attempt-only days count towards a streak. Repeated accepted submissions
  /// count as one problem within each reporting period.
  ({int solved, int best}) summary(DateTime today, {int? days}) {
    final start =
        days == null ? null : today.subtract(Duration(days: days - 1));
    final problems = <String>{};
    var best = 0;
    var run = 0;
    DateTime? previous;
    for (final day in submissions.keys.toList()..sort()) {
      if (start != null && day.isBefore(start)) continue;
      if (day.isAfter(today)) break;
      run =
          previous != null && day.difference(previous).inDays == 1
              ? run + 1
              : 1;
      if (run > best) best = run;
      previous = day;
      problems.addAll(_solved[day] ?? const {});
    }
    return (solved: problems.length, best: best);
  }
}

import 'dart:async';
import 'dart:convert';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../../core/constants/api_constants.dart';
import '../../core/utils/platform_utils.dart';
import '../models/contest.dart';
import '../models/user_profile.dart';

/// A short, safe explanation that never includes profile HTML or handles.
class CodeChefFailure implements Exception {
  final String reason;
  const CodeChefFailure(this.reason);
}

class CodeChefRateLimit extends CodeChefFailure {
  final DateTime retryAt;
  CodeChefRateLimit(this.retryAt) : super('rate limited');

  factory CodeChefRateLimit.fromHeader(String? header, DateTime now) {
    final seconds = int.tryParse(header ?? '');
    if (seconds != null && seconds > 0 && seconds <= 86400 * 365) {
      return CodeChefRateLimit(now.add(Duration(seconds: seconds)));
    }
    final date = DateFormat(
      "EEE, dd MMM yyyy HH:mm:ss 'GMT'",
      'en_US',
    ).tryParseStrict(header ?? '', true);
    // The submission endpoint can return 429 without Retry-After.
    return CodeChefRateLimit(
      date != null && date.isAfter(now)
          ? date.toLocal()
          : now.add(const Duration(minutes: 2)),
    );
  }
}

/// CodeChef's public profile, submission listing and contest feed.
class CodeChefService {
  final http.Client _client;

  CodeChefService({http.Client? client}) : _client = client ?? http.Client();

  // Retry a transient GET once. Never retry denied or rate-limited requests.
  Future<http.Response> _get(
    Uri uri,
    String accept,
    Stopwatch elapsed,
    Duration budget,
  ) async {
    for (var attempt = 0; ; attempt++) {
      final remaining = budget - elapsed.elapsed;
      if (remaining <= Duration.zero) throw const CodeChefFailure('timed out');
      const limit = Duration(seconds: 6);
      final abort = Completer<void>();
      final request = http.AbortableRequest(
        'GET',
        uri,
        abortTrigger: abort.future,
      )..headers.addAll({'User-Agent': 'Mozilla/5.0', 'Accept': accept});
      try {
        final response = await _client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(remaining < limit ? remaining : limit);
        final status = response.statusCode;
        if (status == 200) return response;
        if (status == 429) {
          throw CodeChefRateLimit.fromHeader(
            response.headers['retry-after'],
            DateTime.now(),
          );
        }
        if (attempt > 0 ||
            !const {408, 500, 502, 503, 504}.contains(status) ||
            response.headers.containsKey('retry-after')) {
          throw CodeChefFailure(switch (status) {
            403 => 'access denied',
            404 => 'page not found',
            _ => 'HTTP $status',
          });
        }
      } on TimeoutException {
        abort.complete();
        if (attempt > 0) throw const CodeChefFailure('timed out');
      } on http.ClientException {
        if (attempt > 0) throw const CodeChefFailure('connection failed');
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  Future<UserProfile?> fetchUserProfile(String handle) async {
    try {
      return (await fetchProfileDetails(handle)).profile;
    } catch (_) {
      return null;
    }
  }

  /// Both the calendar and rating history are embedded in the same document.
  Future<({UserProfile profile, List<RatingChange> history})>
  fetchProfileDetails(String handle) async {
    final response = await _get(
      Uri.parse(
        '${ApiConstants.codechefProfileUrl}/${Uri.encodeComponent(handle)}',
      ),
      'text/html',
      Stopwatch()..start(),
      const Duration(seconds: 13),
    );
    final html = utf8.decode(response.bodyBytes, allowMalformed: true);
    final doc = html_parser.parse(html);
    final text = doc.body?.text ?? '';
    final rating = doc.querySelector('.rating-number')?.text.trim();
    if (rating == null &&
        !html.contains('all_rating') &&
        !RegExp(
          r'Total\s+Problems\s+Solved|Contests\s*\(',
          caseSensitive: false,
        ).hasMatch(text)) {
      throw const CodeChefFailure('unexpected profile page');
    }

    // Extract all_rating JSON from the script tag
    final allRating = _extractAllRating(html);

    // Current rating — last entry in all_rating, or from rating-number div
    int currentRating = 0;
    if (allRating.isNotEmpty) {
      currentRating =
          int.tryParse(allRating.last['rating']?.toString() ?? '0') ?? 0;
    }
    currentRating = int.tryParse(rating ?? '') ?? currentRating;

    // Highest rating
    int maxRating = _extractHighestRating(text) ?? 0;
    if (maxRating == 0 && allRating.isNotEmpty) {
      maxRating = allRating
          .map((e) => int.tryParse(e['rating']?.toString() ?? '0') ?? 0)
          .fold(0, (a, b) => a > b ? a : b);
    }

    // Stars
    final count =
        '★'.allMatches(doc.querySelector('.rating-star')?.text ?? '').length;
    final stars = count == 0 ? 'Unrated' : '★' * count;

    // Global rank (may be "Inactive" for inactive users)
    final globalRank =
        int.tryParse(
          doc.querySelector('.global-rank')?.text.trim().replaceAll(',', '') ??
              '',
        ) ??
        0;

    // Contests attended
    final contestsAttended = _extractContestsCount(text);

    // Avatar URL
    final avatarUrl = _extractAvatarUrl(html);

    final profile = UserProfile(
      platform: Platform.codechef,
      handle: handle,
      currentRating: currentRating,
      maxRating: maxRating,
      rank: stars,
      globalRank: globalRank,
      problemsSolved: _extractProblemsSolved(html),
      activityData: _extractActivityCalendar(html),
      contestsAttended: contestsAttended,
      avatarUrl: avatarUrl,
      lastUpdated: DateTime.now(),
    );
    return (profile: profile, history: _ratingHistory(allRating));
  }

  List<RatingChange> _ratingHistory(List<Map<String, dynamic>> allRating) {
    final history = <RatingChange>[];
    int prevRating = 1500;

    for (final r in allRating) {
      final rating = int.tryParse(r['rating']?.toString() ?? '0') ?? 0;
      final name = (r['name'] ?? r['code'] ?? 'Unknown').toString();

      final timestamp =
          DateTime.tryParse(r['end_date']?.toString() ?? '')?.toUtc();
      if (timestamp == null) continue;

      history.add(
        RatingChange(
          contestName: name,
          contestId: 0,
          newRating: rating,
          oldRating: prevRating,
          rank: int.tryParse(r['rank']?.toString() ?? '0') ?? 0,
          timestamp: timestamp,
          platform: Platform.codechef,
        ),
      );
      prevRating = rating;
    }

    return history;
  }

  /// Fetch CodeChef contests.
  Future<List<Contest>> fetchContests() async {
    final response = await _client.get(
      Uri.parse(ApiConstants.codechefContests),
      headers: {'Accept': 'application/json'},
    );

    if (response.statusCode != 200) {
      throw const FormatException('Contest feed unavailable');
    }

    final data = jsonDecode(response.body);
    final contests = <Contest>[];

    // Present (running) contests
    final present = data['present_contests'] as List;
    for (final c in present) {
      contests.add(_parseContest(c));
    }

    // Future (upcoming) contests
    final future = data['future_contests'] as List;
    for (final c in future) {
      contests.add(_parseContest(c));
    }

    // Past contests (recent only)
    final past = data['past_contests'] as List? ?? [];
    for (int i = 0; i < past.length && i < 10; i++) {
      contests.add(_parseContest(past[i]));
    }

    return contests;
  }

  Contest _parseContest(Map<String, dynamic> c) {
    final code = c['contest_code'] as String? ?? '';
    final name = c['contest_name'] as String? ?? code;

    final startTime =
        DateTime.parse(
          (c['contest_start_date_iso'] ?? c['contest_start_date']) as String,
        ).toUtc();
    final duration = Duration(
      minutes: int.parse(c['contest_duration'].toString()),
    );
    if (code.isEmpty || duration.inMinutes <= 0) {
      throw const FormatException('Invalid CodeChef contest');
    }

    return Contest(
      id: 'cc_$code',
      name: name,
      platform: Platform.codechef,
      startTime: startTime,
      duration: duration,
      url: '${ApiConstants.codechefContestUrl}/$code',
    );
  }

  // ─── HTML Parsing Helpers ───

  ActivityData? _extractActivityCalendar(String html) {
    try {
      final match = RegExp(
        r'(?:var|let|const)\s+userDailySubmissionsStats\s*=\s*(\[.*?\])\s*;',
        dotAll: true,
      ).firstMatch(html);
      if (match == null) return null;
      final rows = jsonDecode(match.group(1)!) as List;
      final calendar = <DateTime, int>{};
      for (final row in rows) {
        final parts =
            (row['date'] as String).split('-').map(int.parse).toList();
        final date = DateTime.utc(parts[0], parts[1], parts[2]);
        final count = row['value'] as int;
        if (count <= 0) continue;
        calendar.update(date, (value) => value + count, ifAbsent: () => count);
      }
      return ActivityData(
        submissionCalendar: calendar,
        totalActiveDays: calendar.length,
      );
    } catch (_) {
      return null;
    }
  }

  /// Verdict totals from CodeChef's complete public submission listing.
  /// Learning-path submissions can be absent from this listing.
  Future<SubmissionStats?> fetchSubmissionStats(
    String handle, {
    Duration budget = const Duration(seconds: 29),
  }) async {
    try {
      final elapsed = Stopwatch()..start();
      final seen = <String>{};
      var pending = false;
      var accepted = 0;
      var total = 0;
      var pages = 1;
      for (var page = 0; page < pages; page++) {
        final uri = Uri.https('www.codechef.com', '/recent/user', {
          'user_handle': handle,
          'page': '$page',
        });
        // Leave time to keep a fresh profile even if pagination stalls.
        final response = await _get(uri, 'application/json', elapsed, budget);
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final pageCount = data['max_page'] as int?;
        final content = data['content'] as String?;
        // Avoid silently calculating an account-wide rate from a truncated list.
        if (pageCount == null ||
            pageCount < 0 ||
            pageCount > 100 ||
            content == null) {
          return null;
        }
        if (page == 0) pages = pageCount == 0 ? 1 : pageCount;
        if (page > 0 && pageCount != pages) return null;
        if (!content.contains('<table')) return null;
        final before = seen.length;
        final rows = RegExp(
          r'<tr\b[^>]*>.*?</tr>',
          dotAll: true,
          caseSensitive: false,
        ).allMatches(content);
        for (final row in rows) {
          final html = row.group(0)!;
          final id = RegExp(r'/viewsolution/(\d+)').firstMatch(html)?.group(1);
          if (id == null || !seen.add(id)) continue;
          final verdict =
              RegExp(
                    "<span\\b[^>]*title=[\"']([^\"']+)[\"']",
                    caseSensitive: false,
                  )
                  .allMatches(html)
                  .map((match) => match.group(1)!.toLowerCase())
                  .where(
                    (title) => RegExp(
                      r'accepted|wrong answer|limit exceeded|runtime error|compil(?:e|ation) error|internal error|presentation error|running|queued|judging',
                    ).hasMatch(title),
                  )
                  .firstOrNull;
          if (verdict == null) return null;
          if (RegExp(r'running|queued|judging').hasMatch(verdict)) {
            pending = true;
            continue;
          }
          total++;
          if (verdict == 'accepted') accepted++;
        }
        if (pageCount > 0 && seen.length == before) {
          final isTrailingEmpty =
              page == pages - 1 &&
              !content.contains('/viewsolution/') &&
              !content.contains('page-next-active') &&
              RegExp(
                r"""title=['"]No Recent Activity['"]|>\s*No Recent Activity\s*<""",
                caseSensitive: false,
              ).hasMatch(content);
          if (!isTrailingEmpty) return null;
        }
      }
      return SubmissionStats(
        accepted: accepted,
        total: total,
        // Pending verdicts may change without any new activity.
        checkedAt: pending ? null : DateTime.now(),
      );
    } on CodeChefRateLimit {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  /// Extract the profile's total, rather than path or contest counts.
  int _extractProblemsSolved(String html) {
    final text = html
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'&(?:nbsp|#160|#xA0);', caseSensitive: false), ' ');
    final match = RegExp(
      r'Total\s+Problems\s+Solved\s*:\s*([0-9][0-9,]*)',
      caseSensitive: false,
    ).firstMatch(text);
    if (match == null) return 0;
    return int.tryParse(match.group(1)!.replaceAll(',', '')) ?? 0;
  }

  /// Extract the `all_rating` JSON array from the embedded script.
  List<Map<String, dynamic>> _extractAllRating(String html) {
    try {
      final pattern = RegExp(
        r'(?:var|let|const)\s+all_rating\s*=\s*(\[.*?\])\s*;',
        dotAll: true,
      );
      final match = pattern.firstMatch(html);
      if (match == null) return [];

      final jsonStr = match.group(1);
      if (jsonStr == null) return [];

      final List<dynamic> decoded = jsonDecode(jsonStr);
      return decoded.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  /// Extract highest rating from `(Highest Rating X)`.
  int? _extractHighestRating(String html) {
    try {
      final pattern = RegExp(r'Highest\s+Rating\s+(\d+)');
      final match = pattern.firstMatch(html);
      if (match == null) return null;
      return int.tryParse(match.group(1)!);
    } catch (_) {
      return null;
    }
  }

  /// Extract contests attended from `<h3>Contests (N)</h3>`.
  int _extractContestsCount(String html) {
    try {
      final pattern = RegExp(r'Contests\s*\((\d+)\)');
      final match = pattern.firstMatch(html);
      if (match == null) return 0;
      return int.tryParse(match.group(1)!) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Extract avatar URL from the profile page.
  String? _extractAvatarUrl(String html) {
    try {
      // Look for profile image in the page
      final pattern = RegExp(
        '<img[^>]+src=["\']([^"\']*(?:avatar|profile|gravatar)[^"\']*)["\']',
        caseSensitive: false,
      );
      var match = pattern.firstMatch(html);
      if (match != null) return match.group(1);

      // Fallback: look for the user image class
      final fallback = RegExp(
        '<img[^>]+class=["\'][^"\']*user[^"\']*["\'][^>]+src=["\']([^"\']+)["\']',
        caseSensitive: false,
      );
      match = fallback.firstMatch(html);
      return match?.group(1);
    } catch (_) {
      return null;
    }
  }
}

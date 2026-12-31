import 'dart:convert';
import 'package:contest_tracker/data/services/codechef_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('CodeChef solved problems', () {
    Future<int?> fetchSolved(String html) async {
      final client = MockClient((request) async {
        expect(request.url.path, '/users/sunjeetkajla');
        return http.Response(html, 200);
      });
      addTearDown(client.close);
      final profile = await CodeChefService(
        client: client,
      ).fetchUserProfile('sunjeetkajla');
      expect(profile, isNotNull);
      return profile!.problemsSolved;
    }

    test(
      'reads the profile total independently of path and contest counts',
      () async {
        // Relevant headings from sunjeetkajla's public profile.
        expect(
          await fetchSolved('''
        <section class="rating-data-section problems-solved">
          <h3>Learning Paths (0)</h3>
          <h3>Practice Paths (3)</h3>
          <h3>Contests (1)</h3>
          <h3>Total Problems Solved: 44</h3>
        </section>
      '''),
          44,
        );
      },
    );

    test('handles formatting and thousands separators', () async {
      expect(
        await fetchSolved('''
        <h3>Total&nbsp;Problems\nSolved: <strong>1,234</strong></h3>
      '''),
        1234,
      );
    });

    test('preserves a genuine zero total', () async {
      expect(await fetchSolved('<h3>Total Problems Solved: 0</h3>'), 0);
    });

    test('does not use other counts when the total is unavailable', () async {
      expect(await fetchSolved('<h3>Contests (12)</h3>'), 0);
    });
  });

  group('CodeChef submission stats pagination', () {
    const emptyFinalPage = '''
      <table class="dataTable">
        <tbody>
          <tr><td colspan='5' title='No Recent Activity'><div align='center'>No Recent Activity</div></td></tr>
        </tbody>
      </table>
      <table class="problems"><tbody><tr>
        <td><a onclick="onload_getpage_recent_activity_user('prev');"><img src="https://cdn.codechef.com/sites/all/themes/abessive/images/page-prev-active.gif"/></a></td>
        <td></td>
      </tr></tbody></table>
    ''';

    test('accepts a trailing "No Recent Activity" page without next link', () async {
      final client = MockClient((request) async {
        final page = request.url.queryParameters['page'];
        if (page == '0') {
          return http.Response(
            jsonEncode({
              'max_page': 2,
              'content': '''
                <table class="dataTable"><tbody>
                  <tr><td><span title='accepted'></span><a href='/viewsolution/101'>View</a></td></tr>
                  <tr><td><span title='wrong answer'></span><a href='/viewsolution/102'>View</a></td></tr>
                </tbody></table>
                <a onclick="onload_getpage_recent_activity_user('next');"><img src="page-next-active.gif"/></a>
              ''',
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'max_page': 2, 'content': emptyFinalPage}),
          200,
        );
      });
      addTearDown(client.close);

      final stats = await CodeChefService(
        client: client,
      ).fetchSubmissionStats('sunjeetkajla');
      expect(stats, isNotNull);
      expect(stats!.accepted, 1);
      expect(stats.total, 2);
      expect(stats.checkedAt, isNotNull);
    });

    test('still rejects an empty non-final page', () async {
      final client = MockClient((request) async {
        final page = request.url.queryParameters['page'];
        if (page == '0') {
          return http.Response(
            jsonEncode({
              'max_page': 3,
              'content': '''
                <table class="dataTable"><tbody>
                  <tr><td><span title='accepted'></span><a href='/viewsolution/101'>View</a></td></tr>
                </tbody></table>
              ''',
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'max_page': 3, 'content': emptyFinalPage}),
          200,
        );
      });
      addTearDown(client.close);

      expect(
        await CodeChefService(
          client: client,
        ).fetchSubmissionStats('sunjeetkajla'),
        isNull,
      );
    });

    test('still rejects a final page with duplicate solution IDs', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'max_page': 2,
            'content': '''
              <table class="dataTable"><tbody>
                <tr><td><span title='accepted'></span><a href='/viewsolution/101'>View</a></td></tr>
              </tbody></table>
            ''',
          }),
          200,
        );
      });
      addTearDown(client.close);

      expect(
        await CodeChefService(
          client: client,
        ).fetchSubmissionStats('sunjeetkajla'),
        isNull,
      );
    });
  });
}

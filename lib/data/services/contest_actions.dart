import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/contest.dart';

class ContestActions {
  static const _channel = MethodChannel('codeneo/contests');

  static Future<void> previewWidget() =>
      _channel.invokeMethod<void>('previewWidget');

  static Future<void> updateWidget(List<Contest> contests) async {
    try {
      await _channel.invokeMethod<void>(
        'contests',
        contests
            .where((c) => !c.isFinished)
            .map(
              (c) => {
                'name': c.name,
                'platform': c.platform.displayName,
                'start': c.startTime.millisecondsSinceEpoch,
                'end': c.endTime.millisecondsSinceEpoch,
              },
            )
            .toList(),
      );
    } on MissingPluginException {
      // The launcher widget is Android-only.
    }
  }

  static Future<bool> addToCalendar(Contest contest) async {
    try {
      final opened = await _channel.invokeMethod<bool>('calendar', {
        'title': contest.name,
        'description': contest.url ?? '',
        'start': contest.startTime.millisecondsSinceEpoch,
        'end': contest.endTime.millisecondsSinceEpoch,
      });
      if (opened == true) return true;
    } on MissingPluginException {
      // Use the web editor when there is no native integration.
    }
    String stamp(DateTime date) =>
        '${date.toUtc().toIso8601String().split('.').first.replaceAll(RegExp('[-:]'), '')}Z';
    return launchUrl(
      Uri.https('calendar.google.com', '/calendar/render', {
        'action': 'TEMPLATE',
        'text': contest.name,
        'details': contest.url ?? '',
        'dates': '${stamp(contest.startTime)}/${stamp(contest.endTime)}',
      }),
      mode: LaunchMode.externalApplication,
    );
  }
}

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../models/heatmap_snapshot.dart';

class HeatmapWidget {
  static const channel = MethodChannel('codeneo/heatmap');

  static Future<void> sync(HeatmapSnapshot snapshot) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await channel.invokeMethod<void>(
        'update',
        snapshot.widgetData(DateTime.now()),
      );
    } on MissingPluginException {
      // Android host is absent in widget tests.
    } on PlatformException catch (error) {
      debugPrint('Heatmap sync failed: $error');
    }
  }

  static Future<void> preview(HeatmapSnapshot snapshot) async {
    await sync(snapshot);
    await channel.invokeMethod<void>('preview');
  }
}

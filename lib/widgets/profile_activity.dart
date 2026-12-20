import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/platform_utils.dart';
import '../data/models/codeforces_activity.dart';
import '../data/services/heatmap_widget.dart';
import '../providers/profile_provider.dart';
import 'activity_heatmap.dart';
import 'platform_widgets.dart';

/// Keep the filter when scrolling the heatmap off screen in the profile list.
class ProfileActivity extends StatefulWidget {
  const ProfileActivity({super.key});

  @override
  State<ProfileActivity> createState() => _ProfileActivityState();
}

class _ProfileActivityState extends State<ProfileActivity>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  HeatmapZone? _zone;
  Timer? _midnight;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next =
        _zone == HeatmapZone.public
            ? HeatmapZone.public.date(now).add(const Duration(hours: 21))
            : DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), _refreshDate);
  }

  void _refreshDate() {
    _scheduleMidnight();
    context.read<ProfileProvider>().refreshHeatmap();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshDate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<ProfileProvider>();
    final snapshot = provider.heatmap;
    final filter = snapshot.platform;
    final cf = filter == Platform.codeforces;
    if (_zone != snapshot.zone) {
      _zone = snapshot.zone;
      _scheduleMidnight();
    }
    return ActivityHeatmap(
      now: snapshot.zone.date(DateTime.now()),
      activityData: snapshot.activity,
      snapshot: snapshot,
      onPreview:
          Theme.of(context).platform == TargetPlatform.android
              ? () => HeatmapWidget.preview(snapshot)
              : null,
      platforms: filter == null ? provider.activityPlatforms : const [],
      missingPlatforms:
          filter == null ? provider.missingActivityPlatforms : const [],
      controls: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: PlatformFilterChips(
              selectedPlatform: filter,
              onSelected: provider.selectHeatmap,
            ),
          ),
          if (cf) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<HeatmapZone>(
                style: SegmentedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  textStyle: AppTypography.bodySmall,
                  visualDensity: VisualDensity.compact,
                ),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: HeatmapZone.local,
                    label: Text('Local time'),
                  ),
                  ButtonSegment(
                    value: HeatmapZone.public,
                    label: Text('Public (UTC+3)'),
                  ),
                ],
                selected: {snapshot.zone},
                onSelectionChanged:
                    (values) =>
                        provider.selectHeatmap(filter, zone: values.single),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

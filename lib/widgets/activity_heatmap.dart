import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../data/models/heatmap_snapshot.dart';
import '../data/models/user_profile.dart';
import '../core/utils/platform_utils.dart';
import 'platform_widgets.dart';

class ActivityHeatmap extends StatelessWidget {
  final HeatmapSnapshot? snapshot;
  final ActivityData? activityData;
  final DateTime? now;
  final List<Platform> platforms;
  final List<Platform> missingPlatforms;
  final Widget? controls;
  final VoidCallback? onPreview;

  const ActivityHeatmap({
    super.key,
    this.activityData,
    this.snapshot,
    this.controls,
    this.onPreview,
    this.now,
    this.platforms = const [],
    this.missingPlatforms = const [],
  });

  @override
  Widget build(BuildContext context) {
    final data = snapshot ?? HeatmapSnapshot(activity: activityData);
    final today =
        now == null ? data.zone.date(DateTime.now()) : ActivityData.day(now!);
    final cf = data.codeforces;
    final start = today.subtract(Duration(days: cf == null ? 179 : 364));
    final gridStart = start.subtract(Duration(days: start.weekday % 7));
    final weeks = (today.difference(gridStart).inDays + 7) ~/ 7;
    final activity = data.activity;
    final dateFormat = DateFormat.yMMMd();
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${data.platform?.displayName.toUpperCase() ?? 'COMBINED'} ACTIVITY',
                  style: AppTypography.labelMedium,
                ),
              ),
              if (onPreview != null)
                IconButton(
                  icon: const Icon(Icons.widgets_outlined, size: 20),
                  tooltip: 'Heatmap widget',
                  onPressed: onPreview,
                ),
            ],
          ),
          if (controls != null) ...[controls!, const SizedBox(height: 12)],
          if (platforms.isNotEmpty)
            Text(
              platforms.map((platform) => platform.displayName).join(' · '),
              style: AppTypography.bodySmall,
            ),
          if (missingPlatforms.isNotEmpty)
            Text(
              'Activity unavailable: ${missingPlatforms.map((platform) => platform.displayName).join(', ')}',
              style: AppTypography.bodySmall,
            ),
          if (activity == null)
            Text(
              'Activity unavailable. Add a handle or refresh your profile.',
              style: AppTypography.bodySmall,
            )
          else ...[
            Text(
              cf == null
                  ? 'Submissions · last 180 days'
                  : 'Problems solved · last 365 days',
              style: AppTypography.bodySmall,
            ),
            Text(
              '${dateFormat.format(start)} – ${dateFormat.format(today)}',
              style: AppTypography.bodySmall.copyWith(color: AppColors.outline),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Column(
                  children: [
                    const SizedBox(height: 18),
                    for (final label in ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                      SizedBox(
                        height: 12,
                        width: 16,
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: AppTypography.labelSmall.copyWith(
                              fontSize: 8,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var week = 0; week < weeks; week++)
                          _week(
                            gridStart.add(Duration(days: week * 7)),
                            start,
                            today,
                            data,
                            dateFormat,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Less', style: AppTypography.bodySmall),
                const SizedBox(width: 6),
                for (final color in data.colors)
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(right: 2),
                    color: Color(color),
                  ),
                const SizedBox(width: 4),
                Text('More', style: AppTypography.bodySmall),
                const Spacer(),
                const Icon(
                  Icons.swap_horiz,
                  size: 16,
                  color: AppColors.outline,
                ),
              ],
            ),
            if (cf != null)
              Text(
                'Light green marks attempts without a solve.',
                style: AppTypography.bodySmall,
              ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                Text(
                  '${activity.currentStreakAt(today)} DAY CURRENT STREAK',
                  style: AppTypography.labelSmall,
                ),
                Text(
                  '${activity.activeDaysBetween(start, today)} ACTIVE DAYS',
                  style: AppTypography.labelSmall,
                ),
              ],
            ),
            if (cf != null) ...[
              const Divider(height: 24),
              Table(
                columnWidths: const {0: FlexColumnWidth(1.3)},
                children: [
                  TableRow(
                    children: [
                      for (final label in ['Period', 'Solved', 'Best streak'])
                        Text(
                          label,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.outline,
                          ),
                        ),
                    ],
                  ),
                  for (final period in [
                    ('All time', null),
                    ('365 days', 365),
                    ('30 days', 30),
                  ])
                    _summary(period.$1, cf.summary(today, days: period.$2)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Based on public submissions.',
                style: AppTypography.bodySmall,
              ),
            ],
          ],
        ],
      ),
    );
  }

  TableRow _summary(String period, ({int solved, int best}) stats) => TableRow(
    children: [
      for (final value in [
        period,
        '${stats.solved}',
        '${stats.best} ${stats.best == 1 ? 'day' : 'days'}',
      ])
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(value, style: AppTypography.bodyMedium),
        ),
    ],
  );

  Widget _week(
    DateTime first,
    DateTime start,
    DateTime today,
    HeatmapSnapshot data,
    DateFormat format,
  ) {
    final dates = List.generate(7, (i) => first.add(Duration(days: i)));
    final month =
        dates
            .where((d) => d.day == 1 && !d.isBefore(start) && !d.isAfter(today))
            .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 18,
          width: 12,
          child: OverflowBox(
            alignment: Alignment.topLeft,
            maxWidth: 32,
            child: Text(
              month == null ? '' : DateFormat.MMM().format(month),
              style: AppTypography.labelSmall.copyWith(fontSize: 8),
            ),
          ),
        ),
        for (final date in dates)
          if (date.isBefore(start) || date.isAfter(today))
            const SizedBox(width: 12, height: 12)
          else
            Tooltip(
              triggerMode: TooltipTriggerMode.tap,
              message: _description(date, data, format),
              child: Container(
                key: ValueKey(date),
                width: 11,
                height: 11,
                margin: const EdgeInsets.only(right: 1, bottom: 1),
                decoration: BoxDecoration(
                  color: Color(data.colors[data.level(date)]),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
      ],
    );
  }

  String _description(DateTime date, HeatmapSnapshot data, DateFormat format) {
    final count = data.activity!.submissionCalendar[date] ?? 0;
    final solved = data.codeforces?.solvedOn(date);
    final prefix = solved == null ? '' : '$solved solved · ';
    return '${format.format(date)}: $prefix$count ${count == 1 ? 'submission' : 'submissions'}';
  }
}

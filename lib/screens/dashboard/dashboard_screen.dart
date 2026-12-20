import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/platform_utils.dart';
import '../../data/models/contest.dart';
import '../../data/services/contest_actions.dart';
import '../../providers/contest_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/platform_widgets.dart';
import '../../widgets/nothing_toggle.dart';

/// Main contest dashboard screen.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ContestProvider>(
      builder: (context, provider, _) {
        return RefreshIndicator(
          color: AppColors.primary,
          backgroundColor: AppColors.surfaceContainer,
          onRefresh: () => provider.fetchContests(),
          child: CustomScrollView(
            slivers: [
              // App bar
              SliverAppBar(
                floating: true,
                backgroundColor: AppColors.background,
                title: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'CodeNeo',
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.outline,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'DASHBOARD',
                        style: AppTypography.labelLarge.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  if (Theme.of(context).platform == TargetPlatform.android)
                    IconButton(
                      tooltip: 'Home screen widget',
                      icon: const Icon(Icons.widgets_outlined, size: 20),
                      onPressed:
                          provider.isLoading
                              ? null
                              : ContestActions.previewWidget,
                    ),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: () => provider.fetchContests(),
                  ),
                ],
              ),

              // Content
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const SizedBox(height: 8),

                    if (provider.isLoading) const LinearProgressIndicator(),
                    if (provider.failed.isNotEmpty)
                      Text(
                        'Refresh failed for ${provider.failed.map((p) => p.displayName).join(', ')}. Showing saved contests where available.',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    if (provider.alertWarning != null)
                      Text(
                        provider.alertWarning!,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    const SizedBox(height: 12),
                    // Hero contest card
                    if (provider.nextContest case final next?)
                      _HeroContestCard(contest: next),

                    const SizedBox(height: 32),

                    // Section header
                    Text('CONTESTS', style: AppTypography.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      '${provider.upcomingContests.length} LIVE & UPCOMING',
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.outline,
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Platform filters
                    PlatformFilterChips(
                      selectedPlatform: provider.filterPlatform,
                      onSelected: (p) => provider.setFilter(p),
                    ),

                    const SizedBox(height: 20),

                    // Contest list
                    if (provider.isLoading && provider.upcomingContests.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(40),
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                            strokeWidth: 2,
                          ),
                        ),
                      )
                    else if (provider.upcomingContests.isEmpty)
                      _EmptyState(failed: provider.failed.isNotEmpty)
                    else
                      ...provider.upcomingContests.map(
                        (c) => _ContestListItem(contest: c),
                      ),

                    // Past contests header
                    if (provider.pastContests.isNotEmpty) ...[
                      const SizedBox(height: 32),
                      Text(
                        'PAST CONTESTS',
                        style: AppTypography.labelLarge.copyWith(
                          color: AppColors.outline,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ...provider.pastContests
                          .take(5)
                          .map(
                            (c) => _ContestListItem(contest: c, isPast: true),
                          ),
                    ],

                    const SizedBox(height: 16),

                    Text(
                      'LAST SYNC · LOCAL TIME',
                      style: AppTypography.labelMedium,
                    ),
                    for (final p in Platform.values)
                      Text(
                        '${p.displayName}   ${provider.updated(p) == null ? '—' : AppDateUtils.formatLocal(provider.updated(p)!)}',
                        style: AppTypography.bodySmall,
                      ),
                    const SizedBox(height: 100),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Hero card for the next upcoming contest.
class _HeroContestCard extends StatelessWidget {
  final Contest contest;

  const _HeroContestCard({required this.contest});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.surfaceContainerHigh, AppColors.surfaceContainer],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlatformBadge(platform: contest.platform, size: 28),
              const SizedBox(width: 8),
              Text(
                contest.platform.displayName.toUpperCase(),
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.outline,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color:
                      contest.isRunning
                          ? AppColors.success.withValues(alpha: 0.2)
                          : AppColors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  contest.isRunning ? 'LIVE' : 'NEXT',
                  style: AppTypography.labelSmall.copyWith(
                    color:
                        contest.isRunning
                            ? AppColors.success
                            : AppColors.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            contest.name.toUpperCase(),
            style: AppTypography.headlineLarge,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                contest.isRunning ? 'STARTED' : 'STARTS AT',
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.outline,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                AppDateUtils.formatLocal(contest.startTime),
                style: AppTypography.titleMedium.copyWith(
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'LOCAL',
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'UTC: ${AppDateUtils.formatUtc(contest.startTime)}',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),

          // Countdown
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer_outlined, color: AppColors.primary, size: 16),
                const SizedBox(width: 8),
                _Countdown(
                  contest.startTime,
                  style: AppTypography.labelLarge.copyWith(
                    color: AppColors.primary,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // CTA buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _openContest(contest),
                  child: Text(
                    contest.isRunning ? 'JOIN CONTEST' : 'REGISTER NOW',
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: IconButton(
                  tooltip: 'Add to calendar',
                  onPressed: () => _calendar(context, contest),
                  icon: const Icon(
                    Icons.event_available_outlined,
                    size: 18,
                    color: AppColors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _calendar(BuildContext context, Contest contest) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    if (await ContestActions.addToCalendar(contest)) return;
  } catch (_) {
    // A device may have neither a calendar editor nor a browser.
  }
  messenger.showSnackBar(
    const SnackBar(content: Text('Unable to open a calendar editor.')),
  );
}

Future<void> _openContest(Contest contest) async {
  if (contest.url != null) {
    final uri = Uri.parse(contest.url!);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

/// Individual contest list item.
class _ContestListItem extends StatelessWidget {
  final Contest contest;
  final bool isPast;

  const _ContestListItem({required this.contest, this.isPast = false});

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      color:
          isPast ? AppColors.surfaceContainerLow : AppColors.surfaceContainer,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlatformBadge(platform: contest.platform, size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  contest.platform.displayName.toUpperCase(),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.outline,
                    fontSize: 9,
                  ),
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: () => _openContest(contest),
                  child: Text(
                    contest.name.toUpperCase(),
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!isPast)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _calendar(context, contest),
                    icon: const Icon(Icons.event_available_outlined, size: 16),
                    label: const Text("Add to calendar"),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      AppDateUtils.formatLocal(contest.startTime),
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'LOCAL',
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.outlineVariant,
                        fontSize: 9,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      AppDateUtils.formatDuration(contest.duration),
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.outline,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!isPast && contest.isUpcoming)
            Consumer2<ContestProvider, SettingsProvider>(
              builder: (_, contestProv, settingsProv, __) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _Countdown(
                      contest.startTime,
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.primary,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    NothingToggle(
                      value: contest.notificationsEnabled,
                      onChanged: (_) {
                        contestProv.toggleContestNotification(
                          contest,
                          settingsProv.settings,
                        );
                      },
                      width: 44,
                      height: 24,
                    ),
                  ],
                );
              },
            )
          else
            Text(
              contest.isRunning
                  ? 'LIVE'
                  : AppDateUtils.relativeTime(contest.startTime),
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.outline,
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool failed;
  const _EmptyState({required this.failed});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Icon(
            Icons.event_busy_outlined,
            size: 48,
            color: AppColors.outlineVariant,
          ),
          const SizedBox(height: 16),
          Text(
            failed ? 'NO AVAILABLE CONTESTS' : 'NO UPCOMING CONTESTS',
            style: AppTypography.labelLarge.copyWith(color: AppColors.outline),
          ),
          const SizedBox(height: 8),
          Text(
            'Pull down to refresh contest data from all platforms.',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.outlineVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  final DateTime start;
  final TextStyle style;
  const _Countdown(this.start, {required this.style});

  @override
  Widget build(BuildContext context) {
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    return StreamBuilder<int>(
      stream: Stream.periodic(const Duration(minutes: 1), (tick) => tick),
      builder: (_, _) => Text(AppDateUtils.countdown(start), style: style),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../providers/settings_provider.dart';
import '../../providers/contest_provider.dart';
import '../../widgets/nothing_toggle.dart';
import '../../widgets/platform_widgets.dart';
import '../../data/services/notification_service.dart';

/// Alerts Config screen — notification timing and platform toggles.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<SettingsProvider, ContestProvider>(
      builder: (context, settingsProv, contestProv, _) {
        final settings = settingsProv.settings;

        return CustomScrollView(
          slivers: [
            // App bar
            SliverAppBar(
              floating: true,
              backgroundColor: AppColors.background,
              title: Row(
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
                    'NOTIFS',
                    style: AppTypography.labelLarge.copyWith(
                      color: AppColors.onSurface,
                    ),
                  ),
                ],
              ),
            ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const SizedBox(height: 8),

                  Text('CONTEST ALERTS', style: AppTypography.headlineSmall),
                  const SizedBox(height: 8),
                  Text(
                    'Choose when to get reminders on this device.',
                    style: AppTypography.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  // Master Status
                  SurfaceCard(
                    color:
                        settings.masterEnabled
                            ? AppColors.surfaceContainerHigh
                            : AppColors.surfaceContainerLow,
                    child: Column(
                      children: [
                        Icon(
                          settings.masterEnabled
                              ? Icons.sensors
                              : Icons.sensors_off,
                          color:
                              settings.masterEnabled
                                  ? AppColors.primary
                                  : AppColors.outline,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'STATUS',
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.outline,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          settings.masterEnabled ? 'ACTIVE' : 'INACTIVE',
                          style: AppTypography.headlineMedium.copyWith(
                            color:
                                settings.masterEnabled
                                    ? AppColors.primary
                                    : AppColors.outline,
                          ),
                        ),
                        const SizedBox(height: 16),
                        NothingToggle(
                          value: settings.masterEnabled,
                          onChanged: (val) async {
                            settingsProv.updateSetting((s) {
                              s.masterEnabled = val;
                            });

                            // Ask for notification permissions if the user is turning them on
                            if (val) {
                              await contestProv.requestAlertPermissions();
                            }

                            contestProv.rescheduleNotifications(
                              settingsProv.settings,
                            );
                          },
                          width: 60,
                          height: 32,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  if (contestProv.alertWarning != null)
                    Text(
                      contestProv.alertWarning!,
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  Text('REMIND ME', style: AppTypography.labelLarge),
                  const SizedBox(height: 16),
                  // Timing toggles
                  _TimingToggle(
                    title: '1 DAY PRIOR',
                    subtitle: '24 hours before start',
                    value: settings.dayBefore,
                    enabled: settings.masterEnabled,
                    onChanged: (val) {
                      settingsProv.updateSetting((s) => s.dayBefore = val);
                      contestProv.rescheduleNotifications(
                        settingsProv.settings,
                      );
                    },
                  ),
                  _TimingToggle(
                    title: '12 HOURS PRIOR',
                    subtitle: '12 hours before start',
                    value: settings.twelveHours,
                    enabled: settings.masterEnabled,
                    onChanged: (val) {
                      settingsProv.updateSetting((s) => s.twelveHours = val);
                      contestProv.rescheduleNotifications(
                        settingsProv.settings,
                      );
                    },
                  ),
                  _TimingToggle(
                    title: '5 HOURS PRIOR',
                    subtitle: 'Five hours before start',
                    value: settings.fiveHours,
                    enabled: settings.masterEnabled,
                    onChanged: (val) {
                      settingsProv.updateSetting((s) => s.fiveHours = val);
                      contestProv.rescheduleNotifications(
                        settingsProv.settings,
                      );
                    },
                  ),
                  _TimingToggle(
                    title: '1 HOUR PRIOR',
                    subtitle: 'One hour before start',
                    value: settings.oneHour,
                    enabled: settings.masterEnabled,
                    onChanged: (val) {
                      settingsProv.updateSetting((s) => s.oneHour = val);
                      contestProv.rescheduleNotifications(
                        settingsProv.settings,
                      );
                    },
                  ),
                  _TimingToggle(
                    title: '30 MINS PRIOR',
                    subtitle: 'Half an hour before start',
                    value: settings.thirtyMinutes,
                    enabled: settings.masterEnabled,
                    onChanged: (val) {
                      settingsProv.updateSetting((s) => s.thirtyMinutes = val);
                      contestProv.rescheduleNotifications(
                        settingsProv.settings,
                      );
                    },
                  ),

                  const SizedBox(height: 8),

                  // Contest started (special style)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.rocket_launch,
                            color: AppColors.primary,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CONTEST STARTED',
                                style: AppTypography.titleSmall.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'When the contest goes live',
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        NothingToggle(
                          value: settings.contestStart,
                          onChanged:
                              settings.masterEnabled
                                  ? (val) {
                                    settingsProv.updateSetting(
                                      (s) => s.contestStart = val,
                                    );
                                    contestProv.rescheduleNotifications(
                                      settingsProv.settings,
                                    );
                                  }
                                  : (_) {},
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Platform priority
                  Text('PLATFORMS', style: AppTypography.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Choose which platforms can send reminders.',
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.outline,
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: _PlatformToggleChip(
                          label: 'LEETCODE',
                          shortCode: 'LC',
                          isActive: settings.leetcodeEnabled,
                          color: AppColors.leetcodeAccent,
                          onTap: () {
                            settingsProv.updateSetting((s) {
                              s.leetcodeEnabled = !s.leetcodeEnabled;
                            });
                            contestProv.rescheduleNotifications(settings);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PlatformToggleChip(
                          label: 'CODEFORCES',
                          shortCode: 'CF',
                          isActive: settings.codeforcesEnabled,
                          color: AppColors.codeforcesAccent,
                          onTap: () {
                            settingsProv.updateSetting((s) {
                              s.codeforcesEnabled = !s.codeforcesEnabled;
                            });
                            contestProv.rescheduleNotifications(settings);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _PlatformToggleChip(
                          label: 'CODECHEF',
                          shortCode: 'CC',
                          isActive: settings.codechefEnabled,
                          color: AppColors.codechefAccent,
                          onTap: () {
                            settingsProv.updateSetting((s) {
                              s.codechefEnabled = !s.codechefEnabled;
                            });
                            contestProv.rescheduleNotifications(settings);
                          },
                        ),
                      ),
                      const Expanded(child: SizedBox()),
                    ],
                  ),

                  const SizedBox(height: 32),

                  // Test Notification Button
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await NotificationService().testNotification(
                            preview: contestProv.nextContest,
                          );
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Test scheduled for 5 seconds from now.',
                              ),
                            ),
                          );
                        } catch (_) {
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Check notification permissions and try again.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.bug_report_outlined),
                      label: const Text('SEND TEST NOTIFICATION'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 100),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TimingToggle extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _TimingToggle({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: enabled ? AppColors.onSurface : AppColors.outline,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          NothingToggle(
            value: value && enabled,
            onChanged: enabled ? onChanged : (_) {},
          ),
        ],
      ),
    );
  }
}

class _PlatformToggleChip extends StatelessWidget {
  final String label;
  final String shortCode;
  final bool isActive;
  final Color color;
  final VoidCallback onTap;

  const _PlatformToggleChip({
    required this.label,
    required this.shortCode,
    required this.isActive,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color:
              isActive
                  ? AppColors.surfaceContainerHigh
                  : AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                _getLogoPath(),
                width: 24,
                height: 24,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: AppTypography.labelSmall.copyWith(
                  color: isActive ? AppColors.onSurface : AppColors.outline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getLogoPath() {
    switch (shortCode) {
      case 'LC':
        return 'assets/logos/leetcodelogo.png';
      case 'CF':
        return 'assets/logos/code-forces.png';
      case 'CC':
        return 'assets/logos/codecheflogo.png';
      default:
        return 'assets/logos/leetcodelogo.png';
    }
  }
}

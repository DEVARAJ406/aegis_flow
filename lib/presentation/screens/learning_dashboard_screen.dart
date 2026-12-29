import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/behavioral_samples.dart';
import '../providers/aegis_providers.dart';
import '../widgets/security_widgets.dart';

/// Step 6 — Learning Phase Dashboard.
class LearningDashboardScreen extends ConsumerWidget {
  const LearningDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(aegisProvider);
    final pct = (state.learningProgress * 100).round();

    return Scaffold(
      appBar: AppBar(title: const Text('Learning Phase')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // Duration Banner
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.trustBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.trustBlue.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      state.selectedDuration.label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.trustBlue,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Day ${state.learningDay} of ${state.selectedDuration.days}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              // Circular Progress Ring
              SizedBox(
                width: 174,
                height: 174,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: state.learningProgress,
                      strokeWidth: 14,
                      backgroundColor: Theme.of(context).dividerColor,
                      color: AppColors.trustBlue,
                      strokeCap: StrokeCap.round,
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$pct%',
                            style: const TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                          ),
                          const Text(
                            'Baseline Ready',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const PrivacyBadge(
                label: 'Calibrated — Running quietly in background',
                color: AppColors.safeEmerald,
                icon: Icons.check_circle_outline_rounded,
              ),
              const SizedBox(height: 24),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Baseline Status',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < state.modalities.length; i++) ...[
                      Builder(
                        builder: (context) {
                          final m = state.modalities[i];
                          final color = switch (m.status) {
                            ModalityStatus.stable => AppColors.safeEmerald,
                            ModalityStatus.calibrating => AppColors.trustBlue,
                            ModalityStatus.building => AppColors.warningAmber,
                          };
                          return ListTile(
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                m.id == 'typing'
                                    ? Icons.keyboard_rounded
                                    : m.id == 'usage'
                                        ? Icons.apps_rounded
                                        : Icons.sensors_rounded,
                                color: color,
                              ),
                            ),
                            title: Text(
                              m.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${m.sampleCount} anonymized vectors',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: m.progress,
                                    minHeight: 5,
                                    color: color,
                                    backgroundColor:
                                        Theme.of(context).dividerColor,
                                  ),
                                ),
                              ],
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                m.status.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      if (i < state.modalities.length - 1) const Divider(),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const GlobalSecurityModeCard(),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: () async {
                  await ref.read(aegisProvider.notifier).completeRegistration(
                        enableActiveMode:
                            state.securityMode == SecurityMode.active,
                      );
                  if (context.mounted) {
                    context.go('/dashboard');
                  }
                },
                child: const Text('Go to Active Security Dashboard'),
              ),
              const SizedBox(height: 8),
              Text(
                'Transitioning to Full Protection on Day ${state.selectedDuration.days}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

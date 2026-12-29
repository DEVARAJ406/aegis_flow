import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/behavioral_samples.dart';
import '../providers/aegis_providers.dart';

/// Step 5 — Behavioral Data Collection Setup.
class LearningSetupScreen extends ConsumerWidget {
  const LearningSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Learning Period Setup')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.deepNavy,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/images/aegisflow_logo.png',
                      width: 48,
                      height: 48,
                      errorBuilder: (_, __, ___) => const Icon(
                        Icons.shield_rounded,
                        color: AppColors.cyberCyan,
                        size: 40,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Learn How You Use Your Phone',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Builds your personal safety pattern quietly before auto-locking begins.',
                            style: TextStyle(
                              color: Color(0xFFCBD5E1),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Duration',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<LearningDurationOption>(
                initialValue: state.selectedDuration,
                items: LearningDurationOption.values
                    .map(
                      (option) => DropdownMenuItem(
                        value: option,
                        child: Text(option.label),
                      ),
                    )
                    .toList(),
                onChanged: (option) {
                  if (option != null) {
                    controller.configureLearningSetup(duration: option);
                  }
                },
              ),
              const SizedBox(height: 24),
              const Text(
                'What to Learn',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.keyboard_outlined,
                          color: AppColors.safeEmerald),
                      title: const Text('Typing & Touch Cadence',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text(
                          'Dwell, flight, digram timing & swipe kinematics'),
                      value: state.modalityTypingEnabled,
                      onChanged: (v) =>
                          controller.configureLearningSetup(typing: v),
                    ),
                    const Divider(),
                    SwitchListTile(
                      secondary: const Icon(Icons.apps_rounded,
                          color: AppColors.trustBlue),
                      title: const Text('App Usage Rhythm',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text(
                          'Coarse session pacing (never inspects content)'),
                      value: state.modalityAppUsageEnabled,
                      onChanged: (v) =>
                          controller.configureLearningSetup(appUsage: v),
                    ),
                    const Divider(),
                    SwitchListTile(
                      secondary: const Icon(Icons.screen_rotation_rounded,
                          color: AppColors.cyberCyan),
                      title: const Text('Motion & Posture',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text(
                          'Grip tilt, micro-tremor & anti-snatch baseline'),
                      value: state.modalityMotionEnabled,
                      onChanged: (v) =>
                          controller.configureLearningSetup(motion: v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              ElevatedButton(
                onPressed: () {
                  controller.startLearningPeriod();
                  context.push('/learning-phase');
                },
                child: const Text('Start Learning Period'),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: () async {
                    await controller.completeRegistration(
                      enableActiveMode: true,
                    );
                    if (context.mounted) {
                      context.go('/dashboard');
                    }
                  },
                  child: const Text('Skip for now'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

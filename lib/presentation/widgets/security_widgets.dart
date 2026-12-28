import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/behavioral_samples.dart';
import '../providers/aegis_providers.dart';

/// Animated pulsing shield indicator shown while real-time guard is active.
class PulsingShieldBadge extends StatefulWidget {
  const PulsingShieldBadge({
    super.key,
    required this.active,
    required this.color,
    this.icon = Icons.shield_rounded,
    this.size = 44,
  });

  final bool active;
  final Color color;
  final IconData icon;
  final double size;

  @override
  State<PulsingShieldBadge> createState() => _PulsingShieldBadgeState();
}

class _PulsingShieldBadgeState extends State<PulsingShieldBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant PulsingShieldBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, child) {
        final t = widget.active ? _controller.value : 0.0;
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: 0.14 + t * 0.14),
            boxShadow: [
              if (widget.active)
                BoxShadow(
                  color: widget.color.withValues(alpha: 0.18 + t * 0.25),
                  blurRadius: 10 + t * 14,
                  spreadRadius: t * 3,
                ),
            ],
          ),
          child: child,
        );
      },
      child: Icon(
        widget.icon,
        color: widget.color,
        size: widget.size * 0.54,
      ),
    );
  }
}

/// Compact pill badge used across onboarding, dashboard & privacy views.
class PrivacyBadge extends StatelessWidget {
  const PrivacyBadge({
    super.key,
    this.label = '100% On-Device • Content-Blind',
    this.color = AppColors.safeEmerald,
    this.icon = Icons.verified_user_rounded,
  });

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Step 11 — Global Security Mode Toggle Card / Sheet.
/// Allows instant switching between Learning Mode and Active Security Mode.
class GlobalSecurityModeCard extends ConsumerWidget {
  const GlobalSecurityModeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(aegisProvider.select((s) => s.securityMode));
    final isActive = mode == SecurityMode.active;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: (isActive ? AppColors.trustBlue : AppColors.warningAmber)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isActive ? Icons.shield_rounded : Icons.psychology_rounded,
                color: isActive ? AppColors.trustBlue : AppColors.warningAmber,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isActive
                        ? 'Active Security (Lock) Mode'
                        : 'Learning Mode (Passive)',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isActive
                        ? 'Enforces real-time biometric/PIN locks on anomalous behavior.'
                        : 'Continuously refines baseline profile with auto-locking paused.',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: isActive,
              onChanged: (val) {
                ref.read(aegisProvider.notifier).setSecurityMode(
                      val ? SecurityMode.active : SecurityMode.learning,
                    );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive Threat Simulator Bottom Sheet (Step 7 live reviewer demo).
class ThreatSimulatorSheet extends ConsumerWidget {
  const ThreatSimulatorSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: AppColors.trustBlue),
              const SizedBox(width: 8),
              const Text(
                'Live Threat Simulator',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              PrivacyBadge(
                label: 'T_t: ${state.latestSnapshot.trustScore.round()}',
                color: AppColors.forTrustScore(state.latestSnapshot.trustScore),
                icon: Icons.speed_rounded,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Inject synthetic non-semantic sensor & kinematic streams into the 8-stage pipeline to watch the Trust Score react in real time.',
            style: TextStyle(
              fontSize: 13,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 16),
          _ScenarioTile(
            title: 'Normal Owner',
            subtitle: 'Expected dwell/flight rhythm, calm grip angle (T_t stays 88–97)',
            icon: Icons.verified_user_rounded,
            color: AppColors.safeEmerald,
            selected: state.simulationScenario == SimulationScenario.normalOwner,
            onTap: () => controller
                .setSimulationScenario(SimulationScenario.normalOwner),
          ),
          const SizedBox(height: 10),
          _ScenarioTile(
            title: 'Different User / Impostor',
            subtitle: 'Divergent swipe velocity & typing cadence (soft decay → lock)',
            icon: Icons.person_off_rounded,
            color: AppColors.warningAmber,
            selected: state.simulationScenario == SimulationScenario.impostorUser,
            onTap: () => controller
                .setSimulationScenario(SimulationScenario.impostorUser),
          ),
          const SizedBox(height: 10),
          _ScenarioTile(
            title: 'Snatch-and-Run Spike',
            subtitle: 'Abrupt inertial impulse spike + grip flip (immediate lock)',
            icon: Icons.warning_amber_rounded,
            color: AppColors.criticalRed,
            selected: state.simulationScenario == SimulationScenario.snatchAndRun,
            onTap: () => controller
                .setSimulationScenario(SimulationScenario.snatchAndRun),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () {
              controller.completeTwoStepUnlock(method: 'Simulator Reset');
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reset & Restore Owner Trust (95)'),
          ),
        ],
      ),
    );
  }
}

class _ScenarioTile extends StatelessWidget {
  const _ScenarioTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color.withValues(alpha: 0.12) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : Theme.of(context).dividerColor,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, color: color, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

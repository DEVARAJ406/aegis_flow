import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../providers/aegis_providers.dart';
import '../widgets/security_widgets.dart';

/// Step 8 — Emergency / Freeze Alert Lock.
/// High-contrast dark-crimson gradient alert triggered when `T_t < freezeThreshold`
/// (after grace period expires) OR when a verified paired peer sends `CMD_FREEZE`.
/// Blocks screenshots via `FLAG_SECURE` and requires 2-step Owner unlock (PIN -> Biometric).
class EmergencyLockScreen extends ConsumerStatefulWidget {
  const EmergencyLockScreen({super.key});

  @override
  ConsumerState<EmergencyLockScreen> createState() =>
      _EmergencyLockScreenState();
}

class _EmergencyLockScreenState extends ConsumerState<EmergencyLockScreen> {
  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
    ref.read(nativeBridgeProvider).setFlagSecure(true);
  }

  void _showTrustedContacts() {
    final contacts = ref.read(aegisProvider).trustedContacts;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Call Trusted Contact',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Emergency dialer & whitelisted contacts stay accessible while all other apps remain frozen.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            for (final c in contacts)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor:
                      AppColors.criticalRed.withValues(alpha: 0.14),
                  child: const Icon(Icons.call_rounded,
                      color: AppColors.criticalRed),
                ),
                title: Text(c.name,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${c.relation} • ${c.phone}'),
                trailing: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.criticalRed,
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Dialing ${c.name} (${c.phone})...'),
                      ),
                    );
                  },
                  child: const Text('Call'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aegisProvider);
    final score = state.latestSnapshot.trustScore.round();

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF450A0A),
                Color(0xFF7F1D1D),
                Color(0xFF0F172A),
              ],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(minHeight: constraints.maxHeight - 40),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color:
                                  AppColors.criticalRed.withValues(alpha: 0.65),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.warning_rounded,
                                  size: 16, color: Color(0xFFFCA5A5)),
                              SizedBox(width: 6),
                              Text(
                                'ALL-APP SECURITY FREEZE ACTIVE',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        const PulsingShieldBadge(
                          active: true,
                          color: AppColors.criticalRed,
                          icon: Icons.gpp_bad_rounded,
                          size: 116,
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Unusual Behavior Detected',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${state.emergencyFreezeReason}. Non-emergency apps are intercepted and locked until Owner identity is confirmed.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFFFCA5A5)
                                  .withValues(alpha: 0.45),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.trending_down_rounded,
                                  color: Color(0xFFFCA5A5)),
                              const SizedBox(width: 8),
                              Text(
                                'Trust Score Dropped: $score (Min ${state.freezeThreshold.round()})',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Unlock with your Owner PIN or Fingerprint / Face ID',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF93C5FD),
                            ),
                          ),
                        ),
                        const Spacer(flex: 2),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.deepNavy,
                          ),
                          onPressed: () => context.push('/verify?fromLock=1'),
                          icon: const Icon(Icons.lock_open_rounded),
                          label: const Text('Verify Identity Now'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(
                                color: Color(0xFFFCA5A5), width: 1.4),
                          ),
                          onPressed: _showTrustedContacts,
                          icon: const Icon(Icons.call_rounded),
                          label: const Text('Call Trusted Contact'),
                        ),
                        const SizedBox(height: 6),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFE2E8F0),
                          ),
                          onPressed: () => context.push('/emergency-apps'),
                          icon: const Icon(Icons.apps_rounded, size: 18),
                          label: const Text('Emergency Apps'),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Screenshots blocked for safety',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

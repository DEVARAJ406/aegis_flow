import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../providers/aegis_providers.dart';

/// Step 8 — Emergency / Freeze Alert Lock.
/// High-contrast red alert screen triggered automatically when `T_t < 40`
/// in Active Security Mode. Blocks screenshots via `FLAG_SECURE`.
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
              'Emergency contact dialer works even while sensitive apps stay frozen.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            for (final c in contacts)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppColors.criticalRed.withValues(alpha: 0.14),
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
        backgroundColor: const Color(0xFFFEF2F2),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              children: [
                // Top Alert Pill
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.criticalRed.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppColors.criticalRed.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.warning_rounded,
                          size: 16, color: AppColors.criticalRed),
                      SizedBox(width: 6),
                      Text(
                        'SECURITY FREEZE ACTIVE',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: AppColors.criticalRed,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: AppColors.criticalRed,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.criticalRed.withValues(alpha: 0.35),
                        blurRadius: 34,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.gpp_bad_rounded,
                    size: 62,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'Unusual Behavior Detected',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: AppColors.deepNavy,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Device temporarily frozen for protection. Sensitive apps have been masked pending Owner verification.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.criticalRed.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.trending_down_rounded,
                          color: AppColors.criticalRed),
                      const SizedBox(width: 8),
                      Text(
                        'Trust Score Dropped: $score',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.criticalRed,
                        ),
                      ),
                    ],
                  ),
                ),
                if (state.latestSnapshot.snatchSpikeDetected) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Cause: Sudden inertial snatch-and-run spike',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.criticalRed,
                    ),
                  ),
                ],
                const Spacer(flex: 2),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.deepNavy,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => context.push('/verify?fromLock=1'),
                  icon: const Icon(Icons.fingerprint_rounded),
                  label: const Text('Verify Identity Now'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.criticalRed,
                    side: const BorderSide(
                        color: AppColors.criticalRed, width: 1.5),
                    backgroundColor: Colors.white,
                  ),
                  onPressed: _showTrustedContacts,
                  icon: const Icon(Icons.call_rounded),
                  label: const Text('Call Trusted Contact'),
                ),
                const SizedBox(height: 10),
                const Text(
                  'FLAG_SECURE enabled • Screenshots blocked',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

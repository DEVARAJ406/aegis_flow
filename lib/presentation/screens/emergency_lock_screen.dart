import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/behavioral_samples.dart';
import '../providers/aegis_providers.dart';
import '../widgets/pin_pad_widget.dart';
import '../widgets/security_widgets.dart';

/// Screen 8 — Emergency / Freeze Alert Lock.
///
/// Strictly enforces 2-step unlock:
///   FROZEN -> Step 1 of 2 (Master PIN) -> Step 2 of 2 (Fingerprint / Face) -> UNLOCKED
/// Entering the Emergency / Guest PIN opens ONLY the whitelisted Emergency Apps page.
class EmergencyLockScreen extends ConsumerStatefulWidget {
  const EmergencyLockScreen({super.key});

  @override
  ConsumerState<EmergencyLockScreen> createState() =>
      _EmergencyLockScreenState();
}

class _EmergencyLockScreenState extends ConsumerState<EmergencyLockScreen> {
  String _pinEntry = '';
  String? _error;
  bool _biometricPromptedForThisUnlock = false;
  bool _biometricUnavailable = false;
  bool _biometricBusy = false;
  String? _biometricMessage;

  @override
  void initState() {
    super.initState();
    unawaited(HapticFeedback.heavyImpact());
    unawaited(ref.read(nativeBridgeProvider).setFlagSecure(true));
  }

  Future<void> _submitPin() async {
    final controller = ref.read(aegisProvider.notifier);
    final state = ref.read(aegisProvider);
    if (state.isPinInCooldown || _pinEntry.length < 4) return;

    // 1. Check Owner Master PIN first (Step 1 of 2).
    final isMaster = await controller.verifyMasterPinStep1(_pinEntry);
    if (!mounted) return;
    if (isMaster) {
      setState(() {
        _pinEntry = '';
        _error = null;
        _biometricMessage = null;
        _biometricUnavailable = false;
        _biometricPromptedForThisUnlock = false;
      });
      // Automatically trigger Step 2 biometric confirmation once.
      unawaited(_runBiometricStep2());
      return;
    }

    // 2. Check Emergency / Guest PIN -> opens ONLY whitelisted Emergency Apps.
    final isEmergency = await controller.verifyEmergencyPin(_pinEntry);
    if (!mounted) return;
    if (isEmergency) {
      setState(() {
        _pinEntry = '';
        _error = null;
      });
      await context.push('/emergency-apps');
      return;
    }

    final updated = ref.read(aegisProvider);
    setState(() {
      _pinEntry = '';
      if (updated.isPinInCooldown) {
        _error =
            'Too many wrong PINs. Wait ${updated.pinCooldownRemainingSeconds}s.';
      } else {
        final left =
            AppConstants.maxPinWrongAttempts - updated.pinWrongAttempts;
        _error = 'Wrong PIN. $left attempt(s) left before 30s wait.';
      }
    });
  }

  Future<void> _runBiometricStep2() async {
    if (_biometricBusy) return;
    setState(() {
      _biometricBusy = true;
      _biometricPromptedForThisUnlock = true;
      _biometricMessage = null;
    });

    final result =
        await ref.read(aegisProvider.notifier).verifyBiometricStep2();
    if (!mounted) return;

    switch (result) {
      case BiometricCheckResult.success:
        context.go('/dashboard');
      case BiometricCheckResult.failed:
        setState(() {
          _biometricBusy = false;
          _biometricMessage =
              'Fingerprint or Face not recognized. Please try again.';
        });
      case BiometricCheckResult.unavailable:
        setState(() {
          _biometricBusy = false;
          _biometricUnavailable = true;
          _biometricMessage =
              'No fingerprint or face lock is set up on this phone.';
        });
      case BiometricCheckResult.blockedPinRequired:
        setState(() {
          _biometricBusy = false;
          _error = 'Please enter your Secret PIN first.';
        });
    }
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
              'Your phone and emergency contacts still work while other apps stay locked.',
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
    final isStep2 = state.freezeUnlockStage == FreezeUnlockStage.step2Biometric;
    final score = state.latestSnapshot.trustScore.round();

    if (isStep2 && !_biometricPromptedForThisUnlock && !_biometricBusy) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_biometricPromptedForThisUnlock) {
          unawaited(_runBiometricStep2());
        }
      });
    }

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
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              child: Column(
                children: [
                  // Top alert status pill
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.criticalRed.withValues(alpha: 0.65),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_rounded,
                            size: 15, color: Color(0xFFFCA5A5)),
                        SizedBox(width: 6),
                        Text(
                          'PHONE FROZEN FOR SAFETY',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  PulsingShieldBadge(
                    active: true,
                    color: isStep2
                        ? AppColors.cyberCyan
                        : AppColors.criticalRed,
                    icon: isStep2
                        ? Icons.fingerprint_rounded
                        : Icons.gpp_bad_rounded,
                    size: 76,
                  ),
                  const SizedBox(height: 12),

                  // Clear Step Progress Banner
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Text(
                      isStep2
                          ? 'Step 2 of 2: Confirm with Fingerprint / Face'
                          : 'Step 1 of 2: Enter your Secret PIN',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${state.emergencyFreezeReason} • Trust Score: $score',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFE2E8F0),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (!isStep2) ...[
                    // --- STEP 1: MASTER PIN ONLY (NO BIOMETRIC ALLOWED YET) ---
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          if (state.isPinInCooldown)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                'Too many wrong attempts. Please wait ${state.pinCooldownRemainingSeconds}s.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.criticalRed,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            )
                          else if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.criticalRed,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          PinPadWidget(
                            enteredPin: _pinEntry,
                            maxLength: 6,
                            accentColor: AppColors.deepNavy,
                            onDigit: (d) {
                              if (state.isPinInCooldown) return;
                              setState(() {
                                _error = null;
                                _pinEntry += d;
                              });
                            },
                            onBackspace: () {
                              if (_pinEntry.isEmpty) return;
                              setState(() {
                                _error = null;
                                _pinEntry = _pinEntry.substring(
                                    0, _pinEntry.length - 1);
                              });
                            },
                            onClear: () => setState(() => _pinEntry = ''),
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.deepNavy,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: (!state.isPinInCooldown &&
                                    _pinEntry.length >= 4)
                                ? _submitPin
                                : null,
                            child: const Text('Check PIN'),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Tip: Enter your Emergency PIN to open only Emergency Apps.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // --- STEP 2: FINGERPRINT / FACE CONFIRMATION ---
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.safeEmerald
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle_rounded,
                                    size: 16, color: AppColors.safeEmerald),
                                SizedBox(width: 6),
                                Text(
                                  'Step 1 done: Secret PIN verified',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.safeEmerald,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Icon(
                            Icons.fingerprint_rounded,
                            size: 64,
                            color: AppColors.trustBlue,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _biometricMessage ??
                                'Now confirm with your Fingerprint or Face to finish unlocking.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: AppColors.deepNavy,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 20),
                          if (!_biometricUnavailable)
                            ElevatedButton.icon(
                              onPressed:
                                  _biometricBusy ? null : _runBiometricStep2,
                              icon: const Icon(Icons.fingerprint_rounded),
                              label: Text(
                                _biometricBusy
                                    ? 'Checking...'
                                    : 'Scan Fingerprint Again',
                              ),
                            )
                          else
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.safeEmerald,
                              ),
                              onPressed: () async {
                                await ref
                                    .read(aegisProvider.notifier)
                                    .unlockWithoutBiometricFallback();
                                if (!context.mounted) return;
                                context.go('/dashboard');
                              },
                              icon: const Icon(Icons.lock_open_rounded),
                              label: const Text('Unlock Phone Now'),
                            ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(
                                color: Color(0xFFFCA5A5), width: 1.2),
                          ),
                          onPressed: _showTrustedContacts,
                          icon: const Icon(Icons.call_rounded, size: 18),
                          label: const Text('Call Contact'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.45),
                                width: 1.2),
                          ),
                          onPressed: () => context.push('/emergency-apps'),
                          icon: const Icon(Icons.apps_rounded, size: 18),
                          label: const Text('Emergency Apps'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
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
    );
  }
}

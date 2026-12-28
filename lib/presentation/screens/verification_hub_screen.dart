import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/behavioral_samples.dart';
import '../providers/aegis_providers.dart';
import '../widgets/pin_pad_widget.dart';

/// Screen 9 — Dual-Verification Hub (Owner Mode / Guest Mode).
///
/// When the phone is frozen, Owner unlock strictly enforces BOTH steps:
///   Step 1 of 2: Enter your Secret PIN
///   Step 2 of 2: Confirm with Fingerprint / Face
class VerificationHubScreen extends ConsumerStatefulWidget {
  const VerificationHubScreen({super.key, this.fromLock = false});

  final bool fromLock;

  @override
  ConsumerState<VerificationHubScreen> createState() =>
      _VerificationHubScreenState();
}

class _VerificationHubScreenState extends ConsumerState<VerificationHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String _ownerPinEntry = '';
  String _guestPinEntry = '';
  String? _statusError;
  bool _biometricUnavailable = false;
  bool _biometricBusy = false;
  int _guestMinutes = 30;
  bool _restrictSensitiveApps = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _submitOwnerPin() async {
    final controller = ref.read(aegisProvider.notifier);
    final ok = await controller.verifyMasterPinStep1(_ownerPinEntry);
    if (!mounted) return;
    if (!ok) {
      final st = ref.read(aegisProvider);
      setState(() {
        _ownerPinEntry = '';
        _statusError = st.isPinInCooldown
            ? 'Too many wrong attempts. Wait ${st.pinCooldownRemainingSeconds}s.'
            : 'Wrong Secret PIN. Try again.';
      });
      return;
    }

    setState(() {
      _ownerPinEntry = '';
      _statusError = null;
      _biometricUnavailable = false;
    });
    unawaited(_runBiometricStep());
  }

  Future<void> _runBiometricStep() async {
    if (_biometricBusy) return;
    setState(() {
      _biometricBusy = true;
      _statusError = null;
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
          _statusError = 'Fingerprint or Face not recognized. Try again.';
        });
      case BiometricCheckResult.unavailable:
        setState(() {
          _biometricBusy = false;
          _biometricUnavailable = true;
          _statusError = 'No fingerprint or face lock is set up on this phone.';
        });
      case BiometricCheckResult.blockedPinRequired:
        setState(() {
          _biometricBusy = false;
          _statusError = 'Step 1 required: Enter your Secret PIN first.';
        });
    }
  }

  Future<void> _confirmGuestMode() async {
    final ok =
        await ref.read(aegisProvider.notifier).verifyGuestPin(_guestPinEntry);
    if (!mounted) return;
    if (ok) {
      await ref.read(aegisProvider.notifier).startGuestSession(
            durationMinutes: _guestMinutes,
            restrictSensitiveApps: _restrictSensitiveApps,
          );
      if (!mounted) return;
      context.go('/dashboard');
    } else {
      setState(() {
        _statusError = 'Wrong Guest PIN.';
        _guestPinEntry = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aegisProvider);
    final isStep2 = state.freezeUnlockStage == FreezeUnlockStage.step2Biometric;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Identity Verification'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.trustBlue,
          labelColor: AppColors.trustBlue,
          tabs: const [
            Tab(
              icon: Icon(Icons.admin_panel_settings_outlined),
              text: 'Owner Mode',
            ),
            Tab(icon: Icon(Icons.person_outline_rounded), text: 'Guest Mode'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // --- OWNER MODE (Strict Step 1 PIN -> Step 2 Biometric) ---
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.deepNavy,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    isStep2
                        ? 'Step 2 of 2: Confirm with Fingerprint / Face'
                        : 'Step 1 of 2: Enter your Secret PIN',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (_statusError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _statusError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.criticalRed,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                if (!isStep2) ...[
                  PinPadWidget(
                    enteredPin: _ownerPinEntry,
                    maxLength: 6,
                    onDigit: (d) {
                      if (state.isPinInCooldown) return;
                      setState(() {
                        _ownerPinEntry += d;
                        _statusError = null;
                      });
                    },
                    onBackspace: () {
                      if (_ownerPinEntry.isEmpty) return;
                      setState(() => _ownerPinEntry = _ownerPinEntry.substring(
                          0, _ownerPinEntry.length - 1));
                    },
                    onClear: () => setState(() => _ownerPinEntry = ''),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed:
                        (!state.isPinInCooldown && _ownerPinEntry.length >= 4)
                            ? _submitOwnerPin
                            : null,
                    child: const Text('Check PIN'),
                  ),
                ] else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.fingerprint_rounded,
                            size: 62,
                            color: AppColors.trustBlue,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Step 1 done! Now scan your Fingerprint or Face to unlock.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (!_biometricUnavailable)
                            ElevatedButton.icon(
                              onPressed:
                                  _biometricBusy ? null : _runBiometricStep,
                              icon: const Icon(Icons.fingerprint_rounded),
                              label: Text(_biometricBusy
                                  ? 'Checking...'
                                  : 'Scan Fingerprint Again'),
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
                  ),
                ],
              ],
            ),
          ),

          // --- GUEST MODE TAB ---
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Temporary Guest Access',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Lend your phone safely without changing your Owner safety pattern.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in const [15, 30, 60, 120])
                      ChoiceChip(
                        label: Text(m == 120 ? '2 hr' : '$m min'),
                        selected: _guestMinutes == m,
                        selectedColor:
                            AppColors.safeEmerald.withValues(alpha: 0.2),
                        onSelected: (_) => setState(() => _guestMinutes = m),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Card(
                  child: SwitchListTile(
                    secondary: const Icon(Icons.app_blocking_outlined,
                        color: AppColors.safeEmerald),
                    title: const Text('Lock Private Apps',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Hide banking, photos, email & passwords'),
                    value: _restrictSensitiveApps,
                    onChanged: (v) =>
                        setState(() => _restrictSensitiveApps = v),
                  ),
                ),
                const SizedBox(height: 20),
                const Center(
                  child: Text(
                    'Enter Guest PIN',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 14),
                PinPadWidget(
                  enteredPin: _guestPinEntry,
                  maxLength: 6,
                  accentColor: AppColors.safeEmerald,
                  onDigit: (d) => setState(() {
                    _guestPinEntry += d;
                    _statusError = null;
                  }),
                  onBackspace: () {
                    if (_guestPinEntry.isEmpty) return;
                    setState(() => _guestPinEntry = _guestPinEntry.substring(
                        0, _guestPinEntry.length - 1));
                  },
                  onClear: () => setState(() => _guestPinEntry = ''),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.safeEmerald,
                  ),
                  onPressed:
                      _guestPinEntry.length >= 4 ? _confirmGuestMode : null,
                  child: const Text('Start Guest Mode'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

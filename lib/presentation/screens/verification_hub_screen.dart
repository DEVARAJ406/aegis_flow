import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../providers/aegis_providers.dart';
import '../widgets/pin_pad_widget.dart';

/// Step 9 — Dual-Verification Hub (Owner Mode / Guest Mode).
///
/// When triggered from **Emergency Freeze Lock**, strictly enforces the
/// 2-step Owner unlock sequence:
///   1. Owner Secret PIN verification
///   2. Hardware Biometric (Fingerprint / Face) confirmation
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
  String _ownerMethod = 'pin'; // Start with PIN first when lifting freeze
  String _ownerPinEntry = '';
  String _guestPinEntry = '';
  String? _statusError;

  int _guestMinutes = 30;
  bool _restrictSensitiveApps = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final locked = widget.fromLock || ref.read(aegisProvider).emergencyLocked;
    _ownerMethod = locked ? 'pin' : 'biometric';
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _unlockOwnerBiometric({required bool enforcePinFirst}) async {
    final ok = await ref
        .read(aegisProvider.notifier)
        .authenticateWithBiometrics(autoUnlock: false);
    if (!mounted) return;
    if (ok) {
      await ref.read(aegisProvider.notifier).unlockAsOwner(
            method: enforcePinFirst
                ? 'Owner PIN + Biometric (2-Step)'
                : 'Biometric (TEE)',
          );
      if (!mounted) return;
      context.go('/dashboard');
    } else {
      setState(() => _statusError = 'Biometric check was not completed.');
    }
  }

  Future<void> _verifyOwnerPin({required bool enforceTwoStep}) async {
    final ok =
        await ref.read(aegisProvider.notifier).verifyOwnerPin(_ownerPinEntry);
    if (!mounted) return;
    if (!ok) {
      await HapticFeedback.vibrate();
      setState(() {
        _statusError = 'Incorrect Owner PIN.';
        _ownerPinEntry = '';
      });
      return;
    }

    await HapticFeedback.mediumImpact();
    if (enforceTwoStep) {
      setState(() {
        _ownerMethod = 'biometric';
        _statusError = null;
        _ownerPinEntry = '';
      });
      return;
    }

    await ref.read(aegisProvider.notifier).unlockAsOwner(method: 'Owner PIN');
    if (!mounted) return;
    context.go('/dashboard');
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
        _statusError = 'Incorrect Guest PIN (enter any 4+ digits if unset).';
        _guestPinEntry = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aegisProvider);
    final enforceTwoStep = widget.fromLock || state.emergencyLocked;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Identity Verification'),
        actions: [
          IconButton(
            tooltip: 'Trusted Remote Control',
            icon: const Icon(Icons.bluetooth_rounded),
            onPressed: () => context.push('/ble-remote'),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.trustBlue,
          labelColor: AppColors.trustBlue,
          tabs: const [
            Tab(
                icon: Icon(Icons.admin_panel_settings_outlined),
                text: 'Owner Mode'),
            Tab(icon: Icon(Icons.person_outline_rounded), text: 'Guest Mode'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // --- OWNER MODE TAB ---
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (enforceTwoStep) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.trustBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.trustBlue.withValues(alpha: 0.28),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.lock_open_rounded,
                            color: AppColors.trustBlue, size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Use your Owner PIN or Fingerprint / Face ID to unlock your phone.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                const Text(
                  'Owner Verification',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Unlocks your phone and restores your Trust Score.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _MethodCard(
                      label: 'Fingerprint',
                      icon: Icons.fingerprint_rounded,
                      selected: _ownerMethod == 'biometric',
                      onTap: () => setState(() {
                        _ownerMethod = 'biometric';
                        _statusError = null;
                      }),
                    ),
                    const SizedBox(width: 10),
                    _MethodCard(
                      label: 'Owner PIN',
                      icon: Icons.pin_outlined,
                      selected: _ownerMethod == 'pin',
                      onTap: () => setState(() {
                        _ownerMethod = 'pin';
                        _statusError = null;
                      }),
                    ),
                    const SizedBox(width: 10),
                    _MethodCard(
                      label: 'Quick Check',
                      icon: Icons.verified_outlined,
                      selected: _ownerMethod == 'prompt',
                      onTap: () => setState(() {
                        _ownerMethod = 'prompt';
                        _statusError = null;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_statusError != null) ...[
                  Text(
                    _statusError!,
                    style: const TextStyle(
                      color: AppColors.criticalRed,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_ownerMethod == 'pin')
                  Column(
                    children: [
                      const Text(
                        'Enter Owner PIN',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 16),
                      PinPadWidget(
                        enteredPin: _ownerPinEntry,
                        maxLength: 6,
                        onDigit: (d) => setState(() {
                          _ownerPinEntry += d;
                          _statusError = null;
                        }),
                        onBackspace: () {
                          if (_ownerPinEntry.isEmpty) return;
                          setState(() => _ownerPinEntry = _ownerPinEntry
                              .substring(0, _ownerPinEntry.length - 1));
                        },
                        onClear: () => setState(() => _ownerPinEntry = ''),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton(
                        onPressed: _ownerPinEntry.length >= 4
                            ? () => _verifyOwnerPin(enforceTwoStep: false)
                            : null,
                        child: const Text('Unlock Phone'),
                      ),
                    ],
                  )
                else if (_ownerMethod == 'biometric')
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              color: AppColors.trustBlue.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.fingerprint_rounded,
                              size: 46,
                              color: AppColors.trustBlue,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Fingerprint / Face ID',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Checks your fingerprint or face right on this phone.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: () => _unlockOwnerBiometric(
                              enforcePinFirst: false,
                            ),
                            icon: const Icon(Icons.lock_open_rounded),
                            label: const Text('Verify with Fingerprint / Face'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Owner Security Prompt',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Confirm you physically hold this device and authorize resuming normal silent protection.',
                            style: TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 18),
                          ElevatedButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(aegisProvider.notifier)
                                  .unlockAsOwner(method: 'Security Prompt');
                              if (!context.mounted) return;
                              context.go('/dashboard');
                            },
                            icon:
                                const Icon(Icons.check_circle_outline_rounded),
                            label: const Text('Confirm It Is Me'),
                          ),
                        ],
                      ),
                    ),
                  ),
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
                  'Time-Limited Guest Access',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Lend your phone safely — Owner behavioral profile stays completely untouched.',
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
                        label: Text(m == 120 ? 'Custom (2h)' : '${m}m'),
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
                    title: const Text('Restricted Apps',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Mask banking, photos, email & password vault'),
                    value: _restrictSensitiveApps,
                    onChanged: (v) =>
                        setState(() => _restrictSensitiveApps = v),
                  ),
                ),
                const SizedBox(height: 20),
                const Center(
                  child: Text(
                    'Enter Guest PIN to Confirm',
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
                    setState(() => _guestPinEntry = _guestPinEntry
                        .substring(0, _guestPinEntry.length - 1));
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
                  child: const Text('Confirm Guest Access'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? AppColors.trustBlue : Theme.of(context).dividerColor;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.trustBlue.withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color, width: selected ? 1.8 : 1),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: selected
                    ? AppColors.trustBlue
                    : Theme.of(context).textTheme.bodySmall?.color,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppColors.trustBlue : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

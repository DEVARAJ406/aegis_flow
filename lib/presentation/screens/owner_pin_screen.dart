import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../providers/aegis_providers.dart';
import '../widgets/pin_pad_widget.dart';

/// Step 3 — Owner PIN Setup (4-6 digit numeric keypad, masked dots,
/// confirmation step, salted PBKDF2 hash stored in hardware-backed Keystore).
class OwnerPinScreen extends ConsumerStatefulWidget {
  const OwnerPinScreen({super.key});

  @override
  ConsumerState<OwnerPinScreen> createState() => _OwnerPinScreenState();
}

class _OwnerPinScreenState extends ConsumerState<OwnerPinScreen> {
  int _pinLength = 4;
  String _entry = '';
  String? _firstPin;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Enable FLAG_SECURE on PIN entry screen to block screenshots/recording.
    ref.read(nativeBridgeProvider).setFlagSecure(true);
  }

  @override
  void dispose() {
    ref.read(nativeBridgeProvider).setFlagSecure(false);
    super.dispose();
  }

  void _onDigit(String digit) {
    setState(() {
      _error = null;
      _entry += digit;
    });
  }

  void _onBackspace() {
    if (_entry.isEmpty) return;
    setState(() {
      _error = null;
      _entry = _entry.substring(0, _entry.length - 1);
    });
  }

  Future<void> _onContinue() async {
    if (_entry.length < 4) {
      setState(() => _error = 'Enter at least 4 digits');
      return;
    }

    if (_firstPin == null) {
      setState(() {
        _firstPin = _entry;
        _entry = '';
      });
      return;
    }

    if (_entry != _firstPin) {
      setState(() {
        _error = 'PINs do not match. Please try again.';
        _firstPin = null;
        _entry = '';
      });
      return;
    }

    await ref.read(aegisProvider.notifier).setOwnerPin(_entry);
    if (!mounted) return;
    await context.push('/guest-pin');
  }

  @override
  Widget build(BuildContext context) {
    final confirming = _firstPin != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Owner PIN Setup')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const SizedBox(height: 8),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 4, label: Text('4 Digits')),
                  ButtonSegment(value: 6, label: Text('6 Digits')),
                ],
                selected: {_pinLength},
                onSelectionChanged: (set) {
                  setState(() {
                    _pinLength = set.first;
                    _entry = '';
                    _firstPin = null;
                    _error = null;
                  });
                },
              ),
              const SizedBox(height: 24),
              Text(
                confirming ? 'Confirm Owner PIN' : 'Enter Owner PIN',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Primary unlock & admin access. Salted hash bound to Hardware Keystore.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.criticalRed,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
              const Spacer(),
              PinPadWidget(
                enteredPin: _entry,
                maxLength: _pinLength,
                onDigit: _onDigit,
                onBackspace: _onBackspace,
                onClear: () => setState(() => _entry = ''),
                accentColor: AppColors.trustBlue,
              ),
              const Spacer(),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.screenshot_outlined,
                      size: 15, color: AppColors.safeEmerald),
                  SizedBox(width: 6),
                  Text(
                    'FLAG_SECURE active — screenshots blocked',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.safeEmerald,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _entry.length == _pinLength ? _onContinue : null,
                child: Text(confirming ? 'Save Owner PIN' : 'Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

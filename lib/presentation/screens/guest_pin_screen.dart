import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../providers/aegis_providers.dart';
import '../widgets/pin_pad_widget.dart';

/// Step 4 — Guest PIN Setup (separate restricted PIN for safe phone sharing).
class GuestPinScreen extends ConsumerStatefulWidget {
  const GuestPinScreen({super.key});

  @override
  ConsumerState<GuestPinScreen> createState() => _GuestPinScreenState();
}

class _GuestPinScreenState extends ConsumerState<GuestPinScreen> {
  int _pinLength = 4;
  String _entry = '';
  String? _firstPin;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(nativeBridgeProvider).setFlagSecure(true);
  }

  @override
  void dispose() {
    ref.read(nativeBridgeProvider).setFlagSecure(false);
    super.dispose();
  }

  Future<void> _onContinue() async {
    if (_firstPin == null) {
      final matchesOwner =
          await ref.read(aegisProvider.notifier).verifyOwnerPin(_entry);
      if (matchesOwner && ref.read(aegisProvider).hasOwnerPin) {
        setState(() {
          _error = 'Guest PIN must differ from Owner PIN';
          _entry = '';
        });
        return;
      }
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

    await ref.read(aegisProvider.notifier).setGuestPin(_entry);
    if (!mounted) return;
    await context.push('/learning-setup');
  }

  @override
  Widget build(BuildContext context) {
    final confirming = _firstPin != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Guest PIN Setup')),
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
                confirming ? 'Confirm Guest PIN' : 'Enter Guest PIN',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Safe phone sharing — grants restricted access without affecting your Owner behavioral profile or triggering false locks.',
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
                onDigit: (d) => setState(() {
                  _error = null;
                  _entry += d;
                }),
                onBackspace: () {
                  if (_entry.isEmpty) return;
                  setState(
                      () => _entry = _entry.substring(0, _entry.length - 1));
                },
                onClear: () => setState(() => _entry = ''),
                accentColor: AppColors.safeEmerald,
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: _entry.length == _pinLength ? _onContinue : null,
                child: Text(confirming ? 'Save Guest PIN' : 'Continue'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.push('/learning-setup'),
                child: const Text('Skip Guest PIN for now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../providers/aegis_providers.dart';

/// Step 2 — User Registration / Sign Up (and quick Log In toggle).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.isLoginMode = false});

  final bool isLoginMode;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _showPermissionRationale({
    required String title,
    required String body,
    required String privacyGuarantee,
    required VoidCallback onGrant,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.shield_outlined, color: AppColors.trustBlue),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 17))),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(body, style: const TextStyle(fontSize: 14, height: 1.4)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.safeEmerald.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lock_outline_rounded,
                      size: 16, color: AppColors.safeEmerald),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      privacyGuarantee,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.safeEmerald,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Not Now'),
          ),
          FilledButton(
            onPressed: () {
              onGrant();
              Navigator.pop(ctx);
            },
            child: const Text('Allow On-Device'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final controller = ref.read(aegisProvider.notifier);

    if (widget.isLoginMode) {
      final ok = await controller.loginWithPassword(
        _emailCtrl.text,
        _passwordCtrl.text,
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      if (ok) {
        context.go('/dashboard');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid local credentials. Please try again.'),
          ),
        );
      }
      return;
    }

    await controller.registerUser(
      fullName: _nameCtrl.text,
      email: _emailCtrl.text,
      phone: _phoneCtrl.text,
      password: _passwordCtrl.text,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    await context.push('/owner-pin');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isLoginMode ? 'Log In' : 'Create Account'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isLoginMode
                      ? 'Welcome back to your local vault'
                      : 'Stored exclusively on this device',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 16),
                if (!widget.isLoginMode) ...[
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().length < 2) ? 'Enter your name' : null,
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                  validator: (v) =>
                      (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 12),
                if (!widget.isLoginMode) ...[
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().length < 6) ? 'Enter phone number' : null,
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: widget.isLoginMode ? 'Password' : 'Create Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 6)
                      ? 'Minimum 6 characters'
                      : null,
                ),
                if (!widget.isLoginMode) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirmCtrl,
                    obscureText: _obscurePassword,
                    decoration: const InputDecoration(
                      labelText: 'Confirm Password',
                      prefixIcon: Icon(Icons.lock_reset_rounded),
                    ),
                    validator: (v) =>
                        v != _passwordCtrl.text ? 'Passwords do not match' : null,
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Required Permissions',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap any switch to inspect its privacy guarantee before enabling.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: const Icon(Icons.bar_chart_rounded,
                              color: AppColors.trustBlue),
                          title: const Text('Usage Access',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: const Text('Coarse app rhythm transitions'),
                          value: state.usageAccessGranted,
                          onChanged: (val) {
                            if (val) {
                              _showPermissionRationale(
                                title: 'Usage Access Rationale',
                                body:
                                    'AegisFlow reads coarse app-switch intervals to model your natural session rhythm.',
                                privacyGuarantee:
                                    'Zero screen text, URLs, or message payloads are ever read.',
                                onGrant: () =>
                                    controller.setPermissions(usageAccess: true),
                              );
                            } else {
                              controller.setPermissions(usageAccess: false);
                            }
                          },
                        ),
                        const Divider(),
                        SwitchListTile(
                          secondary: const Icon(Icons.sensors_rounded,
                              color: AppColors.safeEmerald),
                          title: const Text('Touch / Motion Sensors',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: const Text('Accelerometer, gyro & grip angle'),
                          value: state.sensorsGranted,
                          onChanged: (val) {
                            if (val) {
                              _showPermissionRationale(
                                title: 'Inertial Sensor Rationale',
                                body:
                                    'Samples accelerometer and gyroscope at 25–50 Hz to detect grip posture and snatch-and-run theft.',
                                privacyGuarantee:
                                    'No GPS, camera, or microphone access is requested.',
                                onGrant: () =>
                                    controller.setPermissions(sensors: true),
                              );
                            } else {
                              controller.setPermissions(sensors: false);
                            }
                          },
                        ),
                        const Divider(),
                        SwitchListTile(
                          secondary: const Icon(Icons.notifications_none_rounded,
                              color: AppColors.warningAmber),
                          title: const Text('Notifications',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: const Text('Silent guard & breach alert banner'),
                          value: state.notificationsGranted,
                          onChanged: (val) {
                            if (val) {
                              _showPermissionRationale(
                                title: 'Security Notifications',
                                body:
                                    'Displays the low-priority continuous monitoring status and immediate breach lock alerts.',
                                privacyGuarantee:
                                    '100% local alerts — zero push telemetry.',
                                onGrant: () =>
                                    controller.setPermissions(notifications: true),
                              );
                            } else {
                              controller.setPermissions(notifications: false);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(widget.isLoginMode ? 'Log In' : 'Continue'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

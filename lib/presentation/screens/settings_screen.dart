import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/security_models.dart';
import '../providers/aegis_providers.dart';
import '../widgets/security_widgets.dart';

/// Step 10 — User Profile & Privacy Settings.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);
    final user = state.userProfile;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Privacy')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Column(
            children: [
              // Verified User Header
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor:
                            AppColors.trustBlue.withValues(alpha: 0.14),
                        child: Text(
                          (user?.fullName.isNotEmpty ?? false)
                              ? user!.fullName[0].toUpperCase()
                              : 'A',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.trustBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  user?.fullName ?? 'Local Owner',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.verified_rounded,
                                    size: 18, color: AppColors.trustBlue),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.email ?? 'owner@aegisflow.local',
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const PrivacyBadge(
                              label: 'Verified • Local Keystore',
                              color: AppColors.safeEmerald,
                              icon: Icons.lock_rounded,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Step 11 Global Mode Switch
              const GlobalSecurityModeCard(),
              const SizedBox(height: 14),

              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.account_circle_outlined,
                          color: AppColors.trustBlue),
                      title: const Text('Account Details',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(user?.phone ?? 'Local-only profile'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _showInfoDialog(
                        context,
                        'Local Account Details',
                        'Name: ${user?.fullName}\nEmail: ${user?.email}\nPhone: ${user?.phone}\n\nStored encrypted on-device with zero cloud sync.',
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.model_training_rounded,
                          color: AppColors.cyberCyan),
                      title: const Text('Behavioral Model Data',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${state.totalSamplesCollected} numeric samples • ${state.latestSnapshot.anchorVectorCount} anchors',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Behavioral Model Data'),
                          content: Text(
                            'Samples Processed: ${state.totalSamplesCollected}\n'
                            'Anchor Vectors (Protected): ${state.latestSnapshot.anchorVectorCount}\n'
                            'FIFO Replay Buffer: ${state.latestSnapshot.replayBufferCount}/${state.latestSnapshot.replayBufferCapacity}\n'
                            'Accepted Adaptations: ${state.acceptedAdaptations}\n'
                            'Blocked Poison Attempts: ${state.rejectedAdaptations}\n\n'
                            'Zero characters, text, or GPS coordinates are stored.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () {
                                controller.resetBehavioralBaseline();
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'Behavioral baseline reset & re-enrolled.'),
                                  ),
                                );
                              },
                              child: const Text('Reset Baseline'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.enhanced_encryption_outlined,
                          color: AppColors.safeEmerald),
                      title: const Text('Privacy & Encryption',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text(
                          'AES-256-GCM • SQLCipher • Android Keystore TEE'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _showInfoDialog(
                        context,
                        'Encryption & Hardening Status',
                        '• Storage: AES-256-GCM + SQLCipher encrypted DB\n'
                        '• PIN Hashing: Salted PBKDF2-HMAC-SHA256\n'
                        '• Network Permissions: REMOVED from release manifest\n'
                        '• Screen Protection: FLAG_SECURE on PIN & Freeze Lock\n'
                        '• Ephemeral RAM: Zeroed immediately after feature extraction',
                      ),
                    ),
                    const Divider(),
                    // Locked visually-verified On-Device Storage Only toggle
                    const SwitchListTile(
                      secondary: Icon(Icons.wifi_off_rounded,
                          color: AppColors.safeEmerald),
                      title: Text('On-Device Storage Only',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('Enforced permanently at build level'),
                      value: true,
                      onChanged: null,
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.contacts_outlined,
                          color: AppColors.warningAmber),
                      title: const Text('Trusted Contacts',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                          '${state.trustedContacts.length} emergency contact(s)'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _showContactsDialog(context, ref),
                    ),
                    const Divider(),
                    SwitchListTile(
                      secondary: Icon(
                        state.darkMode
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_outlined,
                        color: AppColors.trustBlue,
                      ),
                      title: const Text('Dark Theme',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      value: state.darkMode,
                      onChanged: (_) => controller.toggleDarkMode(),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.download_outlined,
                          color: AppColors.deepNavy),
                      title: const Text('Export / Delete Data',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text(
                          'Inspect anonymized summary or wipe vault'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Export / Delete Local Data'),
                          content: SingleChildScrollView(
                            child: SelectableText(
                              controller.exportAnonymizedSummary(),
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                              ),
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () async {
                                await controller.deleteAllData();
                                if (!context.mounted) return;
                                Navigator.pop(ctx);
                                context.go('/');
                              },
                              child: const Text(
                                'Wipe All Data',
                                style: TextStyle(color: AppColors.criticalRed),
                              ),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Done'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.criticalRed,
                ),
                onPressed: () {
                  controller.logout();
                  context.go('/');
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Log Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showInfoDialog(BuildContext context, String title, String content) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content, style: const TextStyle(height: 1.45)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showContactsDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Trusted Contacts'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in ref.read(aegisProvider).trustedContacts)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline_rounded),
                title: Text(c.name),
                subtitle: Text('${c.relation} • ${c.phone}'),
              ),
            const Divider(),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Add Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Add Phone'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isNotEmpty &&
                  phoneCtrl.text.trim().isNotEmpty) {
                ref.read(aegisProvider.notifier).addTrustedContact(
                      TrustedContact(
                        id: 'tc_${DateTime.now().millisecondsSinceEpoch}',
                        name: nameCtrl.text.trim(),
                        relation: 'Trusted Contact',
                        phone: phoneCtrl.text.trim(),
                      ),
                    );
              }
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}

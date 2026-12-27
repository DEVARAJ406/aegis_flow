import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/pipeline/trust_score_engine.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/peer_link_models.dart';
import '../../domain/entities/security_models.dart';
import '../providers/aegis_providers.dart';
import '../widgets/security_widgets.dart';

/// Step 10 — User Profile & Privacy Settings (upgraded with Protection & Timing
/// Customization, Permission Verification Dashboard, Emergency Allowed Apps,
/// and Offline Trusted Nearby Devices link).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _showCustomGraceDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final controller = TextEditingController(
      text: ref.read(aegisProvider).gracePeriodSeconds.toString(),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Custom Grace-Period Timer'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Seconds (10 – 3600)',
            helperText: 'Countdown before Emergency Freeze triggers after breach.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed != null && parsed >= 10) {
                ref.read(aegisProvider.notifier).setGracePeriodSeconds(parsed);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);
    final user = state.userProfile;
    final livePreviewTier = TrustScoreEngine.tierLabelForScore(
      state.latestSnapshot.trustScore,
      state.freezeThreshold,
    );
    final previewColor = livePreviewTier == 'Freeze Triggered'
        ? AppColors.criticalRed
        : livePreviewTier == 'Elevated Risk'
            ? AppColors.warningAmber
            : AppColors.safeEmerald;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Privacy')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                                Flexible(
                                  child: Text(
                                    user?.fullName ?? 'Local Owner',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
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
                              overflow: TextOverflow.ellipsis,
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
              const SizedBox(height: 18),

              // === 1. PROTECTION & TIMING CUSTOMIZATION ===
              const Text(
                'Protection & Timing Customization',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.timer_outlined,
                              size: 18, color: AppColors.trustBlue),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Grace-Period Timer',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            AegisController.formatGraceDuration(
                                state.gracePeriodSeconds),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.trustBlue,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Wait time after Trust Score drops below Freeze Trigger Score before locking all apps.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final sec
                              in AppConstants.gracePeriodPresetsSeconds)
                            ChoiceChip(
                              label:
                                  Text(AegisController.formatGraceDuration(sec)),
                              selected: state.gracePeriodSeconds == sec,
                              onSelected: (_) =>
                                  controller.setGracePeriodSeconds(sec),
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('Custom'),
                            onPressed: () =>
                                _showCustomGraceDialog(context, ref),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        children: [
                          const Icon(Icons.tune_rounded,
                              size: 18, color: AppColors.criticalRed),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Freeze Trigger Score',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            '${state.freezeThreshold.round()} / 100',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.criticalRed,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: state.freezeThreshold.clamp(
                          AppConstants.minFreezeThreshold,
                          AppConstants.maxFreezeThreshold,
                        ),
                        min: AppConstants.minFreezeThreshold,
                        max: AppConstants.maxFreezeThreshold,
                        divisions: 50,
                        label: state.freezeThreshold.round().toString(),
                        activeColor: AppColors.criticalRed,
                        onChanged: controller.setFreezeThreshold,
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _TierPill(
                            label: 'Freeze < ${state.freezeThreshold.round()}',
                            color: AppColors.criticalRed,
                          ),
                          _TierPill(
                            label:
                                'Elevated ${state.freezeThreshold.round()}–69',
                            color: AppColors.warningAmber,
                          ),
                          const _TierPill(
                            label: 'High Trust ≥ 70',
                            color: AppColors.safeEmerald,
                          ),
                          _TierPill(
                            label:
                                'Now: $livePreviewTier (${state.latestSnapshot.trustScore.round()})',
                            color: previewColor,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // === 2. PERMISSION VERIFICATION DASHBOARD ===
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Permission Verification Dashboard',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: controller.refreshPermissions,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              Card(
                child: Column(
                  children: [
                    _PermissionRow(
                      title: 'Usage Access',
                      subtitle: 'Foreground app rhythm (no text)',
                      granted: state.usageAccessGranted,
                      icon: Icons.bar_chart_rounded,
                      onOpen: () =>
                          controller.openPermissionSettings('usageAccess'),
                    ),
                    const Divider(),
                    _PermissionRow(
                      title: 'Touch / Motion Sensors',
                      subtitle: 'Accelerometer & gyroscope vectors',
                      granted: state.sensorsGranted,
                      icon: Icons.sensors_rounded,
                      onOpen: () =>
                          controller.openPermissionSettings('sensors'),
                    ),
                    const Divider(),
                    _PermissionRow(
                      title: 'Overlay Permission',
                      subtitle: 'Emergency Freeze Lock above apps',
                      granted: state.overlayGranted,
                      icon: Icons.layers_outlined,
                      onOpen: () =>
                          controller.openPermissionSettings('overlay'),
                    ),
                    const Divider(),
                    _PermissionRow(
                      title: 'Accessibility Guard',
                      subtitle: 'All-app freeze (content blind)',
                      granted: state.accessibilityGranted,
                      icon: Icons.accessibility_new_rounded,
                      onOpen: () =>
                          controller.openPermissionSettings('accessibility'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // === 3. EMERGENCY ALLOWED APPS ===
              const Text(
                'Emergency Allowed Apps (During Freeze)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    for (var i = 0;
                        i < EmergencyAppPreset.defaults.length;
                        i++) ...[
                      Builder(
                        builder: (context) {
                          final preset = EmergencyAppPreset.defaults[i];
                          final enabled = state.emergencyAllowedPresetIds
                              .contains(preset.id);
                          return SwitchListTile(
                            dense: true,
                            title: Text(
                              preset.label,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(preset.subtitle),
                            value: enabled,
                            onChanged: (v) => controller
                                .toggleEmergencyAllowedPreset(preset.id, v),
                          );
                        },
                      ),
                      if (i < EmergencyAppPreset.defaults.length - 1)
                        const Divider(),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // === 4. OFFLINE TRUSTED NEARBY DEVICES & PRIVACY ===
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.phonelink_lock_rounded,
                          color: AppColors.cyberCyan),
                      title: const Text(
                        'Trusted Nearby Devices (Offline)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${state.pairedPeers.length} paired • BLE / Wi-Fi Direct • Zero Cloud',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/trusted-devices'),
                    ),
                    const Divider(),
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
                        '• Peer Link: HMAC-SHA256 signed local packets\n'
                        '• Network Permissions: REMOVED from release manifest\n'
                        '• Screen Protection: FLAG_SECURE on PIN & Freeze Lock\n'
                        '• Ephemeral RAM: Zeroed immediately after feature extraction',
                      ),
                    ),
                    const Divider(),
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
        content: SingleChildScrollView(
          child: Column(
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

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.icon,
    required this.onOpen,
  });

  final String title;
  final String subtitle;
  final bool granted;
  final IconData icon;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final badgeColor = granted ? AppColors.safeEmerald : AppColors.warningAmber;
    return ListTile(
      leading: Icon(icon, color: badgeColor),
      title: Text(
        title,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)),
      trailing: Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              granted ? 'Granted' : 'Required',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: badgeColor,
              ),
            ),
          ),
          if (!granted)
            IconButton(
              tooltip: 'Open Android Settings',
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              onPressed: onOpen,
            ),
        ],
      ),
    );
  }
}

class _TierPill extends StatelessWidget {
  const _TierPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

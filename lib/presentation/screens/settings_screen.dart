import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/security_models.dart';
import '../providers/aegis_providers.dart';
import '../widgets/security_widgets.dart';

/// Screen 10 — User Profile & Privacy Settings.
///
/// Main screen layout matches the clean reference design.
/// Custom freeze timing & threshold controls are hidden inside the top-right
/// 3-dot menu (`⋮` -> "Freeze Timing Settings").
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _presetLabel(int seconds) {
    if (seconds < 60) return '$seconds sec';
    final m = seconds ~/ 60;
    return '$m min';
  }

  void _openFreezeTimingSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final state = ref.watch(aegisProvider);
          final controller = ref.read(aegisProvider.notifier);

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).dividerColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Icon(Icons.timer_outlined, color: AppColors.trustBlue),
                    SizedBox(width: 8),
                    Text(
                      'Freeze Timing Settings',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Saved privately in encrypted phone storage.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(ctx).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'When to freeze / turn off',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      _presetLabel(state.gracePeriodSeconds),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.trustBlue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final sec in AppConstants.gracePeriodPresetsSeconds)
                      ChoiceChip(
                        label: Text(_presetLabel(sec)),
                        selected: state.gracePeriodSeconds == sec,
                        onSelected: (_) =>
                            controller.setGracePeriodSeconds(sec),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Low trust score threshold',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'Below ${state.freezeThreshold.round()}',
                      style: const TextStyle(
                        fontSize: 13,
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
                Text(
                  'If the Trust Score drops below ${state.freezeThreshold.round()}, the phone waits ${_presetLabel(state.gracePeriodSeconds)} and then freezes.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(ctx).textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: (state.isFreezeTimerRunning
                            ? AppColors.safeEmerald
                            : AppColors.warningAmber)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    state.emergencyLocked
                        ? 'Current timer: ${_presetLabel(state.gracePeriodSeconds)} — Frozen'
                        : state.isFreezeTimerRunning
                            ? 'Current timer: ${_presetLabel(state.gracePeriodSeconds)} — Active (${state.freezeCountdownRemainingSeconds}s left)'
                            : 'Current timer: ${_presetLabel(state.gracePeriodSeconds)} — Paused',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: state.isFreezeTimerRunning
                          ? AppColors.safeEmerald
                          : AppColors.warningAmber,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Done'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);
    final user = state.userProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile & Privacy'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More options',
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (value) {
              if (value == 'freeze_timing') {
                _openFreezeTimingSheet(context, ref);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem<String>(
                value: 'freeze_timing',
                child: Row(
                  children: [
                    Icon(Icons.timer_outlined,
                        size: 20, color: AppColors.trustBlue),
                    SizedBox(width: 10),
                    Text('Freeze Timing Settings'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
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
                                Flexible(
                                  child: Text(
                                    user?.fullName.isNotEmpty == true
                                        ? user!.fullName
                                        : 'Owner',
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
                              user?.email.isNotEmpty == true
                                  ? user!.email
                                  : 'No account set up yet',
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
                              label: 'Verified • Saved on Phone',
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

              // Security Mode Toggle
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
                      subtitle: Text(user?.phone.isNotEmpty == true
                          ? user!.phone
                          : 'Stored on this phone'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _showInfoDialog(
                        context,
                        'Account Details',
                        'Name: ${user?.fullName}\nEmail: ${user?.email}\nPhone: ${user?.phone}\n\nEverything is saved safely on this phone only.',
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.apps_rounded,
                          color: AppColors.safeEmerald),
                      title: const Text('Emergency Apps',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text('Apps that still work when frozen'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/emergency-apps'),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.insights_rounded,
                          color: AppColors.cyberCyan),
                      title: const Text('Typing & Touch Data',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${state.totalSamplesCollected} timing samples saved on phone',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Typing & Touch Data'),
                          content: Text(
                            'Timing samples learned: ${state.totalSamplesCollected}\n'
                            'Safe backup patterns: ${state.latestSnapshot.anchorVectorCount}\n\n'
                            'No typed words, passwords, photos, or location data are ever saved.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () {
                                controller.resetBehavioralBaseline();
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Learning data reset.'),
                                  ),
                                );
                              },
                              child: const Text('Reset Data'),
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
                      subtitle: const Text('Locked on this phone • No internet'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _showInfoDialog(
                        context,
                        'Privacy & Encryption',
                        '• Your PINs and settings are locked using phone encryption.\n'
                        '• This app has NO internet access.\n'
                        '• Screenshots are blocked on PIN and Freeze screens.\n'
                        '• Typed text and messages are never read or saved.',
                      ),
                    ),
                    const Divider(),
                    const SwitchListTile(
                      secondary: Icon(Icons.wifi_off_rounded,
                          color: AppColors.safeEmerald),
                      title: Text('On-Device Storage Only',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('Always on — nothing leaves your phone'),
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
                          '${state.trustedContacts.length} contact(s) for emergency calls'),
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
                      subtitle:
                          const Text('View your summary or erase everything'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Export / Delete Data'),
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
                                'Delete All Data',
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
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number'),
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

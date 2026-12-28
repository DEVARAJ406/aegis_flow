import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/peer_link_models.dart';
import '../providers/aegis_providers.dart';

/// Emergency Allowed Apps picker screen.
/// Lets the owner choose which apps stay usable even when the phone is frozen.
class EmergencyAllowedAppsScreen extends ConsumerStatefulWidget {
  const EmergencyAllowedAppsScreen({super.key});

  @override
  ConsumerState<EmergencyAllowedAppsScreen> createState() =>
      _EmergencyAllowedAppsScreenState();
}

class _EmergencyAllowedAppsScreenState
    extends ConsumerState<EmergencyAllowedAppsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<Map<String, String>> _installedApps = const [];
  bool _loadingApps = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadInstalledApps();
  }

  Future<void> _loadInstalledApps() async {
    final apps = await ref.read(nativeBridgeProvider).getInstalledApps();
    if (!mounted) return;
    setState(() {
      _installedApps = apps;
      _loadingApps = false;
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);

    final filteredApps = _query.trim().isEmpty
        ? _installedApps
        : _installedApps.where((app) {
            final q = _query.trim().toLowerCase();
            final label = (app['label'] ?? '').toLowerCase();
            final pkg = (app['packageName'] ?? '').toLowerCase();
            return label.contains(q) || pkg.contains(q);
          }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Emergency Apps'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // Required simple explanation banner at top
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.trustBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.trustBlue.withValues(alpha: 0.28),
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.trustBlue,
                    size: 20,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Even when your phone is frozen, these selected apps will still work for emergencies. Your other apps stay locked.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Quick Emergency Essentials
            const Text(
              'Essential Apps',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
                        final isAllowed = state.emergencyAllowedPresetIds
                            .contains(preset.id);
                        return SwitchListTile(
                          secondary: Icon(
                            _iconForPreset(preset.id),
                            color: isAllowed
                                ? AppColors.safeEmerald
                                : Theme.of(context).iconTheme.color,
                          ),
                          title: Text(
                            preset.label,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            preset.subtitle,
                            style: const TextStyle(fontSize: 12),
                          ),
                          value: isAllowed,
                          onChanged: (val) => controller
                              .toggleEmergencyAllowedPreset(preset.id, val),
                        );
                      },
                    ),
                    if (i < EmergencyAppPreset.defaults.length - 1)
                      const Divider(),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Installed Android Apps list
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'All Installed Apps',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${state.customAllowedPackages.length} extra allowed',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Search apps...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (val) => setState(() => _query = val),
            ),
            const SizedBox(height: 10),
            if (_loadingApps)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filteredApps.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    _installedApps.isEmpty
                        ? 'Your essential apps above are ready. More installed apps will appear here on an Android phone.'
                        : 'No apps matched your search.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                ),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < filteredApps.length; i++) ...[
                      Builder(
                        builder: (context) {
                          final app = filteredApps[i];
                          final pkg = app['packageName'] ?? '';
                          final label = app['label'] ?? pkg;
                          final allowed =
                              state.customAllowedPackages.contains(pkg);
                          return SwitchListTile(
                            title: Text(
                              label,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              pkg,
                              style: const TextStyle(fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                            value: allowed,
                            onChanged: (val) =>
                                controller.toggleEmergencyPackage(pkg, val),
                          );
                        },
                      ),
                      if (i < filteredApps.length - 1) const Divider(),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  IconData _iconForPreset(String id) {
    switch (id) {
      case 'dialer':
        return Icons.call_rounded;
      case 'contacts':
        return Icons.contacts_rounded;
      case 'sms':
        return Icons.sms_rounded;
      case 'maps':
        return Icons.map_rounded;
      case 'settings':
        return Icons.settings_rounded;
      default:
        return Icons.apps_rounded;
    }
  }
}

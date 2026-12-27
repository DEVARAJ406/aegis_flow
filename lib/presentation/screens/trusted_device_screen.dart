import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/peer_link_models.dart';
import '../providers/aegis_providers.dart';
import '../widgets/security_widgets.dart';

/// Option A: Offline Trusted-Device Pairing (Local Peer-to-Peer BLE / Wi-Fi Direct).
/// Zero cloud servers, zero INTERNET permission, HMAC-SHA256 authenticated packets.
class TrustedDeviceScreen extends ConsumerWidget {
  const TrustedDeviceScreen({super.key});

  Future<void> _showPairingDialog(
    BuildContext context,
    WidgetRef ref,
    DiscoveredPeerDevice candidate,
  ) async {
    final codeCtrl = TextEditingController();
    String? error;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.phonelink_lock_rounded, color: AppColors.trustBlue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Confirm 6-Digit Pairing',
                  style: TextStyle(fontSize: 17),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Device: ${candidate.deviceName}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.deepNavy,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'PAIRING CODE ON COMPANION SCREEN',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 0.7,
                          color: Color(0xFF94A3B8),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        candidate.pairingCode,
                        style: const TextStyle(
                          fontSize: 30,
                          letterSpacing: 6,
                          color: AppColors.cyberCyan,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: 'Re-enter 6-digit code to pair',
                    errorText: error,
                  ),
                ),
                const Text(
                  'Generates a unique 256-bit HMAC-SHA256 shared key stored inside Android Keystore.',
                  style: TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final paired = await ref
                    .read(aegisProvider.notifier)
                    .confirmPeerPairing(
                      candidate: candidate,
                      enteredCode: codeCtrl.text,
                    );
                if (paired != null) {
                  unawaited(HapticFeedback.mediumImpact());
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            'Paired ${paired.deviceName} with HMAC-SHA256 key.'),
                      ),
                    );
                  }
                } else {
                  setState(() => error = 'Code does not match. Check again.');
                }
              },
              child: const Text('Verify & Pair'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);
    final radio = state.radioStatus;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trusted Nearby Devices'),
        actions: [
          IconButton(
            tooltip: 'Refresh radio status',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: controller.refreshRadioStatus,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Gradient Header Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.deepNavy, Color(0xFF1E3A8A)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        PulsingShieldBadge(
                          active: state.peerControlEnabled,
                          color: AppColors.cyberCyan,
                          icon: Icons.bluetooth_connected_rounded,
                          size: 46,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Offline Peer Link',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'BLE / Wi-Fi Direct • Zero Cloud • HMAC Signed',
                                style: TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _RadioChip(
                          label: 'Bluetooth',
                          on: radio.bluetoothEnabled || state.peerDemoMode,
                          icon: Icons.bluetooth_rounded,
                        ),
                        _RadioChip(
                          label: 'Wi-Fi Direct',
                          on: radio.wifiEnabled || state.peerDemoMode,
                          icon: Icons.wifi_rounded,
                        ),
                        const _RadioChip(
                          label: 'INTERNET Blocked',
                          on: true,
                          icon: Icons.wifi_off_rounded,
                        ),
                      ],
                    ),
                    if (!state.peerDemoMode &&
                        !radio.readyForOfflineLink) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.warningAmber,
                            ),
                            onPressed: () =>
                                controller.openPermissionSettings('bluetooth'),
                            icon: const Icon(Icons.settings_bluetooth_rounded,
                                size: 16),
                            label: const Text('Enable Bluetooth Manually'),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.cyberCyan,
                            ),
                            onPressed: () =>
                                controller.openPermissionSettings('wifi'),
                            icon: const Icon(Icons.settings_rounded, size: 16),
                            label: const Text('Wi-Fi Settings'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Master Toggles
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.security_rounded,
                          color: AppColors.trustBlue),
                      title: const Text(
                        'Allow Trusted Device Control',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Primary mode: replies with STATUS_REPORT & accepts signed CMD_FREEZE',
                      ),
                      value: state.peerControlEnabled,
                      onChanged: controller.setPeerControlEnabled,
                    ),
                    const Divider(),
                    SwitchListTile(
                      secondary: const Icon(Icons.science_outlined,
                          color: AppColors.warningAmber),
                      title: const Text(
                        'Live Demo / Simulation Mode',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Test discovery, 6-digit pairing & CMD_FREEZE on a single phone',
                      ),
                      value: state.peerDemoMode,
                      onChanged: controller.setPeerDemoMode,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Pair New Device CTA
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: state.isPeerScanning
                      ? null
                      : controller.scanForNearbyPeers,
                  icon: state.isPeerScanning
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.radar_rounded),
                  label: Text(
                    state.isPeerScanning
                        ? 'Scanning Nearby Radios...'
                        : 'Pair New Device',
                  ),
                ),
              ),

              if (state.discoveredPeers.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text(
                  'Nearby AegisFlow Devices',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < state.discoveredPeers.length; i++) ...[
                        Builder(
                          builder: (context) {
                            final d = state.discoveredPeers[i];
                            return ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFEFF6FF),
                                child: Icon(Icons.smartphone_rounded,
                                    color: AppColors.trustBlue),
                              ),
                              title: Text(
                                d.deviceName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle:
                                  Text('${d.deviceId} • Signal ${d.rssi} dBm'),
                              trailing: FilledButton(
                                onPressed: () =>
                                    _showPairingDialog(context, ref, d),
                                child: const Text('Pair'),
                              ),
                            );
                          },
                        ),
                        if (i < state.discoveredPeers.length - 1)
                          const Divider(),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),
              Row(
                children: [
                  const Text(
                    'Paired Devices',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  PrivacyBadge(
                    label: '${state.pairedPeers.length} Keystore-Bound',
                    color: AppColors.safeEmerald,
                    icon: Icons.key_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (state.pairedPeers.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text(
                        'No paired devices yet.\nTap "Pair New Device" to establish an offline HMAC-signed link.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                    ),
                  ),
                )
              else
                for (final peer in state.pairedPeers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor:
                                      (peer.lastKnownFrozen
                                              ? AppColors.criticalRed
                                              : AppColors.safeEmerald)
                                          .withValues(alpha: 0.14),
                                  child: Icon(
                                    peer.lastKnownFrozen
                                        ? Icons.lock_rounded
                                        : Icons.verified_user_rounded,
                                    color: peer.lastKnownFrozen
                                        ? AppColors.criticalRed
                                        : AppColors.safeEmerald,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        peer.deviceName,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Trust: ${peer.lastKnownTrustScore ?? state.latestSnapshot.trustScore.round()} • Mode: ${peer.lastKnownMode.toUpperCase()}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.color,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      controller.unpairPeer(peer.deviceId),
                                  child: const Text(
                                    'Unpair',
                                    style: TextStyle(
                                        color: AppColors.criticalRed),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => controller.pingPeer(peer),
                                    icon: const Icon(Icons.wifi_tethering_rounded,
                                        size: 18),
                                    label: const Text('Ping'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.criticalRed,
                                    ),
                                    onPressed: () => controller
                                        .sendFreezeCommandToPeer(peer),
                                    icon: const Icon(Icons.ac_unit_rounded,
                                        size: 18),
                                    label: const Text('Freeze Device Now'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

              const SizedBox(height: 16),
              const Text(
                'Signed Control Packet Log',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.deepNavy,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in state.peerLogs.take(6))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          line,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: Color(0xFF67E8F9),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RadioChip extends StatelessWidget {
  const _RadioChip({
    required this.label,
    required this.on,
    required this.icon,
  });

  final String label;
  final bool on;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final color = on ? AppColors.safeEmerald : AppColors.warningAmber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

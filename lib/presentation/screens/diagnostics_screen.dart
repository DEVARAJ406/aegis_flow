import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/behavioral_samples.dart';
import '../providers/aegis_providers.dart';
import '../widgets/security_widgets.dart';

/// Step 12 — Zero-Drift Status & Diagnostics (Performance Monitor).
class DiagnosticsScreen extends ConsumerStatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  ConsumerState<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends ConsumerState<DiagnosticsScreen> {
  Offset? _panStart;
  DateTime? _panStartTime;
  double _lastVelocity = 0.0;
  DateTime? _lastTapTime;

  void _recordTapTiming() {
    final now = DateTime.now();
    final flight = _lastTapTime == null
        ? 135.0
        : now
            .difference(_lastTapTime!)
            .inMilliseconds
            .toDouble()
            .clamp(15.0, 900.0);
    _lastTapTime = now;
    ref.read(aegisProvider.notifier).feedLiveKeystrokeTiming(
          KeystrokeTimingSample(
            timestampMs: now.millisecondsSinceEpoch,
            dwellMs: 92.0 + (flight * 0.08).clamp(0.0, 80.0),
            flightMs: flight,
            digramIntervalMs: flight + 92.0,
            pressure: 0.54,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);
    final snap = state.latestSnapshot;
    final integrity = state.integrityReport;
    final bufferPct = (snap.replayBufferCount / snap.replayBufferCapacity)
        .clamp(0.0, 1.0);
    final latencyOk = snap.inferenceLatencyMs <= AppConstants.targetMaxLatencyMs;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Zero-Drift Diagnostics'),
        actions: [
          IconButton(
            tooltip: 'Refresh integrity checks',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: controller.refreshIntegrity,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Runtime Engine Metrics Grid
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.5,
                children: [
                  _MetricCard(
                    label: 'Inference Latency',
                    value: '${snap.inferenceLatencyMs.toStringAsFixed(1)} ms',
                    sub: 'Target < 20 ms',
                    color: latencyOk
                        ? AppColors.safeEmerald
                        : AppColors.warningAmber,
                    icon: Icons.speed_rounded,
                  ),
                  _MetricCard(
                    label: 'Window Buffer Fill',
                    value: '${(snap.windowFillRatio * 100).round()}%',
                    sub: '3.0s overlapping frame',
                    color: AppColors.trustBlue,
                    icon: Icons.view_timeline_rounded,
                  ),
                  _MetricCard(
                    label: 'Sensor Sampling',
                    value: '${snap.samplingHz} Hz',
                    sub: snap.samplingHz > 30
                        ? 'Elevated (Risk)'
                        : 'Nominal Low-Power',
                    color: snap.samplingHz > 30
                        ? AppColors.warningAmber
                        : AppColors.cyberCyan,
                    icon: Icons.sensors_rounded,
                  ),
                  _MetricCard(
                    label: 'RAM & Battery',
                    value: '${snap.ramFootprintMb.toStringAsFixed(1)} MB',
                    sub:
                        '~${snap.estimatedBatteryPercentPerDay.toStringAsFixed(1)}% / day',
                    color: AppColors.safeEmerald,
                    icon: Icons.battery_saver_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Zero-Drift Adaptation Protocol Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.auto_fix_high_rounded,
                              color: AppColors.trustBlue),
                          const SizedBox(width: 8),
                          const Text(
                            'Zero-Drift Adaptation Gate',
                            style: TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                          const Spacer(),
                          PrivacyBadge(
                            label: 'τ = 0.85',
                            color: snap.acceptedForAdaptation
                                ? AppColors.safeEmerald
                                : AppColors.criticalRed,
                            icon: snap.acceptedForAdaptation
                                ? Icons.check_circle_rounded
                                : Icons.block_rounded,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        snap.adaptationGateReason,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'FIFO Replay Buffer (${snap.replayBufferCount}/${snap.replayBufferCapacity})',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            'Anchors: ${snap.anchorVectorCount}',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: bufferPct,
                          minHeight: 8,
                          color: AppColors.trustBlue,
                          backgroundColor: Theme.of(context).dividerColor,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Accepted: ${state.acceptedAdaptations}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.safeEmerald,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'Poison-Blocked: ${state.rejectedAdaptations}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.criticalRed,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      Row(
                        children: [
                          Expanded(
                            child: FilterChip(
                              label: const Text('Charging'),
                              selected: state.isChargingSimulated,
                              onSelected: (v) => controller
                                  .setDevicePowerFlags(isCharging: v),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilterChip(
                              label: const Text('Device Idle'),
                              selected: state.isIdleSimulated,
                              onSelected: (v) =>
                                  controller.setDevicePowerFlags(isIdle: v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: controller.triggerIdleCalibration,
                        icon: const Icon(Icons.tune_rounded),
                        label: const Text('Run Idle Calibration Now'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Live Content-Blind Gesture/Timing Pad
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Live Content-Blind Sensor Pad',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap or swipe below to inject real numerical touch velocity & cadence into Stage 2. Zero text or UI content captured.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: _recordTapTiming,
                        onPanStart: (details) {
                          _panStart = details.localPosition;
                          _panStartTime = DateTime.now();
                        },
                        onPanEnd: (details) {
                          final start = _panStart;
                          final t0 = _panStartTime;
                          if (start == null || t0 == null) return;
                          final dtMs = DateTime.now()
                              .difference(t0)
                              .inMilliseconds
                              .toDouble()
                              .clamp(25.0, 3000.0);
                          final v = details.velocity.pixelsPerSecond;
                          final speed = math.sqrt(v.dx * v.dx + v.dy * v.dy);
                          setState(() => _lastVelocity = speed);
                          controller.feedLiveTouchKinematics(
                            TouchKinematicsSample(
                              timestampMs: DateTime.now().millisecondsSinceEpoch,
                              startX: start.dx,
                              startY: start.dy,
                              endX: start.dx + v.dx * 0.08,
                              endY: start.dy + v.dy * 0.08,
                              durationMs: dtMs,
                              velocityPxPerSec: speed.clamp(100, 6500),
                              acceleration: (speed / (dtMs / 1000.0)).clamp(0, 20000),
                              jerk: (speed * 3.8).clamp(0, 60000),
                              curvature: 0.16,
                              straightnessRatio: 0.9,
                              contactMajor: 28,
                              contactMinor: 21,
                              scrollMomentum: speed * 0.8,
                            ),
                          );
                        },
                        child: Container(
                          height: 92,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: AppColors.trustBlue.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.trustBlue.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.touch_app_rounded,
                                    color: AppColors.trustBlue),
                                const SizedBox(height: 4),
                                Text(
                                  _lastVelocity > 0
                                      ? 'Last Swipe: ${_lastVelocity.round()} px/s (buffered)'
                                      : 'Tap or Swipe to Test Pipeline',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.trustBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Anti-Tamper Integrity Status
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Security & Anti-Tamper Checks',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      _CheckRow(
                        label: 'Root / Tamper Detection',
                        ok: !(integrity?.isRootedOrTampered ?? false),
                        status: (integrity?.isRootedOrTampered ?? false)
                            ? 'Risk Flagged'
                            : 'Clean',
                      ),
                      _CheckRow(
                        label: 'Model Runtime',
                        ok: true,
                        status: snap.usedTfliteModel
                            ? 'Quantized TFLite'
                            : 'Deterministic Fallback',
                      ),
                      const _CheckRow(
                        label: 'Network Isolation',
                        ok: true,
                        status: '0 Permissions (Offline)',
                      ),
                      _CheckRow(
                        label: 'Keystore / TEE',
                        ok: true,
                        status: (integrity?.isHardwareKeystoreAvailable ?? true)
                            ? 'Bound'
                            : 'Fallback Vault',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Pipeline Activity Feed
              const Text(
                'Pipeline Event Log (Zero Content)',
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
                    for (final line in state.pipelineLogs.take(8))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          line,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: Color(0xFF93C5FD),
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

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
                letterSpacing: -0.5,
              ),
            ),
            Text(
              sub,
              style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.label,
    required this.ok,
    required this.status,
  });

  final String label;
  final bool ok;
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.safeEmerald : AppColors.criticalRed;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.error_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            status,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

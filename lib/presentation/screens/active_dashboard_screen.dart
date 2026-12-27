import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/behavioral_samples.dart';
import '../providers/aegis_providers.dart';
import '../widgets/security_widgets.dart';
import '../widgets/trust_gauge_widget.dart';

/// Step 7 — Active Security Dashboard (upgraded Play Store-ready cybersecurity UI).
class ActiveDashboardScreen extends ConsumerWidget {
  const ActiveDashboardScreen({super.key});

  void _openSimulator(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const ThreatSimulatorSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(aegisProvider);
    final controller = ref.read(aegisProvider.notifier);
    final snapshot = state.latestSnapshot;
    final trustColor = AppColors.forTrustScore(snapshot.trustScore);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final stateLabel = state.guestSession.isActive
        ? 'Guest Mode'
        : switch (snapshot.tier) {
            TrustTier.high => 'Protected',
            TrustTier.elevated => 'Monitoring',
            TrustTier.critical => 'Alert',
          };

    final spots = List.generate(
      state.trustHistory.length,
      (i) => FlSpot(i.toDouble(), state.trustHistory[i].score),
    );

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Row(
          children: [
            Image.asset(
              'assets/images/aegisflow_logo.png',
              width: 30,
              height: 30,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.shield_rounded,
                color: AppColors.trustBlue,
              ),
            ),
            const SizedBox(width: 8),
            const Text('Active Shield'),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: trustColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: trustColor.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 8, color: trustColor),
                const SizedBox(width: 6),
                Text(
                  stateLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: trustColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSimulator(context),
        backgroundColor: AppColors.deepNavy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.bolt_rounded, color: AppColors.cyberCyan),
        label: const Text(
          'Simulate Threat',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Gradient Status Header with Animated Pulsing Shield
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.deepNavy,
                      trustColor.withValues(alpha: 0.85),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: trustColor.withValues(alpha: 0.2),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    PulsingShieldBadge(
                      active: state.realTimeMonitoring,
                      color: Colors.white,
                      icon: state.realTimeMonitoring
                          ? Icons.shield_rounded
                          : Icons.shield_outlined,
                      size: 48,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.realTimeMonitoring
                                ? 'Continuous Guard Active'
                                : 'Monitoring Paused',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Grace: ${AegisController.formatGraceDuration(state.gracePeriodSeconds)} • Freeze < ${state.freezeThreshold.round()} • ${state.pairedPeers.length} Peer(s)',
                            style: const TextStyle(
                              color: Color(0xFFE2E8F0),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Trusted Nearby Devices',
                      onPressed: () => context.push('/trusted-devices'),
                      icon: const Icon(
                        Icons.phonelink_lock_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),

              // Live Grace-Period Countdown Banner
              if (snapshot.graceTimerActive &&
                  state.securityMode == SecurityMode.active) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.warningAmber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.warningAmber.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_rounded,
                          color: AppColors.warningAmber),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Anomaly detected — freezing device in ${snapshot.graceRemainingSeconds}s unless trust recovers.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Guest Session Banner (if active)
              if (state.guestSession.isActive) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.trustBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.trustBlue.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.person_outline_rounded,
                          color: AppColors.trustBlue),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Guest Mode (${state.guestSession.durationMinutes}m) — Owner profile is isolated.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: controller.endGuestSession,
                        child: const Text('End'),
                      ),
                    ],
                  ),
                ),
              ],

              // Trust Score Radial Gauge Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                  child: Column(
                    children: [
                      TrustGaugeWidget(
                        score: snapshot.trustScore,
                        freezeThreshold: state.freezeThreshold,
                        size: 224,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        snapshot.activeAction,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: trustColor,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          _TelemetryChip(
                            icon: Icons.timer_outlined,
                            text:
                                '${snapshot.inferenceLatencyMs.toStringAsFixed(1)} ms',
                          ),
                          _TelemetryChip(
                            icon: Icons.sensors_rounded,
                            text: '${snapshot.samplingHz} Hz',
                          ),
                          _TelemetryChip(
                            icon: Icons.memory_rounded,
                            text: snapshot.usedTfliteModel
                                ? 'TFLite INT8'
                                : 'On-Device Scorer',
                          ),
                          const _TelemetryChip(
                            icon: Icons.wifi_off_rounded,
                            text: '0 Cloud Calls',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Step 11: Global Security Mode Toggle Card
              const GlobalSecurityModeCard(),
              const SizedBox(height: 14),

              // 7-Day Stability Area Chart with Custom Freeze Threshold Line
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            '7-Day Stability',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Freeze Line: ${state.freezeThreshold.round()}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.criticalRed,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 168,
                        child: LineChart(
                          LineChartData(
                            minY: 0,
                            maxY: 100,
                            extraLinesData: ExtraLinesData(
                              horizontalLines: [
                                HorizontalLine(
                                  y: state.freezeThreshold,
                                  color: AppColors.criticalRed
                                      .withValues(alpha: 0.7),
                                  strokeWidth: 1.5,
                                  dashArray: [6, 4],
                                ),
                              ],
                            ),
                            gridData: FlGridData(
                              show: true,
                              horizontalInterval: 25,
                              drawVerticalLine: false,
                              getDrawingHorizontalLine: (_) => FlLine(
                                color: isDark
                                    ? AppColors.darkBorder
                                    : AppColors.lightBorder,
                                strokeWidth: 1,
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  interval: 25,
                                  reservedSize: 30,
                                  getTitlesWidget: (val, _) => Text(
                                    val.toInt().toString(),
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  interval: (state.trustHistory.length / 4)
                                      .ceilToDouble()
                                      .clamp(1, 5),
                                  getTitlesWidget: (val, _) {
                                    final idx = val.toInt();
                                    if (idx < 0 ||
                                        idx >= state.trustHistory.length) {
                                      return const SizedBox.shrink();
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        state.trustHistory[idx].label,
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            lineBarsData: [
                              LineChartBarData(
                                spots: spots,
                                isCurved: true,
                                color: trustColor,
                                barWidth: 3,
                                dotData: const FlDotData(show: false),
                                belowBarData: BarAreaData(
                                  show: true,
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      trustColor.withValues(alpha: 0.3),
                                      trustColor.withValues(alpha: 0.02),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Quick Security Toggles
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.radar_rounded,
                          color: AppColors.safeEmerald),
                      title: const Text('Real-Time Monitoring',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle:
                          const Text('Passive on-device behavioral checks'),
                      value: state.realTimeMonitoring,
                      onChanged: controller.toggleRealTimeMonitoring,
                    ),
                    const Divider(),
                    SwitchListTile(
                      secondary: const Icon(Icons.phonelink_lock_rounded,
                          color: AppColors.trustBlue),
                      title: const Text('Motion Lock (Anti-Snatch)',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle:
                          const Text('Auto-freeze on sudden grab/run spike'),
                      value: state.motionLockEnabled,
                      onChanged: controller.toggleMotionLock,
                    ),
                    const Divider(),
                    SwitchListTile(
                      secondary: const Icon(Icons.explore_outlined,
                          color: AppColors.warningAmber),
                      title: const Text('Geo-Anomaly Alert',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text(
                          'Coarse routine deviation only (no raw GPS)'),
                      value: state.geoAnomalyAlertEnabled,
                      onChanged: controller.toggleGeoAnomalyAlert,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/learning-phase'),
                      icon: const Icon(Icons.donut_large_rounded, size: 18),
                      label: Text(
                          'Baseline ${(state.learningProgress * 100).round()}%'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.go('/verify'),
                      icon: const Icon(Icons.verified_user_outlined, size: 18),
                      label: const Text('Verify Hub'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TelemetryChip extends StatelessWidget {
  const _TelemetryChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightSurfaceAlt,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.trustBlue),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/aegis_providers.dart';
import '../screens/active_dashboard_screen.dart';
import '../screens/ble_remote_screen.dart';
import '../screens/diagnostics_screen.dart';
import '../screens/emergency_allowed_apps_screen.dart';
import '../screens/emergency_lock_screen.dart';
import '../screens/guest_pin_screen.dart';
import '../screens/learning_dashboard_screen.dart';
import '../screens/learning_setup_screen.dart';
import '../screens/main_shell.dart';
import '../screens/owner_pin_screen.dart';
import '../screens/register_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/trusted_device_screen.dart';
import '../screens/verification_hub_screen.dart';
import '../screens/welcome_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final lockNotifier = ValueNotifier<bool>(false);
  ref.listen<bool>(
    aegisProvider.select((s) => s.emergencyLocked),
    (_, locked) => lockNotifier.value = locked,
  );
  ref.onDispose(lockNotifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: lockNotifier,
    redirect: (context, state) {
      final isLocked = ref.read(aegisProvider).emergencyLocked;
      final path = state.uri.path;
      // Allow emergency lock -> verify identity or open Emergency Apps.
      if (isLocked &&
          path != '/emergency-lock' &&
          path != '/verify' &&
          path != '/emergency-apps') {
        return '/emergency-lock';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, state) => RegisterScreen(
          isLoginMode: state.uri.queryParameters['mode'] == 'login',
        ),
      ),
      GoRoute(
        path: '/owner-pin',
        builder: (_, __) => const OwnerPinScreen(),
      ),
      GoRoute(
        path: '/guest-pin',
        builder: (_, __) => const GuestPinScreen(),
      ),
      GoRoute(
        path: '/learning-setup',
        builder: (_, __) => const LearningSetupScreen(),
      ),
      GoRoute(
        path: '/learning-phase',
        builder: (_, __) => const LearningDashboardScreen(),
      ),
      GoRoute(
        path: '/emergency-lock',
        builder: (_, __) => const EmergencyLockScreen(),
      ),
      GoRoute(
        path: '/emergency-apps',
        builder: (_, __) => const EmergencyAllowedAppsScreen(),
      ),
      GoRoute(
        path: '/ble-remote',
        builder: (_, __) => const BleRemoteScreen(),
      ),
      ShellRoute(
        builder: (_, __, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, __) => const ActiveDashboardScreen(),
          ),
          GoRoute(
            path: '/diagnostics',
            builder: (_, __) => const DiagnosticsScreen(),
          ),
          GoRoute(
            path: '/verify',
            builder: (_, state) => VerificationHubScreen(
              fromLock: state.uri.queryParameters['fromLock'] == '1',
            ),
          ),
          GoRoute(
            path: '/settings',
            builder: (_, __) => const SettingsScreen(),
          ),
          GoRoute(
            path: '/trusted-devices',
            builder: (_, __) => const TrustedDeviceScreen(),
          ),
        ],
      ),
    ],
  );
});

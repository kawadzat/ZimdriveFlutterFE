import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../auth/login_screen.dart';
import '../auth/signUp.dart';
import '../driver/driver_dashboard.dart';
import '../home_screen.dart';
import '../passenger/passenger_dashboard.dart';
import '../splash-screen/splash-screen.dart';
import '../sysadmin/sysadmin_dashboard.dart';

GoRouter createAppRouter(GlobalKey<NavigatorState> navigatorKey) {
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return LoginScreen(
            initialAsDriver: extra['asDriver'] == true,
            initialAsSysadmin: extra['asSysadmin'] == true,
          );
        },
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return SignUp(initialAsDriver: extra['asDriver'] == true);
        },
      ),
      GoRoute(
        path: '/driver',
        builder: (context, state) => const DriverDashboard(),
      ),
      GoRoute(
        path: '/passenger',
        builder: (context, state) => const PassengerDashboard(),
      ),
      GoRoute(
        path: '/sysadmin',
        builder: (context, state) => const SysadminDashboard(),
      ),
    ],
  );
}

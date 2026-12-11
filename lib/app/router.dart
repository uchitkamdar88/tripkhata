import 'package:go_router/go_router.dart';

import '../features/dashboard/trip_dashboard_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settle/settle_report_screen.dart';
import '../features/trips/create_trip_screen.dart';
import '../features/trips/manage_members_screen.dart';
import '../features/trips/my_trips_screen.dart';
import '../features/welcome/welcome_screen.dart';

GoRouter createAppRouter({required bool hasProfile}) {
  return GoRouter(
    initialLocation: hasProfile ? '/trips' : '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/trips',
        builder: (context, state) => const MyTripsScreen(),
      ),
      GoRoute(
        path: '/trips/new',
        builder: (context, state) => const CreateTripScreen(),
      ),
      GoRoute(
        path: '/trips/:tripId',
        builder: (context, state) => TripDashboardScreen(
          tripId: state.pathParameters['tripId']!,
        ),
      ),
      GoRoute(
        path: '/trips/:tripId/edit',
        builder: (context, state) => CreateTripScreen(
          tripId: state.pathParameters['tripId']!,
        ),
      ),
      GoRoute(
        path: '/trips/:tripId/members',
        builder: (context, state) => ManageMembersScreen(
          tripId: state.pathParameters['tripId']!,
        ),
      ),
      GoRoute(
        path: '/trips/:tripId/settle',
        builder: (context, state) => SettleReportScreen(
          tripId: state.pathParameters['tripId']!,
          initialTabIndex: 0,
        ),
      ),
      GoRoute(
        path: '/trips/:tripId/report',
        builder: (context, state) => SettleReportScreen(
          tripId: state.pathParameters['tripId']!,
          initialTabIndex: 1,
        ),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
}

import 'package:go_router/go_router.dart';

import '../../models/hr_request.dart';

import '../../screens/attendance/attendance_screen.dart';
import '../../screens/evaluation/evaluation_form_screen.dart';
import '../../screens/evaluation/evaluation_screen.dart';
import '../../screens/home/home_screen.dart';
import '../../screens/login/login_screen.dart';
import '../../screens/login/otp_screen.dart';
import '../../screens/notifications/notifications_screen.dart';
import '../../screens/profile/profile_screen.dart';
import '../../screens/request_form/request_form_screen.dart';
import '../../screens/requests/request_list_screen.dart';
import '../../screens/requests/requests_screen.dart';
import '../../screens/requests/reviewed_requests_screen.dart';
import '../../screens/shell/main_shell.dart';

/// "leave" -> RequestCategory.leave. Unknown text -> leave (never crash).
RequestCategory _category(GoRouterState state) =>
    RequestCategory.values.asNameMap()[state.pathParameters['category']] ??
    RequestCategory.leave;

class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) {
          final initialPhone = state.extra as String? ?? '';
          return EssdeeLoginScreen(initialPhoneNumber: initialPhone);
        },
      ),
      GoRoute(
        path: '/otp-verification',
        name: 'otp-verification',
        builder: (context, state) {
          final phoneNumber = state.extra as String? ?? '';
          return EssdeeOtpScreen(phoneNumber: phoneNumber);
        },
      ),

      // ---- Full-screen pages (no bottom nav). Open with context.push(...) ----
      GoRoute(
        path: '/attendance',
        name: 'attendance',
        builder: (context, state) => const AttendanceScreen(),
      ),
      GoRoute(
        path: '/notifications',
        name: 'notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (context, state) => const ProfileScreen(),
        routes: [
          // /profile/employee, /profile/company, /profile/contact
          GoRoute(
            path: ':section',
            builder: (context, state) => ProfileInfoScreen(
              section: ProfileSection.values.asNameMap()[
                      state.pathParameters['section']] ??
                  ProfileSection.employee,
            ),
          ),
        ],
      ),
      // New request: /request/new/leave   (must come before /request/:id)
      GoRoute(
        path: '/request/new/:category',
        builder: (context, state) =>
            RequestFormScreen.create(category: _category(state)),
      ),
      // Existing request: /request/L101
      GoRoute(
        path: '/request/:id',
        builder: (context, state) =>
            RequestFormScreen.edit(requestId: state.pathParameters['id']!),
      ),
      // "View List ›": /requests/list/drafts/leave
      GoRoute(
        path: '/requests/list/:kind/:category',
        builder: (context, state) => RequestListScreen(
          kind: RequestListKind.values.asNameMap()[state.pathParameters['kind']] ??
              RequestListKind.drafts,
          category: _category(state),
        ),
      ),
      GoRoute(
        path: '/requests/reviewed/:category',
        builder: (context, state) =>
            ReviewedRequestsScreen(category: _category(state)),
      ),
      GoRoute(
        path: '/evaluation/form',
        builder: (context, state) => const EvaluationFormScreen(),
      ),

      // Bottom-navigation area. Each branch = one tab with its own
      // navigation stack (kept alive when switching tabs).
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                name: 'home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/requests',
                name: 'requests',
                builder: (context, state) => const RequestsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/evaluation',
                name: 'evaluation',
                builder: (context, state) => const EvaluationScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
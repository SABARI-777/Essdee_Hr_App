import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../models/hr_request.dart';

import '../screens/attendance/attendance_screen.dart';
import '../screens/evaluation/evaluation_form_screen.dart';
import '../screens/evaluation/evaluation_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/login/login_screen.dart';
import '../screens/login/otp_screen.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/request_form/request_form_screen.dart';
import '../screens/requests/draft_list_screen.dart';
import '../screens/requests/my_requests_screen.dart';
import '../screens/requests/reviewed_requests_screen.dart';
import '../screens/requests/team_requests_screen.dart';
import '../screens/shell/main_shell.dart';
import '../screens/shell/sliding_branch_container.dart';
import '../screens/update/update_screen.dart';

/// Unknown text -> leave (never crash).
RequestCategory _category(GoRouterState state) =>
    RequestCategory.values.asNameMap()[state.pathParameters['category']] ??
    RequestCategory.leave;

class AppRouter {
  /// Set when the server says this version is too old; every route then leads to /update.
  static final updateRequired = ValueNotifier<bool>(false);

  static String? _redirect(GoRouterState state) {
    final atUpdate = state.matchedLocation == '/update';
    if (updateRequired.value) return atUpdate ? null : '/update';
    return atUpdate ? '/login' : null;
  }

  static final GoRouter router = GoRouter(
    initialLocation: '/login',
    refreshListenable: updateRequired,
    redirect: (context, state) => _redirect(state),
    routes: [
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) {
          final initialPhone = state.extra as String? ?? '';
          return EssdeeLoginScreen(
            initialPhoneNumber: initialPhone,
            notice: state.uri.queryParameters['notice'],
          );
        },
      ),
      GoRoute(
        path: '/update',
        name: 'update',
        builder: (context, state) => const UpdateScreen(),
      ),
      GoRoute(
        path: '/otp-verification',
        name: 'otp-verification',
        builder: (context, state) {
          final phoneNumber = state.extra as String? ?? '';
          return EssdeeOtpScreen(phoneNumber: phoneNumber);
        },
      ),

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
        // Employee / Company / Contact open as bottom sheets, not pages.
        builder: (context, state) => const ProfileScreen(),
      ),
      // Must come before /request/:id.
      GoRoute(
        path: '/request/new/:category',
        builder: (context, state) =>
            RequestFormScreen.create(category: _category(state)),
      ),
      GoRoute(
        path: '/request/:id',
        builder: (context, state) =>
            RequestFormScreen.edit(requestId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/requests/list/drafts/:category',
        builder: (context, state) => DraftListScreen(category: _category(state)),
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

      StatefulShellRoute(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        // Tabs slide sideways when switched (an IndexedStack would just swap).
        navigatorContainerBuilder: (context, navigationShell, children) =>
            SlidingBranchContainer(
              currentIndex: navigationShell.currentIndex,
              children: children,
            ),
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
                path: '/my-requests',
                name: 'my-requests',
                builder: (context, state) => const MyRequestsScreen(),
              ),
            ],
          ),
          // Its tab shows only when someone reports to me (MainShell).
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/team-requests',
                name: 'team-requests',
                builder: (context, state) => const TeamRequestsScreen(),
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
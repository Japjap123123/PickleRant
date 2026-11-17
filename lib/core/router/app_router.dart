import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin/admin_screens.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/onboarding_screen.dart';
import '../../features/auth/signup_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/feed/feed_screens.dart';
import '../../features/feed/main_shell_screen.dart';
import '../../features/glossary/glossary_screens.dart';
import '../../features/moderation/moderation_screens.dart';
import '../../features/notifications/notifications_screens.dart';
import '../../features/profile/profile_screens.dart';
import '../../features/rant/rant_screens.dart';
import '../../features/search/search_screens.dart';
import '../../features/settings/settings_screens.dart';
import '../../providers/auth_provider.dart';
import 'route_names.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final GlobalKey<NavigatorState> _feedNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'feedNav');
final GlobalKey<NavigatorState> _leaderboardNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'leaderboardNav');
final GlobalKey<NavigatorState> _createNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'createNav');
final GlobalKey<NavigatorState> _searchNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'searchNav');
final GlobalKey<NavigatorState> _profileNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'profileNav');

GoRouter createRouter(AuthProvider authProvider) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: authProvider,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final isSplash = loc == '/splash';
      final isOnboarding = loc == '/onboarding';
      final isAuthRoute = loc == '/login' || loc == '/signup';

      if (isSplash) return null;

      // Unauthenticated flow
      if (!authProvider.isAuthenticated) {
        if (!authProvider.hasSeenOnboarding && !isOnboarding) {
          return '/onboarding';
        }
        if (isOnboarding || isAuthRoute) {
          return null;
        }
        return '/login';
      }

      // Authenticated flow
      if (isAuthRoute || isOnboarding) {
        return '/feed';
      }

      // Moderator route guard
      if (loc.startsWith('/mod')) {
        if (!authProvider.isModerator) {
          return '/feed';
        }
      }

      // Admin route guard
      if (loc.startsWith('/admin')) {
        if (!authProvider.isAdmin) {
          return '/feed';
        }
      }

      return null;
    },
    routes: [
      // Splash
      GoRoute(
        path: '/splash',
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),

      // Onboarding
      GoRoute(
        path: '/onboarding',
        name: RouteNames.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),

      // Auth
      GoRoute(
        path: '/login',
        name: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        name: RouteNames.signup,
        builder: (context, state) => const SignUpScreen(),
      ),

      // Main Shell with 5 Tabs: Home, Leaderboard, Create Rant, Search, Profile
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShellScreen(navigationShell: navigationShell);
        },
        branches: [
          // 0: Home (Feed) Branch
          StatefulShellBranch(
            navigatorKey: _feedNavigatorKey,
            routes: [
              GoRoute(
                path: '/feed',
                name: RouteNames.feed,
                builder: (context, state) => const FeedScreen(),
              ),
            ],
          ),

          // 1: Leaderboard Branch
          StatefulShellBranch(
            navigatorKey: _leaderboardNavigatorKey,
            routes: [
              GoRoute(
                path: '/leaderboard',
                name: RouteNames.leaderboard,
                builder: (context, state) => const CourtLeaderboardScreen(),
              ),
            ],
          ),

          // 2: Create Rant Branch (center button)
          StatefulShellBranch(
            navigatorKey: _createNavigatorKey,
            routes: [
              GoRoute(
                path: '/create-rant',
                name: RouteNames.createRant,
                builder: (context, state) => const CreateEditRantScreen(),
              ),
            ],
          ),

          // 3: Search Branch
          StatefulShellBranch(
            navigatorKey: _searchNavigatorKey,
            routes: [
              GoRoute(
                path: '/search',
                name: RouteNames.search,
                builder: (context, state) => const SearchScreen(),
              ),
            ],
          ),

          // 4: Profile Branch
          StatefulShellBranch(
            navigatorKey: _profileNavigatorKey,
            routes: [
              GoRoute(
                path: '/profile',
                name: RouteNames.myProfile,
                builder: (context, state) => const MyProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // Extra Screens pushed onto root navigator (with back button)
      GoRoute(
        path: '/notifications',
        name: RouteNames.notifications,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/rant/:id',
        name: RouteNames.rantDetail,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return RantDetailScreen(rantId: id);
        },
      ),
      GoRoute(
        path: '/edit-rant/:id',
        name: RouteNames.editRant,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'];
          return CreateEditRantScreen(rantId: id);
        },
      ),
      GoRoute(
        path: '/user/:id',
        name: RouteNames.userProfile,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return UserProfileScreen(userId: id);
        },
      ),
      GoRoute(
        path: '/profile/edit',
        name: RouteNames.editProfile,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/saved-rants',
        name: RouteNames.savedRants,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SavedRantsScreen(),
      ),
      GoRoute(
        path: '/glossary',
        name: RouteNames.glossary,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const GlossaryScreen(),
      ),
      GoRoute(
        path: '/settings',
        name: RouteNames.settings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/guidelines',
        name: RouteNames.guidelines,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const GuidelinesScreen(),
      ),

      // Moderator routes
      GoRoute(
        path: '/mod',
        name: RouteNames.modDashboard,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ModDashboardScreen(),
      ),
      GoRoute(
        path: '/mod/pending',
        name: RouteNames.modPending,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ModPendingScreen(),
      ),
      GoRoute(
        path: '/mod/reports',
        name: RouteNames.modReports,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ModReportsScreen(),
      ),
      GoRoute(
        path: '/mod/review/:targetType/:targetId',
        name: RouteNames.modReview,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final targetType = state.pathParameters['targetType'] ?? 'rant';
          final targetId = state.pathParameters['targetId'] ?? '';
          return ModReviewScreen(targetType: targetType, targetId: targetId);
        },
      ),
      GoRoute(
        path: '/mod/logs',
        name: RouteNames.modLogs,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ModLogsScreen(),
      ),
      GoRoute(
        path: '/mod/stats',
        name: RouteNames.modStats,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ModStatsScreen(),
      ),

      // Admin routes
      GoRoute(
        path: '/admin/users',
        name: RouteNames.adminUsers,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AdminUsersScreen(),
      ),
      GoRoute(
        path: '/admin/users/:id',
        name: RouteNames.adminUserDetail,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return AdminUserDetailScreen(userId: id);
        },
      ),
    ],
  );
}

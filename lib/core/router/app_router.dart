import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/forge_motion.dart';
import '../../providers/auth_provider.dart';
import '../../screens/auth/sign_in_screen.dart';
import '../../screens/auth/sign_up_screen.dart';
import '../../screens/auth/forgot_password_screen.dart';
import '../../screens/auth/reset_password_screen.dart';
import '../../screens/shell/app_shell.dart';
import '../../screens/tabs/feed_screen.dart';
import '../../screens/tabs/chats_screen.dart';
import '../../screens/tabs/chat_room_screen.dart';
import '../../screens/tabs/wallet_screen.dart';
import '../../screens/tabs/leaderboard_screen.dart';
import '../../screens/tabs/profile_screen.dart';
import '../../screens/tabs/settings_screen.dart';
import '../../screens/tabs/vault_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/search_screen.dart';
import '../../screens/onboarding_screen.dart';
import '../../screens/events_screen.dart';
import '../../screens/paywall_screen.dart';
import '../../screens/tabs/challenges_screen.dart';
import '../../models/user_profile.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;
  RouterNotifier(this._ref) {
    _ref.listen(authStateProvider, (_, _) => notifyListeners());
  }
}

final _routerNotifierProvider = Provider((ref) => RouterNotifier(ref));

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.read(_routerNotifierProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    refreshListenable: notifier,
    initialLocation: '/feed',
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final isAuth = auth.isAuthenticated;
      final isLoading = auth.isLoading;
      if (isLoading) return null;

      final onAuth =
          state.matchedLocation.startsWith('/sign-in') ||
          state.matchedLocation.startsWith('/sign-up') ||
          state.matchedLocation.startsWith('/forgot') ||
          state.matchedLocation == '/reset-password';

      if (!isAuth && !onAuth) return '/sign-in';
      if (isAuth && onAuth && state.matchedLocation != '/reset-password') {
        return '/feed';
      }
      return null;
    },
    routes: [
      // Auth routes
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/sign-up', builder: (_, _) => const SignUpScreen()),
      GoRoute(path: '/forgot', builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(
        path: '/reset-password',
        builder: (_, _) => const ResetPasswordScreen(),
      ),

      // Shell (bottom nav)
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/feed',
            pageBuilder: (ctx, state) => ForgeMotion.tabPage(
              context: ctx,
              key: state.pageKey,
              child: const FeedScreen(),
            ),
          ),
          GoRoute(
            path: '/vault',
            pageBuilder: (ctx, state) => ForgeMotion.tabPage(
              context: ctx,
              key: state.pageKey,
              child: const VaultScreen(),
            ),
          ),
          GoRoute(
            path: '/chats',
            pageBuilder: (ctx, state) => ForgeMotion.tabPage(
              context: ctx,
              key: state.pageKey,
              child: const ChatsScreen(),
            ),
          ),
          GoRoute(
            path: '/wallet',
            pageBuilder: (ctx, state) => ForgeMotion.tabPage(
              context: ctx,
              key: state.pageKey,
              child: const WalletScreen(),
            ),
          ),
          GoRoute(
            path: '/leaderboard',
            pageBuilder: (ctx, state) => ForgeMotion.tabPage(
              context: ctx,
              key: state.pageKey,
              child: const LeaderboardScreen(),
            ),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (ctx, state) => ForgeMotion.tabPage(
              context: ctx,
              key: state.pageKey,
              child: const ProfileScreen(),
            ),
          ),
        ],
      ),

      // Standalone routes
      GoRoute(
        path: '/chat/:roomId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) =>
            ChatRoomScreen(roomId: state.pathParameters['roomId']!),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/search',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const SearchScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/events',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const EventsScreen(),
      ),
      GoRoute(
        path: '/challenges',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const ChallengesScreen(),
      ),
      GoRoute(
        path: '/paywall',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final feature = state.uri.queryParameters['feature'];
          return PaywallScreen(featureName: feature);
        },
      ),
      GoRoute(
        path: '/profile/:userId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final userId = state.pathParameters['userId'];
          final userProfile =
              state.extra is UserProfile ? state.extra as UserProfile : null;
          return ProfileScreen(userId: userId, userProfile: userProfile);
        },
      ),
      GoRoute(
        path: '/user/:userId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final userId = state.pathParameters['userId'];
          final userProfile =
              state.extra is UserProfile ? state.extra as UserProfile : null;
          return ProfileScreen(userId: userId, userProfile: userProfile);
        },
      ),
    ],
  );
});

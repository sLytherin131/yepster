import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/find_user_screen.dart';
import '../../features/auth/presentation/home_shell_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/profile_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/auth/providers/auth_providers.dart';
import '../../features/chat/presentation/chat_screen.dart';
import '../../features/chat/presentation/create_group_screen.dart';
import '../../features/chat/presentation/group_info_screen.dart';
import '../../features/chat/presentation/new_chat_options_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/splash/providers/splash_providers.dart';
import 'go_router_refresh.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

bool _isPublicAuthRoute(String location) {
  return location == LoginScreen.routePath ||
      location == RegisterScreen.routePath ||
      location == WelcomeScreen.routePath;
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateChangesProvider);
  final profileState = ref.watch(currentYepsterUserProvider);
  final splashFinished = ref.watch(splashFinishedProvider);
  final welcomeFinished = ref.watch(welcomeFinishedProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: SplashScreen.routePath,
    refreshListenable: GoRouterRefreshStream(
      ref.watch(firebaseAuthProvider).authStateChanges(),
    ),
    redirect: (context, state) {
      final location = state.matchedLocation;

      if (!splashFinished) {
        return SplashScreen.routePath;
      }

      if (!welcomeFinished) {
        return WelcomeScreen.routePath;
      }

      if (authState.isLoading) {
        return null;
      }

      final firebaseUser = authState.value;
      if (firebaseUser == null) {
        return _isPublicAuthRoute(location) ? null : LoginScreen.routePath;
      }

      if (profileState.isLoading) {
        return location == OnboardingScreen.routePath ? null : null;
      }

      final profile = profileState.value;
      final needsOnboarding =
          profile == null || profile.profileComplete != true;

      if (needsOnboarding) {
        return location == OnboardingScreen.routePath
            ? null
            : OnboardingScreen.routePath;
      }

      if (_isPublicAuthRoute(location) ||
          location == OnboardingScreen.routePath ||
          location == SplashScreen.routePath) {
        return HomeShellScreen.routePath;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: SplashScreen.routePath,
        name: SplashScreen.routeName,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: WelcomeScreen.routePath,
        name: WelcomeScreen.routeName,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: LoginScreen.routePath,
        name: LoginScreen.routeName,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RegisterScreen.routePath,
        name: RegisterScreen.routeName,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: OnboardingScreen.routePath,
        name: OnboardingScreen.routeName,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: HomeShellScreen.routePath,
        name: HomeShellScreen.routeName,
        builder: (context, state) => const HomeShellScreen(),
      ),
      GoRoute(
        path: ProfileScreen.routePath,
        name: ProfileScreen.routeName,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: FindUserScreen.routePath,
        name: FindUserScreen.routeName,
        builder: (context, state) => const FindUserScreen(),
      ),
      GoRoute(
        path: CreateGroupScreen.routePath,
        name: CreateGroupScreen.routeName,
        builder: (context, state) => const CreateGroupScreen(),
      ),
      GoRoute(
        path: NewChatOptionsScreen.routePath,
        name: NewChatOptionsScreen.routeName,
        builder: (context, state) => const NewChatOptionsScreen(),
      ),
      GoRoute(
        path: '/chat/:id',
        name: ChatScreen.routeName,
        builder: (context, state) {
          final chatId = state.pathParameters['id']!;
          return ChatScreen(chatId: chatId);
        },
      ),
      GoRoute(
        path: '/chat/:id/info',
        name: GroupInfoScreen.routeName,
        builder: (context, state) {
          final chatId = state.pathParameters['id']!;
          return GroupInfoScreen(chatId: chatId);
        },
      ),
    ],
  );
});

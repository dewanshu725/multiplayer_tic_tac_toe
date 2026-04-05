import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tictactoe_client/providers/auth_provider.dart';
import 'package:tictactoe_client/screens/game_screen.dart';
import 'package:tictactoe_client/screens/home_screen.dart';
import 'package:tictactoe_client/screens/leaderboard_screen.dart';
import 'package:tictactoe_client/screens/matchmaking_screen.dart';
import 'package:tictactoe_client/screens/nickname_screen.dart';
import 'package:tictactoe_client/screens/private_match_screen.dart';
import 'package:tictactoe_client/screens/result_screen.dart';
import 'package:tictactoe_client/screens/splash_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final path = state.matchedLocation;

      // Auth-gated routes
      const authRequired = ['/home', '/matchmaking', '/game', '/result', '/leaderboard', '/private'];
      final needsAuth = authRequired.any((r) => path.startsWith(r));

      switch (authState.status) {
        case AuthStatus.initial:
        case AuthStatus.authenticating:
          return path == '/' ? null : '/';
        case AuthStatus.needsUsername:
          return path == '/nickname' ? null : '/nickname';
        case AuthStatus.authenticated:
          if (path == '/' || path == '/nickname') return '/home';
          return null; // Allow navigation to game routes
        case AuthStatus.error:
          if (needsAuth) return '/';
          return path == '/' ? null : '/';
      }
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/nickname',
        builder: (context, state) => const NicknameScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/matchmaking',
        builder: (context, state) {
          final gameMode = state.extra as String? ?? 'classic';
          return MatchmakingScreen(gameMode: gameMode);
        },
      ),
      GoRoute(
        path: '/game',
        builder: (context, state) => const GameScreen(),
      ),
      GoRoute(
        path: '/result',
        builder: (context, state) => const ResultScreen(),
      ),
      GoRoute(
        path: '/leaderboard',
        builder: (context, state) => const LeaderboardScreen(),
      ),
      GoRoute(
        path: '/private',
        builder: (context, state) => const PrivateMatchScreen(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('Page not found: ${state.matchedLocation}')),
    ),
  );
});

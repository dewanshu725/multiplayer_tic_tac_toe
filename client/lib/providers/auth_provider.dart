import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nakama/nakama.dart';
import 'package:tictactoe_client/services/auth_service.dart';

enum AuthStatus { initial, authenticating, authenticated, needsUsername, error }

class AuthState {
  final AuthStatus status;
  final Session? session;
  final String? username;
  final String? error;

  const AuthState({
    this.status = AuthStatus.initial,
    this.session,
    this.username,
    this.error,
  });

  AuthState copyWith({
    AuthStatus? status,
    Session? session,
    String? username,
    String? error,
  }) {
    return AuthState(
      status: status ?? this.status,
      session: session ?? this.session,
      username: username ?? this.username,
      error: error ?? this.error,
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState();

  /// Initialize auth — auto-login if a username is stored locally.
  Future<void> initialize() async {
    state = state.copyWith(status: AuthStatus.authenticating);

    try {
      final storedUsername = await AuthService.instance.getStoredUsername();

      if (storedUsername != null && storedUsername.isNotEmpty) {
        final session = await AuthService.instance.restoreSession() ??
            await AuthService.instance.authenticateWithUsername(storedUsername);

        AuthService.instance.connectSocket();

        state = state.copyWith(
          status: AuthStatus.authenticated,
          session: session,
          username: storedUsername,
        );
      } else {
        state = state.copyWith(status: AuthStatus.needsUsername);
      }
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        error: e.toString(),
      );
    }
  }

  /// Authenticate with a username (works for both new and returning users).
  Future<void> authenticateWithUsername(String username) async {
    state = state.copyWith(status: AuthStatus.authenticating, error: null);

    try {
      final session =
          await AuthService.instance.authenticateWithUsername(username);
      AuthService.instance.connectSocket();

      state = state.copyWith(
        status: AuthStatus.authenticated,
        session: session,
        username: username,
      );
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.needsUsername,
        error: 'Failed to authenticate: $e',
      );
    }
  }

  Future<void> logout() async {
    await AuthService.instance.logout();
    state = const AuthState();
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

import 'package:nakama/nakama.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tictactoe_client/services/nakama_service.dart';

const _tokenKey = 'nakama_token';
const _refreshTokenKey = 'nakama_refresh_token';
const _usernameKey = 'nakama_username';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  Session? _session;

  Session? get session => _session;
  String? get userId => _session?.userId;
  bool get isAuthenticated => _session != null && !_session!.isExpired;

  /// Returns a valid (non-expired) session, re-authenticating with the
  /// stored username. Throws if no username is stored.
  Future<Session> getValidSession() async {
    if (_session != null && !_session!.isExpired) {
      return _session!;
    }

    final username = await getStoredUsername();
    if (username == null || username.isEmpty) {
      throw StateError('No stored username — cannot re-authenticate');
    }
    return authenticateWithUsername(username);
  }

  /// Authenticate using the username as a custom auth identifier.
  /// Creates the account on first use, logs in on subsequent uses.
  Future<Session> authenticateWithUsername(String username) async {
    final client = NakamaService.instance.client;

    // Nakama requires custom IDs to be 6-128 bytes.
    // Prefix to guarantee the minimum even for short usernames.
    final customId = 'ttt_$username';

    _session = await client.authenticateCustom(
      id: customId,
      create: true,
      username: username,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, _session!.token);
    await prefs.setString(_refreshTokenKey, _session!.refreshToken ?? '');
    await prefs.setString(_usernameKey, username);

    return _session!;
  }

  /// Try to restore a previous session from stored tokens.
  Future<Session?> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final refreshToken = prefs.getString(_refreshTokenKey);

    if (token == null || refreshToken == null) return null;

    final restored = Session.restore(
      token: token,
      refreshToken: refreshToken,
    );

    if (restored == null) return null;

    if (!restored.isExpired) {
      _session = restored;
      return _session;
    }

    return null;
  }

  /// Connect the websocket after successful authentication.
  void connectSocket() {
    if (_session == null) throw StateError('Not authenticated');
    NakamaService.instance.connectSocket(
      token: _session!.token,
      onDone: () {
        // Socket closed — could attempt reconnect here
      },
      onError: (error) {
        // Socket error
      },
    );
  }

  /// Get the stored username (if any).
  Future<String?> getStoredUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_usernameKey);
  }

  /// Logout — clear tokens and stored username.
  Future<void> logout() async {
    await NakamaService.instance.disconnectSocket();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_usernameKey);
    _session = null;
  }
}

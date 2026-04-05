import 'dart:convert';

import 'package:nakama/nakama.dart';
import 'package:tictactoe_client/services/auth_service.dart';
import 'package:tictactoe_client/services/nakama_service.dart';
import 'package:tictactoe_client/utils/opcodes.dart';

class MatchService {
  MatchService._();
  static final MatchService instance = MatchService._();

  String? _currentMatchId;

  String? get currentMatchId => _currentMatchId;

  NakamaWebsocketClient get _socket {
    final socket = NakamaService.instance.socket;
    if (socket == null) throw StateError('Socket not connected');
    return socket;
  }

  /// Enter the matchmaker queue.
  Future<MatchmakerTicket> addMatchmaker({
    required String gameMode,
  }) {
    return _socket.addMatchmaker(
      minCount: 2,
      maxCount: 2,
      query: '*',
      stringProperties: {'game_mode': gameMode},
    );
  }

  /// Cancel matchmaking.
  Future<void> removeMatchmaker(String ticket) {
    return _socket.removeMatchmaker(ticket);
  }

  /// Join a match by ID (after matchmaker finds one).
  Future<Match> joinMatch(String matchId, {String? token}) async {
    // MatchJoin uses a protobuf oneof for match_id and token. Passing an
    // empty-string token would overwrite a valid matchId in the oneof,
    // causing the server to reject the join. Pass null instead.
    final sanitizedToken =
        (token != null && token.isNotEmpty) ? token : null;

    final match = await _socket.joinMatch(matchId, token: sanitizedToken);
    _currentMatchId = match.matchId;
    return match;
  }

  /// Leave the current match.
  Future<void> leaveMatch() async {
    if (_currentMatchId != null) {
      await _socket.leaveMatch(_currentMatchId!);
      _currentMatchId = null;
    }
  }

  /// Send a move to the server.
  void sendMove(int position) {
    if (_currentMatchId == null) return;
    final data = utf8.encode(jsonEncode({'position': position}));
    _socket.sendMatchData(
      matchId: _currentMatchId!,
      opCode: OpCode.makeMove,
      data: data,
    );
  }

  /// Stream of incoming match data.
  Stream<MatchData> get onMatchData => _socket.onMatchData;

  /// Stream of match presence events (joins/leaves).
  Stream<MatchPresenceEvent> get onMatchPresence => _socket.onMatchPresence;

  /// Validate that a match exists and is joinable via RPC.
  /// Returns null if valid, or an error message string if not.
  Future<String?> validateMatch(String matchId) async {
    final session = await AuthService.instance.getValidSession();

    final response = await NakamaService.instance.client.rpc(
      session: session,
      id: 'validate_match',
      payload: jsonEncode({'matchId': matchId}),
    );

    if (response == null || response.isEmpty) {
      return 'Could not validate match';
    }

    final json = jsonDecode(response) as Map<String, dynamic>;
    if (json['valid'] == true) return null;
    return json['reason'] as String? ?? 'Invalid match ID';
  }

  /// Create a private match via RPC. Returns the match ID.
  Future<String> createPrivateMatch({String gameMode = 'classic'}) async {
    final session = await AuthService.instance.getValidSession();

    final response = await NakamaService.instance.client.rpc(
      session: session,
      id: 'create_private',
      payload: jsonEncode({'gameMode': gameMode}),
    );

    if (response == null || response.isEmpty) {
      throw Exception('Failed to create private match');
    }

    final json = jsonDecode(response) as Map<String, dynamic>;
    return json['matchId'] as String;
  }

  /// Stream of matchmaker matched events.
  Stream<MatchmakerMatched> get onMatchmakerMatched =>
      _socket.onMatchmakerMatched;
}

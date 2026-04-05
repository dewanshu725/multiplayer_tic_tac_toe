import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nakama/nakama.dart';
import 'package:tictactoe_client/services/match_service.dart';

enum MatchmakingStatus { idle, searching, matched, error }

class MatchmakingState {
  final MatchmakingStatus status;
  final String? matchId;
  final String? token;
  final String? error;
  final String gameMode;

  const MatchmakingState({
    this.status = MatchmakingStatus.idle,
    this.matchId,
    this.token,
    this.error,
    this.gameMode = 'classic',
  });

  MatchmakingState copyWith({
    MatchmakingStatus? status,
    String? matchId,
    String? token,
    String? error,
    String? gameMode,
  }) {
    return MatchmakingState(
      status: status ?? this.status,
      matchId: matchId ?? this.matchId,
      token: token ?? this.token,
      error: error ?? this.error,
      gameMode: gameMode ?? this.gameMode,
    );
  }
}

class MatchmakingNotifier extends Notifier<MatchmakingState> {
  StreamSubscription<MatchmakerMatched>? _matchmakerSub;
  String? _ticket;

  @override
  MatchmakingState build() => const MatchmakingState();

  /// Start searching for an opponent.
  Future<void> startMatchmaking(String gameMode) async {
    state = MatchmakingState(
      status: MatchmakingStatus.searching,
      gameMode: gameMode,
    );

    try {
      // Listen for matchmaker result
      _matchmakerSub?.cancel();
      _matchmakerSub =
          MatchService.instance.onMatchmakerMatched.listen(_onMatched);

      final ticket = await MatchService.instance.addMatchmaker(
        gameMode: gameMode,
      );
      _ticket = ticket.ticket;
    } catch (e) {
      state = state.copyWith(
        status: MatchmakingStatus.error,
        error: e.toString(),
      );
    }
  }

  void _onMatched(MatchmakerMatched matched) {
    // MatchmakerMatched uses a protobuf `oneof` for match_id and token —
    // only one is set, but the Dart protobuf getter returns '' for the
    // unset field. We must convert empty strings to null so the unset
    // field doesn't overwrite the valid one in MatchJoin's oneof.
    final matchId = matched.matchId;
    final token = matched.token;

    state = state.copyWith(
      status: MatchmakingStatus.matched,
      matchId: (matchId != null && matchId.isNotEmpty) ? matchId : null,
      token: (token != null && token.isNotEmpty) ? token : null,
    );
  }

  /// Cancel matchmaking.
  Future<void> cancelMatchmaking() async {
    if (_ticket != null) {
      try {
        await MatchService.instance.removeMatchmaker(_ticket!);
      } catch (_) {
        // Best effort
      }
      _ticket = null;
    }
    _matchmakerSub?.cancel();
    _matchmakerSub = null;
    state = const MatchmakingState();
  }

  /// Reset back to idle (e.g., after navigating to game).
  void reset() {
    _matchmakerSub?.cancel();
    _matchmakerSub = null;
    _ticket = null;
    state = const MatchmakingState();
  }
}

final matchmakingProvider =
    NotifierProvider<MatchmakingNotifier, MatchmakingState>(
  MatchmakingNotifier.new,
);

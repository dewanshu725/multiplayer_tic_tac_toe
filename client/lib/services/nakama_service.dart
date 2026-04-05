import 'package:nakama/nakama.dart';
import 'package:tictactoe_client/config/app_config.dart';

/// Singleton wrapper around Nakama client and socket.
class NakamaService {
  NakamaService._();
  static final NakamaService instance = NakamaService._();

  NakamaBaseClient? _client;
  NakamaWebsocketClient? _socket;

  NakamaBaseClient get client {
    _client ??= getNakamaClient(
      host: AppConfig.nakamaHost,
      ssl: AppConfig.ssl,
      serverKey: AppConfig.serverKey,
      httpPort: AppConfig.httpPort,
      grpcPort: AppConfig.grpcPort,
    );
    return _client!;
  }

  NakamaWebsocketClient? get socket => _socket;

  bool get isSocketConnected => _socket != null;

  void connectSocket({
    required String token,
    void Function()? onDone,
    void Function(dynamic error)? onError,
  }) {
    _socket = NakamaWebsocketClient.init(
      host: AppConfig.nakamaHost,
      port: AppConfig.httpPort,
      ssl: AppConfig.ssl,
      token: token,
      onDone: onDone,
      onError: onError,
    );
  }

  Future<void> disconnectSocket() async {
    await _socket?.close();
    _socket = null;
  }
}

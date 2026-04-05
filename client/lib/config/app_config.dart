import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;

class AppConfig {
  AppConfig._();

  static String get nakamaHost {
    if (kReleaseMode) {
      return 'yourdomain.com'; // TODO: replace with real domain
    }
    // Development
    if (kIsWeb) {
      return '127.0.0.1';
    }
    return '10.0.2.2'; // Android emulator → host machine
  }

  static bool get ssl => kReleaseMode;

  static String get serverKey => 'defaultkey';

  static int get httpPort => kReleaseMode ? 443 : 7350;
  static int get grpcPort => 7349;
}

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

const _deviceIdKey = 'device_id';

/// Generates or retrieves a persistent device ID across platforms.
/// On web: UUID stored in localStorage (via SharedPreferences).
/// On mobile: UUID stored in SharedPreferences.
Future<String> getDeviceId() async {
  final prefs = await SharedPreferences.getInstance();
  final existing = prefs.getString(_deviceIdKey);
  if (existing != null) return existing;

  final newId = const Uuid().v4();
  await prefs.setString(_deviceIdKey, newId);
  return newId;
}

/// Whether we're running on a web platform
bool get isWeb => kIsWeb;

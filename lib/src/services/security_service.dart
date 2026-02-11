import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecurityService {
  static const String _codexTokenKey = 'codex_api_token';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<void> saveCodexToken(String token) {
    return _storage.write(key: _codexTokenKey, value: token);
  }

  Future<String?> readCodexToken() {
    return _storage.read(key: _codexTokenKey);
  }

  Future<void> clearCodexToken() {
    return _storage.delete(key: _codexTokenKey);
  }
}

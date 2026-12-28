import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/key_constants.dart';

class AuthStorageService {
  final FlutterSecureStorage _secureStorage;

  static const String _expiresAtKey = 'access_token_expires_at';
  static const String _sessionIdKey = 'session_id';

  AuthStorageService({FlutterSecureStorage? storage})
      : _secureStorage = storage ?? const FlutterSecureStorage();

  Future<void> storeAuthData({
    required String accessToken,
    required String refreshToken,
    required String userId,
    String? accessTokenExpiresAt,
    String? sessionId,
  }) async {
    await Future.wait([
      _secureStorage.write(key: KeyConstants.accessToken, value: accessToken),
      _secureStorage.write(key: KeyConstants.refreshToken, value: refreshToken),
      _secureStorage.write(key: KeyConstants.userId, value: userId),
      if (accessTokenExpiresAt != null)
        _secureStorage.write(key: _expiresAtKey, value: accessTokenExpiresAt),
      if (sessionId != null)
        _secureStorage.write(key: _sessionIdKey, value: sessionId),
    ]);
  }

  Future<void> storeTokenPair({
    required String accessToken,
    required String refreshToken,
    String? accessTokenExpiresAt,
    String? sessionId,
  }) async {
    await Future.wait([
      _secureStorage.write(key: KeyConstants.accessToken, value: accessToken),
      _secureStorage.write(key: KeyConstants.refreshToken, value: refreshToken),
      if (accessTokenExpiresAt != null)
        _secureStorage.write(key: _expiresAtKey, value: accessTokenExpiresAt),
      if (sessionId != null)
        _secureStorage.write(key: _sessionIdKey, value: sessionId),
    ]);
  }

  Future<void> storeAccessToken({required String accessToken}) async {
    await _secureStorage.write(
      key: KeyConstants.accessToken,
      value: accessToken,
    );
  }

  Future<void> storeRefreshToken({required String refreshToken}) async {
    await _secureStorage.write(
      key: KeyConstants.refreshToken,
      value: refreshToken,
    );
  }

  Future<void> storeUserId(String userId) async {
    await _secureStorage.write(key: KeyConstants.userId, value: userId);
  }

  Future<bool> isAuthenticated() async {
    final accessToken = await getAccessToken();
    final refreshToken = await getRefreshToken();
    return (accessToken != null && accessToken.isNotEmpty) ||
        (refreshToken != null && refreshToken.isNotEmpty);
  }

  Future<String?> getAccessToken() async {
    return _secureStorage.read(key: KeyConstants.accessToken);
  }

  Future<String?> getRefreshToken() async {
    return _secureStorage.read(key: KeyConstants.refreshToken);
  }

  Future<String?> getUserId() async {
    return _secureStorage.read(key: KeyConstants.userId);
  }

  Future<String?> getSessionId() async {
    return _secureStorage.read(key: _sessionIdKey);
  }

  Future<DateTime?> getAccessTokenExpiresAt() async {
    final raw = await _secureStorage.read(key: _expiresAtKey);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<bool> isAccessTokenExpiringSoon({
    Duration threshold = const Duration(seconds: 60),
  }) async {
    final expiresAt = await getAccessTokenExpiresAt();
    if (expiresAt == null) return false;
    return DateTime.now().toUtc().add(threshold).isAfter(expiresAt.toUtc());
  }

  Future<void> clearAuthData() async {
    await Future.wait([
      _secureStorage.delete(key: KeyConstants.accessToken),
      _secureStorage.delete(key: KeyConstants.refreshToken),
      _secureStorage.delete(key: KeyConstants.userId),
      _secureStorage.delete(key: _expiresAtKey),
      _secureStorage.delete(key: _sessionIdKey),
    ]);
  }
}

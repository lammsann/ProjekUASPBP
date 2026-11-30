import 'package:shared_preferences/shared_preferences.dart';

import 'api_config.dart';

/// Persisted auth token and server configuration snapshot.
class SessionData {
  const SessionData({
    this.token,
    this.userId,
    this.username,
    this.mode = ApiMode.localDemo,
    this.baseUrl = ApiConfig.pwsUrl,
  });

  final String? token;
  final int? userId;
  final String? username;
  final ApiMode mode;
  final String baseUrl;

  bool get hasToken => token != null && token!.trim().isNotEmpty;

  ApiConfig get apiConfig => ApiConfig(mode: mode, baseUrl: baseUrl);

  SessionData copyWith({
    String? token,
    bool clearToken = false,
    int? userId,
    bool clearUserId = false,
    String? username,
    bool clearUsername = false,
    ApiMode? mode,
    String? baseUrl,
  }) {
    return SessionData(
      token: clearToken ? null : (token ?? this.token),
      userId: clearUserId ? null : (userId ?? this.userId),
      username: clearUsername ? null : (username ?? this.username),
      mode: mode ?? this.mode,
      baseUrl: baseUrl ?? this.baseUrl,
    );
  }
}

/// Abstract storage for DRF token and server settings.
abstract class SessionStorage {
  Future<SessionData> load();
  Future<void> save(SessionData data);
  Future<void> clearAuth();
}

/// [SharedPreferences]-backed session persistence.
class PrefsSessionStorage implements SessionStorage {
  static const String _keyToken = 'titiklapar.auth_token';
  static const String _keyUserId = 'titiklapar.user_id';
  static const String _keyUsername = 'titiklapar.username';
  static const String _keyMode = 'titiklapar.api_mode';
  static const String _keyBaseUrl = 'titiklapar.base_url';

  @override
  Future<SessionData> load() async {
    final prefs = await SharedPreferences.getInstance();
    return SessionData(
      token: prefs.getString(_keyToken),
      userId: prefs.getInt(_keyUserId),
      username: prefs.getString(_keyUsername),
      mode: ApiMode.fromStorageKey(prefs.getString(_keyMode)),
      baseUrl: prefs.getString(_keyBaseUrl) ?? ApiConfig.pwsUrl,
    );
  }

  @override
  Future<void> save(SessionData data) async {
    final prefs = await SharedPreferences.getInstance();
    if (data.token != null && data.token!.isNotEmpty) {
      await prefs.setString(_keyToken, data.token!);
    } else {
      await prefs.remove(_keyToken);
    }
    if (data.userId != null) {
      await prefs.setInt(_keyUserId, data.userId!);
    } else {
      await prefs.remove(_keyUserId);
    }
    if (data.username != null && data.username!.isNotEmpty) {
      await prefs.setString(_keyUsername, data.username!);
    } else {
      await prefs.remove(_keyUsername);
    }
    await prefs.setString(_keyMode, data.mode.storageKey);
    await prefs.setString(_keyBaseUrl, data.baseUrl);
  }

  @override
  Future<void> clearAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyUsername);
  }
}

/// Pure-Dart in-memory session storage for tests and ephemeral runs.
class MemorySessionStorage implements SessionStorage {
  MemorySessionStorage([SessionData initial = const SessionData()])
      : _data = initial;

  SessionData _data;

  @override
  Future<SessionData> load() async => _data;

  @override
  Future<void> save(SessionData data) async {
    _data = data;
  }

  @override
  Future<void> clearAuth() async {
    _data = _data.copyWith(
      clearToken: true,
      clearUserId: true,
      clearUsername: true,
    );
  }
}

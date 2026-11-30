/// Runtime mode selecting offline-first local parity demo vs live Django DRF.
enum ApiMode {
  localDemo('local_demo', 'Mode Demo Lokal'),
  liveBackend('live_backend', 'Server Backend (DRF)');

  const ApiMode(this.storageKey, this.label);

  final String storageKey;
  final String label;

  static ApiMode fromStorageKey(String? raw) {
    return switch (raw) {
      'live_backend' => ApiMode.liveBackend,
      _ => ApiMode.localDemo,
    };
  }
}

/// Server connection configuration for TitikLapar mobile.
class ApiConfig {
  const ApiConfig({
    this.mode = ApiMode.localDemo,
    this.baseUrl = pwsUrl,
  });

  /// Production Web Services (PWS) deployment URL.
  static const String pwsUrl = 'https://justin-evan-titiklapar.pws.cs.ui.ac.id';

  /// Localhost Django runserver URL (iOS Simulator / macOS / Web).
  static const String localHostUrl = 'http://127.0.0.1:8000';

  /// Android Emulator host loopback alias.
  static const String androidEmulatorUrl = 'http://10.0.2.2:8000';

  // Convenient preset aliases.
  static const String pws = pwsUrl;
  static const String localHost = localHostUrl;
  static const String androidEmulator = androidEmulatorUrl;

  final ApiMode mode;
  final String baseUrl;

  bool get isLocalDemo => mode == ApiMode.localDemo;
  bool get isLiveBackend => mode == ApiMode.liveBackend;

  String get normalizedBaseUrl {
    var trimmed = baseUrl.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed.isEmpty ? pwsUrl : trimmed;
  }

  ApiConfig copyWith({
    ApiMode? mode,
    String? baseUrl,
  }) {
    return ApiConfig(
      mode: mode ?? this.mode,
      baseUrl: baseUrl ?? this.baseUrl,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiConfig &&
            other.mode == mode &&
            other.normalizedBaseUrl == normalizedBaseUrl);
  }

  @override
  int get hashCode => Object.hash(mode, normalizedBaseUrl);
}

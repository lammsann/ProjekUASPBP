import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Structured exception representing DRF API validation, auth, conflict, or network errors.
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.message,
    this.fieldErrors = const <String, List<String>>{},
    this.retryAfterSeconds,
    this.code,
  });

  final int statusCode;
  final String message;
  final Map<String, List<String>> fieldErrors;
  final int? retryAfterSeconds;
  final String? code;

  bool get isUnauthorized => statusCode == 401;
  bool get isConflict => statusCode == 409;
  bool get isRateLimited => statusCode == 429;
  bool get isNetworkError => statusCode == 0;

  @override
  String toString() => message;
}

/// HTTP client wrapper for TitikLapar Django REST Framework endpoints.
///
/// Guarantees `/api/.../` trailing slashes, DRF Token authentication headers,
/// structured error parsing, and transparent DRF pagination traversal.
class TitikApiClient {
  TitikApiClient({
    http.Client? client,
    required this._baseUrlProvider,
    required this._tokenProvider,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String Function() _baseUrlProvider;
  final String? Function() _tokenProvider;
  final Duration timeout;

  Uri buildUri(String path, [Map<String, String>? queryParameters]) {
    var base = _baseUrlProvider().trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }

    var cleanPath = path.trim();
    if (!cleanPath.startsWith('/')) {
      cleanPath = '/$cleanPath';
    }
    if (!cleanPath.startsWith('/api/') && cleanPath != '/api') {
      cleanPath = '/api$cleanPath';
    }
    if (!cleanPath.endsWith('/')) {
      cleanPath = '$cleanPath/';
    }

    final uri = Uri.parse('$base$cleanPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    final filtered = <String, String>{
      for (final entry in queryParameters.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value,
    };
    if (filtered.isEmpty) return uri;
    return uri.replace(queryParameters: filtered);
  }

  Map<String, String> _headers({required bool includeAuth}) {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (includeAuth) {
      final token = _tokenProvider();
      if (token != null && token.trim().isNotEmpty) {
        headers['Authorization'] = 'Token ${token.trim()}';
      }
    }
    return headers;
  }

  Future<dynamic> getJson(
    String path, {
    Map<String, String>? queryParameters,
    bool includeAuth = true,
  }) async {
    final uri = buildUri(path, queryParameters);
    return _send(
      () => _client.get(uri, headers: _headers(includeAuth: includeAuth)),
    );
  }

  Future<dynamic> postJson(
    String path, {
    Map<String, dynamic>? body,
    bool includeAuth = true,
  }) async {
    final uri = buildUri(path);
    return _send(
      () => _client.post(
        uri,
        headers: _headers(includeAuth: includeAuth),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> putJson(
    String path, {
    required Map<String, dynamic> body,
    bool includeAuth = true,
  }) async {
    final uri = buildUri(path);
    return _send(
      () => _client.put(
        uri,
        headers: _headers(includeAuth: includeAuth),
        body: jsonEncode(body),
      ),
    );
  }

  Future<dynamic> patchJson(
    String path, {
    required Map<String, dynamic> body,
    bool includeAuth = true,
  }) async {
    final uri = buildUri(path);
    return _send(
      () => _client.patch(
        uri,
        headers: _headers(includeAuth: includeAuth),
        body: jsonEncode(body),
      ),
    );
  }

  Future<void> deleteJson(
    String path, {
    Map<String, dynamic>? body,
    bool includeAuth = true,
  }) async {
    final uri = buildUri(path);
    await _send(
      () => _client.delete(
        uri,
        headers: _headers(includeAuth: includeAuth),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  /// Fetches all pages from a DRF paginated collection (`{count, next, previous, results}`).
  Future<List<Map<String, dynamic>>> getAllPaginated(
    String path, {
    Map<String, String>? queryParameters,
    bool includeAuth = true,
  }) async {
    final allResults = <Map<String, dynamic>>[];
    Uri? nextUri = buildUri(path, queryParameters);
    var guard = 0;

    while (nextUri != null && guard < 100) {
      guard += 1;
      final currentUri = nextUri;
      final decoded = await _send(
        () => _client.get(
          currentUri,
          headers: _headers(includeAuth: includeAuth),
        ),
      );
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            allResults.add(item);
          } else if (item is Map) {
            allResults.add(Map<String, dynamic>.from(item));
          }
        }
        break;
      }
      if (decoded is Map) {
        final rawResults = decoded['results'];
        if (rawResults is List) {
          for (final item in rawResults) {
            if (item is Map<String, dynamic>) {
              allResults.add(item);
            } else if (item is Map) {
              allResults.add(Map<String, dynamic>.from(item));
            }
          }
        }
        final next = decoded['next']?.toString();
        if (next != null && next.isNotEmpty) {
          final parsedNext = Uri.tryParse(next);
          if (parsedNext != null) {
            if (parsedNext.hasScheme) {
              nextUri = parsedNext;
            } else {
              nextUri = currentUri.resolveUri(parsedNext);
            }
            continue;
          }
        }
      }
      nextUri = null;
    }
    return allResults;
  }

  Future<dynamic> _send(Future<http.Response> Function() requestFn) async {
    try {
      final response = await requestFn().timeout(timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.statusCode == 204 || response.body.trim().isEmpty) {
          return null;
        }
        return jsonDecode(utf8.decode(response.bodyBytes));
      }
      throw _parseError(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        message: 'Waktu koneksi ke server habis. Silakan coba lagi.',
      );
    } on SocketException {
      throw const ApiException(
        statusCode: 0,
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internetmu.',
      );
    } on http.ClientException {
      throw const ApiException(
        statusCode: 0,
        message: 'Gagal menghubungi server. Periksa URL server dan koneksimu.',
      );
    } on FormatException {
      throw const ApiException(
        statusCode: 500,
        message: 'Respons server tidak valid.',
      );
    }
  }

  ApiException _parseError(http.Response response) {
    final status = response.statusCode;
    final retryHeader = response.headers['retry-after'];
    var retryAfter = retryHeader != null ? int.tryParse(retryHeader) : null;

    dynamic decoded;
    final bodyText = utf8.decode(response.bodyBytes).trim();
    if (bodyText.isNotEmpty) {
      try {
        decoded = jsonDecode(bodyText);
      } catch (_) {
        decoded = null;
      }
    }

    final fieldErrors = <String, List<String>>{};
    String? detailMessage;

    if (decoded is Map) {
      if (decoded['detail'] != null) {
        detailMessage = decoded['detail'].toString();
      } else if (decoded['message'] != null) {
        detailMessage = decoded['message'].toString();
      }

      for (final entry in decoded.entries) {
        final key = entry.key.toString();
        if (key == 'detail' || key == 'message' || key == 'create_url') {
          continue;
        }
        final val = entry.value;
        if (val is List) {
          final messages = val.map((e) => e.toString()).toList(growable: false);
          if (messages.isNotEmpty) {
            fieldErrors[key] = messages;
          }
        } else if (val is String && val.trim().isNotEmpty) {
          fieldErrors[key] = <String>[val.trim()];
        }
      }
    } else if (decoded is List && decoded.isNotEmpty) {
      detailMessage = decoded.map((e) => e.toString()).join(' ');
    }

    if (status == 429) {
      if (retryAfter == null && detailMessage != null) {
        final match = RegExp(r'(\d+)\s*(?:second|detik)').firstMatch(detailMessage);
        if (match != null) {
          retryAfter = int.tryParse(match.group(1)!);
        }
      }
      final waitLabel = retryAfter != null ? ' dalam $retryAfter detik' : '';
      return ApiException(
        statusCode: 429,
        message: 'Terlalu banyak permintaan. Coba lagi$waitLabel.',
        fieldErrors: fieldErrors,
        retryAfterSeconds: retryAfter,
      );
    }

    if (detailMessage == null || detailMessage.isEmpty) {
      if (fieldErrors.isNotEmpty) {
        detailMessage = fieldErrors.values.first.first;
      } else {
        detailMessage = switch (status) {
          400 => 'Data yang dikirim tidak valid. Periksa kembali isianmu.',
          401 => 'Sesi login tidak valid atau telah berakhir. Silakan masuk lagi.',
          403 => 'Akses ditolak.',
          404 => 'Data tidak ditemukan atau tidak tersedia.',
          409 => 'Terjadi konflik data pada server.',
          _ when status >= 500 => 'Terjadi gangguan pada server ($status).',
          _ => 'Permintaan gagal ($status).',
        };
      }
    }

    return ApiException(
      statusCode: status,
      message: detailMessage,
      fieldErrors: fieldErrors,
      retryAfterSeconds: retryAfter,
    );
  }
}

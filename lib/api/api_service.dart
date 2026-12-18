import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiService {
  static const Duration defaultTimeout = Duration(seconds: 20);
  static const Duration multipartTimeout = Duration(seconds: 45);
  static final http.Client _sharedClient = http.Client();

  final http.Client _client;
  final Duration timeout;

  ApiService({http.Client? client, this.timeout = defaultTimeout})
    : _client = client ?? _sharedClient;

  static const Map<String, String> _jsonHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  /// Returns an `Authorization: Bearer <token>` header map.
  static Map<String, String> bearerHeaders(String token) => {
    'Authorization': 'Bearer ${token.trim()}',
  };

  Map<String, String> _mergeHeaders(Map<String, String>? extra) {
    if (extra == null || extra.isEmpty) return _jsonHeaders;
    return {..._jsonHeaders, ...extra};
  }

  /// Safely decodes a JSON response body, returning `null` if the body is empty
  /// or is not valid JSON (e.g., an upstream HTML 502/504 error page).
  static dynamic tryDecodeJson(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return null;
    try {
      return jsonDecode(trimmed);
    } on FormatException {
      return null;
    }
  }

  /// Safely decodes a JSON object response, returning `null` for non-Map payloads.
  static Map<String, dynamic>? tryDecodeJsonMap(String body) {
    final decoded = tryDecodeJson(body);
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  /// Returns `true` for HTTP 2xx responses.
  static bool isSuccessStatus(int statusCode) =>
      statusCode >= 200 && statusCode < 300;

  /// Extracts a clean, user-friendly error message from an HTTP response.
  static String extractErrorMessage(
    http.Response response, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    final map = tryDecodeJsonMap(response.body);
    final raw = (map?['message'] ?? map?['error'])?.toString().trim();
    if (raw != null && raw.isNotEmpty) {
      return raw;
    }
    switch (response.statusCode) {
      case 400:
        return 'Invalid request. Please check your input.';
      case 401:
        return 'Your session has expired. Please log in again.';
      case 403:
        return 'You do not have permission to perform this action.';
      case 404:
        return 'Requested resource was not found.';
      case 409:
        return 'This record already exists.';
      case 422:
        return 'Please verify the entered details and try again.';
      case 429:
        return 'Too many requests. Please wait a moment and try again.';
      default:
        if (response.statusCode >= 500) {
          return 'Server is temporarily unavailable. Please try again shortly.';
        }
        return fallback;
    }
  }

  /// Converts a thrown exception into a clean, user-safe message (never raw stack/URLs).
  static String friendlyError(
    Object error, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    if (error is SocketException) {
      return 'No internet connection. Please check your network.';
    }
    if (error is TimeoutException) {
      return 'Request timed out. Please try again.';
    }
    if (error is FormatException) {
      return 'Unexpected response from server. Please try again.';
    }
    final raw = error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    if (raw.contains('SocketException') ||
        raw.contains('Failed host lookup') ||
        raw.contains('No Internet')) {
      return 'No internet connection. Please check your network.';
    }
    if (raw.contains('TimeoutException') || raw.contains('timed out')) {
      return 'Request timed out. Please try again.';
    }
    if (raw.contains('HandshakeException') || raw.contains('TlsException')) {
      return 'Unable to establish a secure connection.';
    }
    if (raw.length <= 140 &&
        !raw.contains('http://') &&
        !raw.contains('https://')) {
      return raw.isNotEmpty ? raw : fallback;
    }
    return fallback;
  }

  Uri _parseUri(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const FormatException('Invalid API URL configuration.');
    }
    return uri;
  }

  // POST request (non-idempotent — never auto-retried)
  Future<http.Response> post(
    String url,
    Map<String, dynamic> data, {
    Map<String, String>? headers,
  }) async {
    try {
      return await _client
          .post(
            _parseUri(url),
            headers: _mergeHeaders(headers),
            body: jsonEncode(data),
          )
          .timeout(timeout);
    } on SocketException {
      throw Exception('No internet connection. Please check your network.');
    } on TimeoutException {
      throw Exception('Request timed out. Please try again.');
    } on FormatException {
      throw Exception('Invalid request or response format.');
    } on http.ClientException {
      throw Exception('Network error. Please check your connection.');
    }
  }

  // GET request (idempotent — up to 1 retry on transient network timeout/socket error)
  Future<http.Response> get(
    String url, {
    int maxRetries = 1,
    Map<String, String>? headers,
  }) async {
    final uri = _parseUri(url);
    final mergedHeaders = _mergeHeaders(headers);
    int attempt = 0;
    while (true) {
      try {
        return await _client.get(uri, headers: mergedHeaders).timeout(timeout);
      } on SocketException {
        if (attempt < maxRetries) {
          attempt++;
          await Future<void>.delayed(const Duration(milliseconds: 400));
          continue;
        }
        throw Exception('No internet connection. Please check your network.');
      } on TimeoutException {
        if (attempt < maxRetries) {
          attempt++;
          await Future<void>.delayed(const Duration(milliseconds: 400));
          continue;
        }
        throw Exception('Request timed out. Please try again.');
      } on FormatException {
        throw Exception('Invalid request or response format.');
      } on http.ClientException {
        throw Exception('Network error. Please check your connection.');
      }
    }
  }

  // PATCH request (non-idempotent — never auto-retried)
  Future<http.Response> patch(
    String url,
    Map<String, dynamic> data, {
    Map<String, String>? headers,
  }) async {
    try {
      return await _client
          .patch(
            _parseUri(url),
            headers: _mergeHeaders(headers),
            body: jsonEncode(data),
          )
          .timeout(timeout);
    } on SocketException {
      throw Exception('No internet connection. Please check your network.');
    } on TimeoutException {
      throw Exception('Request timed out. Please try again.');
    } on FormatException {
      throw Exception('Invalid request or response format.');
    } on http.ClientException {
      throw Exception('Network error. Please check your connection.');
    }
  }

  // PUT request
  Future<http.Response> put(
    String url,
    Map<String, dynamic> data, {
    Map<String, String>? headers,
  }) async {
    try {
      return await _client
          .put(
            _parseUri(url),
            headers: _mergeHeaders(headers),
            body: jsonEncode(data),
          )
          .timeout(timeout);
    } on SocketException {
      throw Exception('No internet connection. Please check your network.');
    } on TimeoutException {
      throw Exception('Request timed out. Please try again.');
    } on FormatException {
      throw Exception('Invalid request or response format.');
    } on http.ClientException {
      throw Exception('Network error. Please check your connection.');
    }
  }

  // DELETE request (omits body when data is null instead of sending literal "null")
  Future<http.Response> delete(
    String url,
    Map<String, dynamic>? data, {
    Map<String, String>? headers,
  }) async {
    try {
      return await _client
          .delete(
            _parseUri(url),
            headers: _mergeHeaders(headers),
            body: data != null ? jsonEncode(data) : null,
          )
          .timeout(timeout);
    } on SocketException {
      throw Exception('No internet connection. Please check your network.');
    } on TimeoutException {
      throw Exception('Request timed out. Please try again.');
    } on FormatException {
      throw Exception('Invalid request or response format.');
    } on http.ClientException {
      throw Exception('Network error. Please check your connection.');
    }
  }

  // Multipart file upload with timeout
  Future<http.Response> postMultipart({
    required String url,
    required Map<String, String> fields,
    required String fileField,
    required String filePath,
    Map<String, String>? headers,
  }) async {
    try {
      final request = http.MultipartRequest('POST', _parseUri(url));
      if (headers != null && headers.isNotEmpty) {
        request.headers.addAll(headers);
      }
      request.fields.addAll(fields);
      request.files.add(await http.MultipartFile.fromPath(fileField, filePath));
      final streamed = await _client.send(request).timeout(multipartTimeout);
      return await http.Response.fromStream(streamed).timeout(multipartTimeout);
    } on SocketException {
      throw Exception('No internet connection. Please check your network.');
    } on TimeoutException {
      throw Exception('Upload timed out. Please try again.');
    } on FormatException {
      throw Exception('Invalid upload URL or response format.');
    } on http.ClientException {
      throw Exception('Network error during upload. Please try again.');
    }
  }
}

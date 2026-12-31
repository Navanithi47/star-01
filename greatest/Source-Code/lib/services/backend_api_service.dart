import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/processing_record.dart';
import '../models/sqlite_models.dart';

/// Typed result returned by [BackendApiService] so callers never crash on
/// offline state, connection failures, or timeouts.
class BackendResponse<T> {
  const BackendResponse({
    required this.ok,
    this.data,
    this.statusCode,
    this.errorMessage,
    this.isOffline = false,
    this.isTimeout = false,
  });

  final bool ok;
  final T? data;
  final int? statusCode;
  final String? errorMessage;
  final bool isOffline;
  final bool isTimeout;
}

/// Resilient HTTP client for the ClutterX Express.js backend.
class BackendApiService {
  BackendApiService({
    required this._client,
    required String baseUrl,
    this.apiKey = '',
    this.timeout = const Duration(seconds: 6),
    this.maxRetries = 2,
    this.retryBaseDelay = const Duration(milliseconds: 250),
  }) : _baseUrl = _normalizeBaseUrl(baseUrl);

  final http.Client _client;
  final String _baseUrl;
  final String apiKey;
  final Duration timeout;
  final int maxRetries;
  final Duration retryBaseDelay;

  static String _normalizeBaseUrl(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse('$_baseUrl/api/v1$path').replace(queryParameters: query);
  }

  Map<String, String> _headers() {
    return <String, String>{
      'content-type': 'application/json',
      if (apiKey.trim().isNotEmpty) 'x-api-key': apiKey.trim(),
    };
  }

  Future<BackendResponse<Map<String, dynamic>>> checkHealth() {
    return _sendJson(
      () => _client.get(_uri('/health'), headers: _headers()),
    );
  }

  Future<BackendResponse<List<Map<String, dynamic>>>> fetchPresets() async {
    final BackendResponse<Map<String, dynamic>> res = await _sendJson(
      () => _client.get(_uri('/presets'), headers: _headers()),
    );
    if (!res.ok || res.data == null) {
      return BackendResponse<List<Map<String, dynamic>>>(
        ok: false,
        statusCode: res.statusCode,
        errorMessage: res.errorMessage,
        isOffline: res.isOffline,
        isTimeout: res.isTimeout,
      );
    }

    final List<dynamic> rawPresets =
        res.data!['presets'] as List<dynamic>? ?? <dynamic>[];
    return BackendResponse<List<Map<String, dynamic>>>(
      ok: true,
      statusCode: res.statusCode,
      data: rawPresets
          .map((dynamic e) => Map<String, dynamic>.from(e as Map))
          .toList(growable: false),
    );
  }

  Future<BackendResponse<Map<String, dynamic>>> upsertMetadata({
    required String deviceId,
    required List<MediaMetadata> items,
  }) {
    final String body = jsonEncode(<String, Object?>{
      'deviceId': deviceId,
      'items': items
          .map(
            (MediaMetadata m) => <String, Object?>{
              'mediaId': m.id,
              'displayName': m.displayName,
              'mediaType': m.mediaType,
              'sizeBytes': m.sizeBytes,
              'checksum': m.checksum,
              'capturedAt': m.capturedAt.toUtc().toIso8601String(),
            },
          )
          .toList(growable: false),
    });

    return _sendJson(
      () => _client.post(_uri('/metadata'), headers: _headers(), body: body),
    );
  }

  Future<BackendResponse<Map<String, dynamic>>> pushSyncRecords({
    required String deviceId,
    required List<ProcessingRecord> records,
  }) {
    final String body = jsonEncode(<String, Object?>{
      'deviceId': deviceId,
      'records': records
          .map(
            (ProcessingRecord r) => <String, Object?>{
              'id': r.id,
              'title': r.title,
              'operationType': r.operationType,
              'originalBytes': r.originalBytes,
              'processedBytes': r.processedBytes,
              'isRecoverable': r.isRecoverable,
              'isRecovered': r.isRecovered,
              'createdAt': r.createdAt.toUtc().toIso8601String(),
              'updatedAt': r.effectiveUpdatedAt.toUtc().toIso8601String(),
            },
          )
          .toList(growable: false),
    });

    return _sendJson(
      () => _client.post(_uri('/sync/push'), headers: _headers(), body: body),
    );
  }

  Future<BackendResponse<Map<String, dynamic>>> pullSyncRecords({
    required String deviceId,
    DateTime? since,
  }) {
    final Map<String, String> query = <String, String>{
      'deviceId': deviceId,
      if (since != null) 'since': since.toUtc().toIso8601String(),
    };
    return _sendJson(
      () => _client.get(_uri('/sync/pull', query), headers: _headers()),
    );
  }

  Future<BackendResponse<Map<String, dynamic>>> _sendJson(
    Future<http.Response> Function() requestFn,
  ) async {
    int attempt = 0;

    while (true) {
      try {
        final http.Response response = await requestFn().timeout(timeout);

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final Map<String, dynamic> parsed = response.body.trim().isEmpty
              ? <String, dynamic>{}
              : Map<String, dynamic>.from(
                  jsonDecode(response.body) as Map<dynamic, dynamic>,
                );
          return BackendResponse<Map<String, dynamic>>(
            ok: true,
            statusCode: response.statusCode,
            data: parsed,
          );
        }

        // Retry transient 5xx server errors; fail fast on 4xx client errors.
        if (response.statusCode >= 500 && attempt < maxRetries) {
          attempt++;
          await Future<void>.delayed(retryBaseDelay * attempt);
          continue;
        }

        return BackendResponse<Map<String, dynamic>>(
          ok: false,
          statusCode: response.statusCode,
          errorMessage: _extractErrorMessage(response),
        );
      } on TimeoutException {
        if (attempt < maxRetries) {
          attempt++;
          await Future<void>.delayed(retryBaseDelay * attempt);
          continue;
        }
        return const BackendResponse<Map<String, dynamic>>(
          ok: false,
          isTimeout: true,
          isOffline: true,
          errorMessage: 'Request timed out. Continuing in local mode.',
        );
      } on http.ClientException catch (e) {
        if (attempt < maxRetries) {
          attempt++;
          await Future<void>.delayed(retryBaseDelay * attempt);
          continue;
        }
        return BackendResponse<Map<String, dynamic>>(
          ok: false,
          isOffline: true,
          errorMessage: 'Connection failed: ${e.message}',
        );
      } catch (e) {
        return BackendResponse<Map<String, dynamic>>(
          ok: false,
          isOffline: true,
          errorMessage: 'Network unavailable: $e',
        );
      }
    }
  }

  String _extractErrorMessage(http.Response response) {
    try {
      final Map<String, dynamic> decoded =
          jsonDecode(response.body) as Map<String, dynamic>;
      final dynamic err = decoded['error'];
      if (err is Map<String, dynamic> && err['message'] is String) {
        return err['message'] as String;
      }
    } catch (_) {
      // Fall back to HTTP status code below.
    }
    return 'Server responded with status ${response.statusCode}.';
  }
}

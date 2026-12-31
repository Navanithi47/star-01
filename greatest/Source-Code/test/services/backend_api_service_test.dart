import 'dart:async';
import 'dart:convert';

import 'package:clutterx/providers/backend_sync_provider.dart';
import 'package:clutterx/services/backend_api_service.dart';
import 'package:clutterx/services/preferences_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('BackendApiService', () {
    test('retries transient 500 errors and succeeds', () async {
      int attempts = 0;
      final MockClient client = MockClient((http.Request request) async {
        attempts++;
        if (attempts < 2) {
          return http.Response('{"error":{"message":"Busy"}}', 500);
        }
        return http.Response(
          jsonEncode(<String, Object?>{'status': 'ok'}),
          200,
        );
      });

      final BackendApiService api = BackendApiService(
        client: client,
        baseUrl: 'https://api.clutterx.app',
        maxRetries: 2,
        retryBaseDelay: const Duration(milliseconds: 5),
      );

      final BackendResponse<Map<String, dynamic>> res = await api.checkHealth();
      expect(res.ok, isTrue);
      expect(attempts, 2);
      expect(res.data?['status'], 'ok');
    });

    test('handles timeouts gracefully without throwing', () async {
      int attempts = 0;
      final MockClient client = MockClient((http.Request request) async {
        attempts++;
        throw TimeoutException('Timed out');
      });

      final BackendApiService api = BackendApiService(
        client: client,
        baseUrl: 'https://api.clutterx.app',
        maxRetries: 1,
        retryBaseDelay: const Duration(milliseconds: 5),
      );

      final BackendResponse<Map<String, dynamic>> res = await api.checkHealth();
      expect(res.ok, isFalse);
      expect(res.isTimeout, isTrue);
      expect(res.isOffline, isTrue);
      expect(attempts, 2);
    });

    test('does not retry 401 unauthorized responses', () async {
      int attempts = 0;
      final MockClient client = MockClient((http.Request request) async {
        attempts++;
        return http.Response(
          jsonEncode(<String, Object?>{
            'error': <String, Object?>{'message': 'Invalid key'},
          }),
          401,
        );
      });

      final BackendApiService api = BackendApiService(
        client: client,
        baseUrl: 'https://api.clutterx.app',
        maxRetries: 2,
        retryBaseDelay: const Duration(milliseconds: 5),
      );

      final BackendResponse<List<Map<String, dynamic>>> res =
          await api.fetchPresets();
      expect(res.ok, isFalse);
      expect(res.statusCode, 401);
      expect(res.errorMessage, 'Invalid key');
      expect(attempts, 1);
    });
  });

  group('BackendSyncNotifier', () {
    test('skips network calls when offline mode is enabled', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      int networkCalls = 0;

      final ProviderContainer container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          httpClientProvider.overrideWithValue(
            MockClient((http.Request request) async {
              networkCalls++;
              return http.Response('{"status":"ok"}', 200);
            }),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(backendSyncProvider.notifier).setOfflineMode(true);
      await container.read(backendSyncProvider.notifier).syncNow();

      expect(networkCalls, 0);
      expect(
        container.read(backendSyncProvider).lastStatusMessage,
        contains('Offline mode'),
      );
    });
  });
}

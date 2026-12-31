import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../models/processing_record.dart';
import '../services/backend_api_service.dart';
import '../services/preferences_service.dart';
import 'device_provider.dart';
import 'processing_provider.dart';

final httpClientProvider = Provider<http.Client>((ref) {
  final http.Client client = http.Client();
  ref.onDispose(client.close);
  return client;
});

class BackendSyncState {
  const BackendSyncState({
    required this.baseUrl,
    required this.offlineMode,
    this.isSyncing = false,
    this.lastStatusMessage = 'Local-first ready',
    this.lastSyncAt,
  });

  final String baseUrl;
  final bool offlineMode;
  final bool isSyncing;
  final String lastStatusMessage;
  final DateTime? lastSyncAt;

  BackendSyncState copyWith({
    String? baseUrl,
    bool? offlineMode,
    bool? isSyncing,
    String? lastStatusMessage,
    DateTime? lastSyncAt,
  }) {
    return BackendSyncState(
      baseUrl: baseUrl ?? this.baseUrl,
      offlineMode: offlineMode ?? this.offlineMode,
      isSyncing: isSyncing ?? this.isSyncing,
      lastStatusMessage: lastStatusMessage ?? this.lastStatusMessage,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    );
  }
}

final backendSyncProvider =
    NotifierProvider<BackendSyncNotifier, BackendSyncState>(
      BackendSyncNotifier.new,
    );

/// Manages configurable backend URL, offline mode, and optional sync.
class BackendSyncNotifier extends Notifier<BackendSyncState> {
  late final SharedPreferences _preferences;

  @override
  BackendSyncState build() {
    _preferences = ref.watch(sharedPreferencesProvider);
    final String savedUrl =
        _preferences.getString(AppConstants.apiBaseUrlStorageKey) ??
        AppConstants.defaultApiBaseUrl;
    final bool offlineMode =
        _preferences.getBool(AppConstants.offlineModeStorageKey) ?? false;

    return BackendSyncState(
      baseUrl: savedUrl,
      offlineMode: offlineMode,
      lastStatusMessage: offlineMode
          ? 'Offline mode enabled (local only)'
          : 'Ready to sync when online',
    );
  }

  Future<void> setBaseUrl(String url) async {
    final String trimmed = url.trim();
    if (trimmed.isEmpty) return;
    await _preferences.setString(AppConstants.apiBaseUrlStorageKey, trimmed);
    state = state.copyWith(baseUrl: trimmed);
  }

  Future<void> setOfflineMode(bool offline) async {
    await _preferences.setBool(AppConstants.offlineModeStorageKey, offline);
    state = state.copyWith(
      offlineMode: offline,
      lastStatusMessage: offline
          ? 'Offline mode enabled (local only)'
          : 'Online sync enabled',
    );
  }

  Future<void> syncNow() async {
    if (state.offlineMode) {
      state = state.copyWith(
        lastStatusMessage: 'Offline mode active — local operations unaffected.',
      );
      return;
    }

    state = state.copyWith(
      isSyncing: true,
      lastStatusMessage: 'Connecting to backend...',
    );

    final BackendApiService api = BackendApiService(
      client: ref.read(httpClientProvider),
      baseUrl: state.baseUrl,
      apiKey: AppConstants.defaultApiKey,
    );

    final BackendResponse<Map<String, dynamic>> health = await api.checkHealth();
    if (!health.ok) {
      state = state.copyWith(
        isSyncing: false,
        lastStatusMessage:
            health.errorMessage ?? 'Backend unreachable; running locally.',
      );
      return;
    }

    final List<ProcessingRecord> records = ref.read(processingHistoryProvider);
    if (records.isNotEmpty) {
      final conditions = ref.read(deviceStatusProvider).conditions;
      final String deviceId =
          '${conditions.manufacturer}-${conditions.model}'
              .replaceAll(' ', '-')
              .toLowerCase();
      final BackendResponse<Map<String, dynamic>> pushRes = await api
          .pushSyncRecords(deviceId: deviceId, records: records);
      if (!pushRes.ok) {
        state = state.copyWith(
          isSyncing: false,
          lastStatusMessage:
              pushRes.errorMessage ?? 'Sync failed; local data preserved.',
        );
        return;
      }
    }

    final DateTime now = DateTime.now();
    state = state.copyWith(
      isSyncing: false,
      lastSyncAt: now,
      lastStatusMessage: records.isEmpty
          ? 'Connected • No new records to sync'
          : 'Synced ${records.length} records',
    );
  }
}

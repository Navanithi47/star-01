import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../models/processing_record.dart';
import '../services/clutter_database_service.dart';
import '../services/preferences_service.dart';

final processingHistoryProvider =
    NotifierProvider<ProcessingHistoryNotifier, List<ProcessingRecord>>(
      ProcessingHistoryNotifier.new,
    );

/// Persists actual media processing and recovery records locally.
class ProcessingHistoryNotifier extends Notifier<List<ProcessingRecord>> {
  late final SharedPreferences _preferences;
  ClutterDatabaseService? _database;

  @override
  List<ProcessingRecord> build() {
    _preferences = ref.watch(sharedPreferencesProvider);
    _database = ref.watch(clutterDatabaseProvider);
    if (_database != null) {
      Future<void>.microtask(_loadFromDatabase);
    }
    return _load();
  }

  Future<void> _loadFromDatabase() async {
    final ClutterDatabaseService? db = _database;
    if (db == null) return;
    final List<ProcessingRecord> dbRecords = await db.getHistoryRecords();
    if (!ref.mounted) return;
    if (dbRecords.isNotEmpty) {
      state = dbRecords;
    }
  }

  List<ProcessingRecord> _load() {
    final String? raw = _preferences.getString(
      AppConstants.processingHistoryStorageKey,
    );
    if (raw == null || raw.trim().isEmpty) return <ProcessingRecord>[];
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map(
            (dynamic entry) =>
                ProcessingRecord.fromJson(entry as Map<String, dynamic>),
          )
          .toList(growable: true);
    } catch (_) {
      return <ProcessingRecord>[];
    }
  }

  Future<void> reloadFromDatabase() async {
    await _loadFromDatabase();
  }

  Future<void> addRecord(ProcessingRecord record) async {
    state = <ProcessingRecord>[record, ...state];
    await _database?.insertHistoryRecord(record);
    await _persist();
  }

  Future<void> markRecovered(String id) async {
    state = <ProcessingRecord>[
      for (final ProcessingRecord r in state)
        if (r.id == id) r.copyWith(isRecovered: true, isRecoverable: false) else r,
    ];
    await _database?.markHistoryRecovered(id);
    await _persist();
  }

  Future<void> purgeRecoverable(String id) async {
    state = <ProcessingRecord>[
      for (final ProcessingRecord r in state)
        if (r.id == id) r.copyWith(isRecoverable: false) else r,
    ];
    await _database?.markHistoryRecovered(id);
    await _persist();
  }

  Future<void> clearHistory() async {
    state = <ProcessingRecord>[];
    await _database?.clearHistory();
    await _persist();
  }

  Future<void> _persist() async {
    final String encoded = jsonEncode(
      state.map((ProcessingRecord r) => r.toJson()).toList(),
    );
    await _preferences.setString(
      AppConstants.processingHistoryStorageKey,
      encoded,
    );
  }
}

final processingStatsProvider = Provider<ProcessingStats>((ref) {
  final List<ProcessingRecord> records = ref.watch(processingHistoryProvider);
  int savedBytes = 0;
  int recoverable = 0;
  for (final ProcessingRecord record in records) {
    savedBytes += record.savedBytes;
    if (record.isRecoverable && !record.isRecovered) {
      recoverable++;
    }
  }
  return ProcessingStats(
    totalProcessed: records.length,
    totalSavedBytes: savedBytes,
    recoverableCount: recoverable,
  );
});

final recoverableRecordsProvider = Provider<List<ProcessingRecord>>((ref) {
  return ref
      .watch(processingHistoryProvider)
      .where((ProcessingRecord r) => r.isRecoverable && !r.isRecovered)
      .toList(growable: false);
});

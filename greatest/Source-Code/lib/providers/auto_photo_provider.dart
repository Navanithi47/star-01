import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../models/app_settings.dart';
import '../models/gallery_media_item.dart';
import '../models/sqlite_models.dart';
import '../services/auto_photo_detector.dart';
import '../services/clutter_database_service.dart';
import '../services/preferences_service.dart';
import 'app_settings_provider.dart';
import 'batch_optimization_provider.dart';
import 'device_provider.dart';

class AutoPhotoMonitorState {
  const AutoPhotoMonitorState({
    required this.enabled,
    this.queuedUris = const <String>{},
    this.lastQueuedName,
  });

  final bool enabled;
  final Set<String> queuedUris;
  final String? lastQueuedName;

  AutoPhotoMonitorState copyWith({
    bool? enabled,
    Set<String>? queuedUris,
    String? lastQueuedName,
  }) {
    return AutoPhotoMonitorState(
      enabled: enabled ?? this.enabled,
      queuedUris: queuedUris ?? this.queuedUris,
      lastQueuedName: lastQueuedName ?? this.lastQueuedName,
    );
  }
}

final autoPhotoMonitorProvider =
    NotifierProvider<AutoPhotoMonitorNotifier, AutoPhotoMonitorState>(
      AutoPhotoMonitorNotifier.new,
    );

/// Watches Android MediaStore for newly added eligible photos and queues them
/// for optimization while ignoring ClutterX outputs and preventing loops.
class AutoPhotoMonitorNotifier extends Notifier<AutoPhotoMonitorState> {
  static const EventChannel _observerChannel = EventChannel(
    'com.clutterx.app/media_observer',
  );

  late final SharedPreferences _preferences;
  StreamSubscription<dynamic>? _subscription;

  @override
  AutoPhotoMonitorState build() {
    _preferences = ref.watch(sharedPreferencesProvider);
    final bool enabled =
        _preferences.getBool(AppConstants.autoDetectPhotosStorageKey) ?? true;
    final bool hasMediaAccess = ref.watch(
      deviceStatusProvider.select((s) => s.permissions.hasAnyMediaAccess),
    );

    ref.onDispose(() {
      _subscription?.cancel();
      _subscription = null;
    });

    if (enabled && hasMediaAccess) {
      Future<void>.microtask(_startListening);
    }

    return AutoPhotoMonitorState(enabled: enabled);
  }

  void _startListening() {
    if (!ref.mounted || _subscription != null) return;
    try {
      _subscription = _observerChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is Map<dynamic, dynamic>) {
            handleDetectedPhoto(GalleryMediaItem.fromMap(event));
          }
        },
        onError: (_) {
          // Ignore platform stream errors on unsupported targets/tests.
        },
      );
    } on MissingPluginException {
      // No-op on non-Android platforms or tests.
    }
  }

  Future<void> setEnabled(bool enabled) async {
    await _preferences.setBool(
      AppConstants.autoDetectPhotosStorageKey,
      enabled,
    );
    state = state.copyWith(enabled: enabled);
    if (!enabled) {
      await _subscription?.cancel();
      _subscription = null;
    } else if (ref.read(deviceStatusProvider).permissions.hasAnyMediaAccess) {
      _startListening();
    }
  }

  Future<bool> handleDetectedPhoto(GalleryMediaItem item) async {
    final AppSettings settings = ref.read(appSettingsProvider);
    if (!state.enabled || !settings.autoNewPhotoOptimization) return false;

    final Set<String> optimizedUris = ref
        .read(batchOptimizationProvider)
        .optimizedUris;
    final Set<String> seen = <String>{
      ...state.queuedUris,
      ...optimizedUris,
    };

    if (!AutoPhotoDetector.isEligibleForAutoQueue(
      item: item,
      seenOrOptimizedUris: seen,
      settings: settings,
    )) {
      return false;
    }

    final Set<String> nextQueued = Set<String>.from(state.queuedUris)
      ..add(item.uri);
    state = state.copyWith(
      queuedUris: nextQueued,
      lastQueuedName: item.displayName,
    );

    final ClutterDatabaseService? db = ref.read(clutterDatabaseProvider);
    if (db != null) {
      final DateTime now = DateTime.now();
      final String mediaKey = 'media_${item.mediaId}';
      await db.upsertMediaWithOriginalRef(
        media: MediaMetadata(
          id: mediaKey,
          uri: item.uri,
          displayName: item.displayName,
          mediaType: item.mediaType,
          mimeType: item.mimeType,
          sizeBytes: item.sizeBytes,
          width: item.width,
          height: item.height,
          capturedAt: item.capturedAt,
          updatedAt: now,
        ),
        originalRef: FileReference(
          id: 'orig_${item.mediaId}',
          mediaId: mediaKey,
          role: 'original',
          filePath: item.uri,
          fileSizeBytes: item.sizeBytes,
          createdAt: now,
        ),
      );
      try {
        final String jobId = const Uuid().v4();
        await db.enqueueJob(
          QueueJob(
            id: jobId,
            mediaId: mediaKey,
            settingId: 'balanced',
            operationType: 'compression',
            status: 'queued',
            createdAt: now,
            updatedAt: now,
          ),
        );
        await ref.read(devicePlatformServiceProvider).enqueueBackgroundCompression(
              jobId: jobId,
              mediaId: item.mediaId,
              uri: item.uri,
              title: item.displayName,
              quality: settings.compressionQuality,
              originalBytes: item.sizeBytes,
              requiresCharging: settings.chargingOnly,
              requiresWifi: settings.wifiOnly,
            );
      } catch (_) {
        // Active queue uniqueness constraint prevents duplicate queued jobs.
      }
    }

    return true;
  }
}

final replaceOriginalsProvider =
    NotifierProvider<ReplaceOriginalsNotifier, bool>(
      ReplaceOriginalsNotifier.new,
    );

/// Explicit opt-in for requesting Android-authorized original replacement.
/// Always defaults to false so originals are never silently removed.
class ReplaceOriginalsNotifier extends Notifier<bool> {
  late final SharedPreferences _preferences;

  @override
  bool build() {
    _preferences = ref.watch(sharedPreferencesProvider);
    return _preferences.getBool(AppConstants.replaceOriginalsStorageKey) ??
        false;
  }

  Future<void> setEnabled(bool enabled) async {
    await _preferences.setBool(
      AppConstants.replaceOriginalsStorageKey,
      enabled,
    );
    state = enabled;
  }
}

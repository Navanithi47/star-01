import 'dart:convert';

/// User-configured privacy, optimization, background, and exclusion settings
/// persisted in SQLite (`user_preferences`) and applied to actual jobs.
class AppSettings {
  const AppSettings({
    this.protectOriginals = true,
    this.smartSpaceSaver = true,
    this.clutterxCameraEnabled = true,
    this.autoNewPhotoOptimization = true,
    this.oldGalleryOptimization = true,
    this.wifiOnly = false,
    this.chargingOnly = false,
    this.compressionQuality = 88,
    this.excludedFolders = const <String>[],
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawFolders =
        json['excludedFolders'] as List<dynamic>? ?? <dynamic>[];
    return AppSettings(
      protectOriginals: json['protectOriginals'] as bool? ?? true,
      smartSpaceSaver: json['smartSpaceSaver'] as bool? ?? true,
      clutterxCameraEnabled: json['clutterxCameraEnabled'] as bool? ?? true,
      autoNewPhotoOptimization:
          json['autoNewPhotoOptimization'] as bool? ?? true,
      oldGalleryOptimization: json['oldGalleryOptimization'] as bool? ?? true,
      wifiOnly: json['wifiOnly'] as bool? ?? false,
      chargingOnly: json['chargingOnly'] as bool? ?? false,
      compressionQuality: ((json['compressionQuality'] as num?)?.toInt() ?? 88)
          .clamp(65, 95),
      excludedFolders: rawFolders
          .map((dynamic e) => e.toString().trim())
          .where((String e) => e.isNotEmpty)
          .toList(growable: false),
    );
  }

  final bool protectOriginals;
  final bool smartSpaceSaver;
  final bool clutterxCameraEnabled;
  final bool autoNewPhotoOptimization;
  final bool oldGalleryOptimization;
  final bool wifiOnly;
  final bool chargingOnly;
  final int compressionQuality;
  final List<String> excludedFolders;

  bool isFolderExcluded({String? bucketName, String? relativePath}) {
    if (excludedFolders.isEmpty) return false;
    final String bucket = (bucketName ?? '').toLowerCase();
    final String path = (relativePath ?? '').toLowerCase();
    for (final String folder in excludedFolders) {
      final String target = folder.toLowerCase();
      if (target.isEmpty) continue;
      if (bucket == target ||
          bucket.contains(target) ||
          path.contains(target)) {
        return true;
      }
    }
    return false;
  }

  AppSettings copyWith({
    bool? protectOriginals,
    bool? smartSpaceSaver,
    bool? clutterxCameraEnabled,
    bool? autoNewPhotoOptimization,
    bool? oldGalleryOptimization,
    bool? wifiOnly,
    bool? chargingOnly,
    int? compressionQuality,
    List<String>? excludedFolders,
  }) {
    return AppSettings(
      protectOriginals: protectOriginals ?? this.protectOriginals,
      smartSpaceSaver: smartSpaceSaver ?? this.smartSpaceSaver,
      clutterxCameraEnabled:
          clutterxCameraEnabled ?? this.clutterxCameraEnabled,
      autoNewPhotoOptimization:
          autoNewPhotoOptimization ?? this.autoNewPhotoOptimization,
      oldGalleryOptimization:
          oldGalleryOptimization ?? this.oldGalleryOptimization,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      chargingOnly: chargingOnly ?? this.chargingOnly,
      compressionQuality: (compressionQuality ?? this.compressionQuality).clamp(
        65,
        95,
      ),
      excludedFolders: excludedFolders ?? this.excludedFolders,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'protectOriginals': protectOriginals,
      'smartSpaceSaver': smartSpaceSaver,
      'clutterxCameraEnabled': clutterxCameraEnabled,
      'autoNewPhotoOptimization': autoNewPhotoOptimization,
      'oldGalleryOptimization': oldGalleryOptimization,
      'wifiOnly': wifiOnly,
      'chargingOnly': chargingOnly,
      'compressionQuality': compressionQuality,
      'excludedFolders': excludedFolders,
    };
  }

  String encode() => jsonEncode(toJson());

  static AppSettings decode(String raw) {
    return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}

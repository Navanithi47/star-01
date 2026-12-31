# ClutterX

ClutterX is a local-first Flutter Android starter for sorting, tracking, and clearing household clutter. It includes a Material 3 interface, bottom navigation, item search and filtering, category summaries, theme persistence, and on-device item storage.

## Android identity

| Setting | Value |
|---|---|
| App display name | `ClutterX` |
| Dart package name | `clutterx` |
| Android application ID | `com.clutterx.app` |
| Android namespace | `com.clutterx.app` |
| MainActivity package | `com.clutterx.app` |
| Version | `1.0.0+1` |

The launcher label is defined in `android/app/src/main/res/values/strings.xml` and referenced by `AndroidManifest.xml`.

## Project structure

```text
Source-Code/
├── android/
│   └── app/
│       ├── build.gradle.kts
│       └── src/main/
│           ├── AndroidManifest.xml
│           ├── kotlin/com/clutterx/app/MainActivity.kt
│           └── res/
│               ├── values/strings.xml
│               └── values-night/styles.xml
├── lib/
│   ├── main.dart                  # App entry point and SharedPreferences init
│   ├── app.dart                   # MaterialApp.router root
│   ├── core/
│   │   ├── constants/             # App and category constants
│   │   └── seed_data.dart         # First-launch sample items
│   ├── models/
│   │   └── clutter_item.dart      # Item model and JSON serialization
│   ├── providers/
│   │   ├── clutter_providers.dart # Item state, filters, and derived data
│   │   └── theme_provider.dart    # Light/dark/system theme state
│   ├── routes/
│   │   └── app_router.dart        # GoRouter and bottom-navigation shell
│   ├── screens/
│   │   ├── add_item/              # Add-item form
│   │   ├── categories/            # Category overview
│   │   ├── dashboard/             # Home dashboard
│   │   ├── home/                  # Navigation shell
│   │   ├── items/                 # Searchable and filterable item list
│   │   └── settings/              # Theme and local-data settings
│   ├── services/
│   │   └── preferences_service.dart
│   ├── theme/
│   │   └── app_theme.dart
│   ├── utils/
│   │   ├── category_icons.dart
│   │   └── formatters.dart
│   └── widgets/
│       ├── clutter_item_card.dart
│       ├── empty_state.dart
│       ├── section_header.dart
│       └── stat_card.dart
├── test/
│   ├── app_flow_test.dart
│   └── models/clutter_item_test.dart
├── analysis_options.yaml
├── pubspec.lock
└── pubspec.yaml
```

## Dependencies

### Runtime dependencies

- `flutter` — Flutter SDK.
- `material_ui` — Material Design widgets for this Flutter SDK version.
- `cupertino_icons` — iOS-style icon assets.
- `flutter_riverpod` — reactive state management and dependency injection.
- `go_router` — declarative routing and stateful bottom-navigation branches.
- `shared_preferences` — local key-value persistence for items and theme mode.
- `uuid` — unique IDs for newly created items.
- `intl` — date and number formatting.

### Development dependencies

- `flutter_test` — Flutter test framework.
- `flutter_lints` — recommended Dart/Flutter lint rules.

## Getting started

From this `Source-Code` directory:

```powershell
flutter pub get
flutter run
```

If `flutter` is not on your PATH on this machine, use:

```powershell
C:\src\flutter\bin\flutter.bat pub get
C:\src\flutter\bin\flutter.bat run
```

To run on Android, start an emulator or connect a device with USB debugging enabled.

## Verification commands

```powershell
flutter analyze
flutter test
```

### Verified results

- `flutter analyze`: **No issues found**.
- `flutter test`: **5 tests passed**.
- `flutter build apk --release`: **succeeded**; `app-release.apk` is about **49.88 MB**.
- APK metadata confirms application label **ClutterX**, package **`com.clutterx.app`**, and launch activity **`com.clutterx.app.MainActivity`**.
- The release artifact was copied to `../apk/ClutterX-1.0.0.apk`.

## Android builds

Debug APK:

```powershell
flutter build apk --debug
```

Release APK:

```powershell
flutter build apk --release
```

The release APK is written to:

```text
build/app/outputs/flutter-apk/app-release.apk
```

The debug APK is written to:

```text
build/app/outputs/flutter-apk/app-debug.apk
```

> **Publishing note:** the generated release build uses Flutter's debug signing configuration because no production keystore was provided. Create a private upload keystore and configure Android release signing before publishing to the Play Store.

## Data persistence

ClutterX is offline-first. Items and the selected theme mode are stored with `SharedPreferences` using these keys:

- `clutterx.items.v1`
- `clutterx.theme_mode.v1`

On first launch, a small set of sample items is displayed. The Settings screen can restore those samples or clear all locally stored items.

## Previous project backup

The previous `rainwater_calculator` project that occupied this folder was moved to a timestamped directory under:

```text
greatest/backups/
```

It was not deleted.

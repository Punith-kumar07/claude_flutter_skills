# Flutter Packages & Ecosystem

## Table of Contents
1. [Essential Packages by Category](#essential-packages-by-category)
2. [Package Evaluation Criteria](#package-evaluation-criteria)
3. [Dependency Management](#dependency-management)
4. [Creating Flutter Packages](#creating-flutter-packages)
5. [Creating Flutter Plugins (Native Code)](#creating-flutter-plugins-native-code)
6. [Monorepo with Melos](#monorepo-with-melos)

---

## Essential Packages by Category

### State Management

| Package | Version | Purpose |
|---------|---------|---------|
| `flutter_riverpod` | ^2.5.1 | Reactive state management |
| `riverpod_annotation` | ^2.3.5 | Code generation for Riverpod |
| `riverpod_generator` | ^2.4.3 | Generator for riverpod_annotation |
| `flutter_bloc` | ^8.1.5 | BLoC pattern |
| `equatable` | ^2.0.5 | Value equality (with BLoC) |

### Navigation

| Package | Purpose |
|---------|---------|
| `go_router` ^13.2.0 | Declarative routing, deep links |

### Networking

| Package | Purpose |
|---------|---------|
| `dio` ^5.4.3 | HTTP client with interceptors |
| `retrofit` ^4.1.0 | Type-safe REST client (code gen) |
| `graphql_flutter` ^5.1.2 | GraphQL client |
| `web_socket_channel` ^3.0.1 | WebSocket |
| `connectivity_plus` ^5.0.2 | Network connectivity |

### Serialization

| Package | Purpose |
|---------|---------|
| `json_annotation` ^4.9.0 | JSON serialization annotations |
| `json_serializable` ^6.8.0 | JSON code generator |
| `freezed` ^2.5.2 | Immutable models + sealed unions |
| `freezed_annotation` ^2.4.1 | Freezed annotations |

### Local Storage

| Package | Purpose |
|---------|---------|
| `hive_flutter` ^1.1.0 | Fast NoSQL object store |
| `drift` ^2.18.0 | Type-safe SQLite ORM |
| `shared_preferences` ^2.2.3 | Simple key-value |
| `flutter_secure_storage` ^9.0.0 | Encrypted storage |
| `path_provider` ^2.1.3 | Access device directories |
| `sqflite` ^2.3.3 | Raw SQLite (use Drift instead) |

### Firebase

| Package | Purpose |
|---------|---------|
| `firebase_core` ^2.30.1 | Firebase initialization |
| `firebase_auth` ^4.19.4 | Authentication |
| `cloud_firestore` ^4.17.2 | NoSQL database |
| `firebase_storage` ^11.7.4 | File storage |
| `firebase_messaging` ^14.9.2 | Push notifications |
| `firebase_analytics` ^10.10.2 | Analytics |
| `firebase_crashlytics` ^3.5.2 | Crash reporting |
| `firebase_remote_config` ^4.4.2 | Feature flags |

### UI & Design

| Package | Purpose |
|---------|---------|
| `cached_network_image` ^3.3.1 | Cached image loading |
| `shimmer` ^3.0.0 | Loading skeleton effect |
| `lottie` ^3.1.2 | Lottie animations |
| `rive` ^0.13.5 | Rive animations |
| `flutter_svg` ^2.0.10+1 | SVG rendering |
| `photo_view` ^0.14.0 | Zoomable images |
| `pinch_zoom` ^1.0.0 | Pinch-to-zoom |
| `flutter_staggered_grid_view` ^0.7.0 | Masonry grid layouts |
| `infinite_scroll_pagination` ^4.0.0 | Paginated infinite scroll |

### Platform & Device

| Package | Purpose |
|---------|---------|
| `permission_handler` ^11.3.0 | Runtime permissions |
| `image_picker` ^1.1.2 | Camera / gallery |
| `image_cropper` ^5.0.1 | Image cropping |
| `geolocator` ^11.0.0 | GPS location |
| `google_maps_flutter` ^2.9.0 | Google Maps |
| `flutter_map` ^7.0.2 | OpenStreetMap (no API key) |
| `camera` ^0.10.6 | Camera control |
| `local_auth` ^2.3.0 | Biometric auth |
| `flutter_local_notifications` ^17.2.2 | Local notifications |
| `share_plus` ^9.0.0 | Share content |
| `url_launcher` ^6.3.0 | Open URLs |

### Auth & Social

| Package | Purpose |
|---------|---------|
| `google_sign_in` ^6.2.1 | Google OAuth |
| `sign_in_with_apple` ^6.1.0 | Apple Sign In |
| `flutter_facebook_auth` ^7.0.1 | Facebook Login |

### Forms & Validation

| Package | Purpose |
|---------|---------|
| `reactive_forms` ^17.0.1 | Reactive forms |
| `formz` ^0.7.0 | Form state management |
| `mask_text_input_formatter` ^2.9.0 | Input masking |

### Utilities

| Package | Purpose |
|---------|---------|
| `intl` ^0.19.0 | i18n, date/number formatting |
| `logger` ^2.3.0 | Logging |
| `package_info_plus` ^8.1.0 | App version info |
| `device_info_plus` ^10.1.0 | Device info |
| `uuid` ^4.4.0 | UUID generation |
| `collection` ^1.18.0 | Collection utilities |
| `path` ^1.9.0 | Path manipulation |
| `crypto` ^3.0.3 | Hash functions |

### Code Generation Tools

| Package (dev) | Purpose |
|---------|---------|
| `build_runner` ^2.4.9 | Code generation runner |
| `riverpod_generator` ^2.4.3 | Riverpod code gen |
| `json_serializable` ^6.8.0 | JSON models |
| `freezed` ^2.5.2 | Immutable models |
| `retrofit_generator` ^8.1.0 | Retrofit API client |
| `hive_generator` ^2.0.1 | Hive type adapters |
| `drift_dev` ^2.18.0 | Drift migrations/queries |

### Testing

| Package (dev) | Purpose |
|---------|---------|
| `mockito` ^5.4.4 | Mocking |
| `bloc_test` ^9.1.7 | BLoC testing |
| `network_image_mock` ^2.1.1 | Mock network images |
| `patrol` ^3.6.0 | Integration + native testing |

---

## Package Evaluation Criteria

Before adding a package, evaluate:

1. **Pub score** — aim for 130+ (passing pub points)
2. **Null safety** — must be null-safe (Dart 2.12+)
3. **Platform support** — check iOS/Android/Web/Desktop columns on pub.dev
4. **Maintenance** — last published < 6 months ago for non-stable APIs
5. **Flutter Favorites** — prefer packages with Flutter Favorite badge
6. **Dart SDK constraint** — compatible with your project's SDK range
7. **Dependency weight** — check what it brings in transitively

```bash
# Check package info before adding
flutter pub add some_package --dry-run

# Check outdated packages
flutter pub outdated

# Upgrade packages (within constraints)
flutter pub upgrade

# Upgrade with breaking changes
flutter pub upgrade --major-versions
```

---

## Dependency Management

### Version Constraints

```yaml
dependencies:
  # Caret — compatible with (no major version bumps)
  flutter_riverpod: ^2.5.1   # >= 2.5.1 < 3.0.0

  # Tilde — patch updates only
  dio: ~5.4.3               # >= 5.4.3 < 5.5.0

  # Exact version — avoid unless critical
  some_package: 1.0.0

  # Range
  other_package: ">=1.0.0 <2.0.0"

  # Git dependency (avoid in production)
  my_fork:
    git:
      url: https://github.com/me/fork.git
      ref: fix-branch
```

### Dependency Override (for conflicts)

```yaml
dependency_overrides:
  some_conflicting_package: ^2.0.0  # Forces all dependents to use this version
```

### Override for Local Development

```yaml
dependency_overrides:
  my_local_package:
    path: ../my_local_package
```

---

## Creating Flutter Packages

Use for shared UI widgets, utilities, or business logic reused across projects.

```bash
flutter create --template=package my_ui_components
```

### Package Structure

```
my_ui_components/
├── lib/
│   ├── my_ui_components.dart     # Main export file
│   └── src/
│       ├── widgets/
│       │   ├── app_button.dart
│       │   └── app_text_field.dart
│       └── theme/
│           └── app_theme.dart
├── test/
│   └── widget_test.dart
├── pubspec.yaml
└── README.md
```

### Barrel Export File

```dart
// lib/my_ui_components.dart
library my_ui_components;

export 'src/widgets/app_button.dart';
export 'src/widgets/app_text_field.dart';
export 'src/theme/app_theme.dart';
```

### Package pubspec.yaml

```yaml
name: my_ui_components
description: Shared UI components for My App
version: 1.0.0
homepage: https://github.com/example/my_ui_components

environment:
  sdk: '>=3.0.0 <4.0.0'
  flutter: '>=3.10.0'

dependencies:
  flutter:
    sdk: flutter

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^3.0.0
```

---

## Creating Flutter Plugins (Native Code)

Use for wrapping native Android/iOS APIs.

```bash
flutter create --template=plugin \
  --platforms=android,ios \
  --org=com.example \
  my_native_plugin
```

### Plugin Structure

```
my_native_plugin/
├── lib/
│   ├── my_native_plugin.dart          # Dart API
│   └── my_native_plugin_platform_interface.dart
├── android/
│   └── src/main/kotlin/
│       └── MyNativePlugin.kt          # Android implementation
├── ios/
│   └── Classes/
│       └── MyNativePlugin.swift       # iOS implementation
├── test/
│   └── my_native_plugin_test.dart
└── pubspec.yaml
```

### Dart API

```dart
// lib/my_native_plugin.dart
import 'package:flutter/services.dart';

class MyNativePlugin {
  static const _channel = MethodChannel('my_native_plugin');

  static Future<String> getNativeString() async {
    return await _channel.invokeMethod<String>('getNativeString') ?? '';
  }

  static Stream<double> get sensorStream {
    const eventChannel = EventChannel('my_native_plugin/events');
    return eventChannel.receiveBroadcastStream().map((e) => e as double);
  }
}
```

### Federated Plugin Structure (recommended for multi-platform)

```
my_plugin/
├── my_plugin/             # App-facing package
├── my_plugin_platform_interface/  # Platform interface
├── my_plugin_android/     # Android implementation
├── my_plugin_ios/         # iOS implementation
└── my_plugin_web/         # Web implementation
```

---

## Monorepo with Melos

For large projects with multiple packages.

```bash
dart pub global activate melos
```

```yaml
# melos.yaml
name: my_app_mono
packages:
  - apps/*
  - packages/*
  - features/*

scripts:
  test:
    run: flutter test
    exec:
      concurrency: 4

  analyze:
    run: flutter analyze
    exec:
      concurrency: 4

  gen:
    run: flutter pub run build_runner build --delete-conflicting-outputs
    exec:
      concurrency: 1   # Sequential to avoid conflicts

  get:
    run: flutter pub get
    exec:
      concurrency: 6

command:
  version:
    # Automatically version packages based on conventional commits
    workspaceChangelog: true
```

```bash
# Bootstrap all packages
melos bootstrap

# Run tests in all packages
melos run test

# Run analysis in all packages
melos run analyze

# Publish packages
melos publish
```

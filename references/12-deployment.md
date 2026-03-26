# Flutter Build, Flavors & Deployment

## Table of Contents
1. [Build Modes](#build-modes)
2. [Build Flavors (Dev/Staging/Prod)](#build-flavors-devstaging-prod)
3. [Android Release Build](#android-release-build)
4. [iOS Release Build](#ios-release-build)
5. [CI/CD with GitHub Actions](#cicd-with-github-actions)
6. [Fastlane Automation](#fastlane-automation)
7. [Web Deployment](#web-deployment)
8. [App Versioning](#app-versioning)
9. [Code Push / OTA Updates](#code-push--ota-updates)

---

## Build Modes

| Mode | Use | Command |
|------|-----|---------|
| **Debug** | Development, hot reload | `flutter run` |
| **Profile** | Performance profiling | `flutter run --profile` |
| **Release** | App Store / Play Store | `flutter run --release` |

```bash
# Build APK
flutter build apk --release
flutter build apk --debug

# Build iOS
flutter build ios --release
flutter build ios --debug

# Build Web
flutter build web --release

# Build macOS
flutter build macos --release
```

---

## Build Flavors (Dev/Staging/Prod)

Flavors allow separate app icons, bundle IDs, API endpoints, and Firebase projects per environment.

### Flutter Entry Points

```dart
// lib/main_dev.dart
void main() {
  runApp(const ProviderScope(
    overrides: [envConfigProvider.overrideWithValue(DevConfig())],
    child: MyApp(),
  ));
}

// lib/main_staging.dart
void main() {
  runApp(const ProviderScope(
    overrides: [envConfigProvider.overrideWithValue(StagingConfig())],
    child: MyApp(),
  ));
}

// lib/main_prod.dart
void main() {
  runApp(const ProviderScope(
    overrides: [envConfigProvider.overrideWithValue(ProdConfig())],
    child: MyApp(),
  ));
}

// core/config/env_config.dart
abstract class EnvConfig {
  String get apiBaseUrl;
  String get appName;
  bool get isProduction;
}

class DevConfig implements EnvConfig {
  @override String get apiBaseUrl => 'https://api.dev.example.com';
  @override String get appName => 'MyApp Dev';
  @override bool get isProduction => false;
}

class ProdConfig implements EnvConfig {
  @override String get apiBaseUrl => 'https://api.example.com';
  @override String get appName => 'MyApp';
  @override bool get isProduction => true;
}
```

### Android Flavor Configuration

```groovy
// android/app/build.gradle
android {
    flavorDimensions "environment"

    productFlavors {
        dev {
            dimension "environment"
            applicationIdSuffix ".dev"
            versionNameSuffix "-dev"
            resValue "string", "app_name", "MyApp Dev"
        }
        staging {
            dimension "environment"
            applicationIdSuffix ".staging"
            versionNameSuffix "-staging"
            resValue "string", "app_name", "MyApp Staging"
        }
        prod {
            dimension "environment"
            resValue "string", "app_name", "MyApp"
        }
    }
}
```

### iOS Flavor Configuration

iOS uses Schemes + Configurations. Set up via Xcode:
1. Duplicate `Debug` and `Release` configurations for each flavor
2. Create Schemes: `dev`, `staging`, `prod`
3. Set `FLUTTER_TARGET` build setting per scheme

### Run & Build with Flavors

```bash
# Run
flutter run --flavor dev -t lib/main_dev.dart
flutter run --flavor staging -t lib/main_staging.dart
flutter run --flavor prod -t lib/main_prod.dart

# Build
flutter build apk --flavor prod -t lib/main_prod.dart --release
flutter build appbundle --flavor prod -t lib/main_prod.dart --release
flutter build ios --flavor prod -t lib/main_prod.dart --release
```

---

## Android Release Build

### 1. Create Keystore

```bash
keytool -genkey -v -keystore ~/keys/my-app.keystore \
  -alias my-app -keyalg RSA -keysize 2048 -validity 10000
```

### 2. Configure Signing

```properties
# android/key.properties (GITIGNORED — never commit!)
storePassword=<store_password>
keyPassword=<key_password>
keyAlias=my-app
storeFile=/Users/you/keys/my-app.keystore
```

```groovy
// android/app/build.gradle
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
            storePassword keystoreProperties['storePassword']
        }
    }
    buildTypes {
        release {
            signingConfig signingConfigs.release
            minifyEnabled true      // ProGuard/R8
            shrinkResources true    // Remove unused resources
            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'
        }
    }
}
```

### 3. Build & Upload

```bash
# Build App Bundle for Play Store
flutter build appbundle --flavor prod -t lib/main_prod.dart --release

# Output: build/app/outputs/bundle/prodRelease/app-prod-release.aab

# Upload via command line (requires Google Play API credentials)
bundletool validate --bundle=app-prod-release.aab
```

### ProGuard Rules

```
# android/app/proguard-rules.pro
-keep class io.flutter.** { *; }
-keep class com.google.firebase.** { *; }
# Keep your model classes from obfuscation
-keep class com.example.myapp.data.models.** { *; }
```

---

## iOS Release Build

### 1. Xcode Setup

- Open `ios/Runner.xcworkspace` in Xcode
- Set Team in **Signing & Capabilities**
- Set Bundle Identifier per flavor

### 2. App Store Connect Setup

- Create App ID in developer.apple.com
- Create App in App Store Connect
- Create Distribution Certificate + Provisioning Profile

### 3. Build & Export

```bash
# Build IPA for App Store
flutter build ipa --flavor prod -t lib/main_prod.dart --release

# Output: build/ios/ipa/MyApp.ipa
```

### 4. Upload with Transporter or xcrun

```bash
xcrun altool --upload-app -f build/ios/ipa/MyApp.ipa \
  -u "apple@email.com" -p "@keychain:AC_PASSWORD"
```

---

## CI/CD with GitHub Actions

### Full Pipeline

```yaml
# .github/workflows/release.yml
name: Release

on:
  push:
    tags:
      - 'v*'

env:
  FLUTTER_VERSION: '3.22.x'

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: ${{ env.FLUTTER_VERSION }}
          channel: stable
          cache: true
      - run: flutter pub get
      - run: flutter pub run build_runner build --delete-conflicting-outputs
      - run: flutter analyze
      - run: flutter test --coverage

  build-android:
    needs: test
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          java-version: '17'
          distribution: 'temurin'
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: ${{ env.FLUTTER_VERSION }}
          channel: stable
          cache: true

      # Decode keystore from secret
      - name: Decode keystore
        run: |
          echo "${{ secrets.KEYSTORE_BASE64 }}" | base64 --decode > android/app/my-app.keystore

      - name: Create key.properties
        run: |
          cat > android/key.properties << EOF
          storePassword=${{ secrets.KEYSTORE_STORE_PASSWORD }}
          keyPassword=${{ secrets.KEYSTORE_KEY_PASSWORD }}
          keyAlias=${{ secrets.KEYSTORE_KEY_ALIAS }}
          storeFile=my-app.keystore
          EOF

      - run: flutter pub get
      - run: flutter pub run build_runner build --delete-conflicting-outputs
      - name: Build App Bundle
        run: flutter build appbundle --flavor prod -t lib/main_prod.dart --release

      - name: Upload to Play Store
        uses: r0adkll/upload-google-play@v1
        with:
          serviceAccountJsonPlainText: ${{ secrets.PLAY_STORE_JSON_KEY }}
          packageName: com.example.myapp
          releaseFiles: build/app/outputs/bundle/prodRelease/app-prod-release.aab
          track: internal

  build-ios:
    needs: test
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: ${{ env.FLUTTER_VERSION }}
          channel: stable
          cache: true
      - uses: maxim-lobanov/setup-xcode@v1
        with:
          xcode-version: latest-stable

      # Install signing cert & provisioning profile
      - name: Install the Apple certificate and provisioning profile
        env:
          BUILD_CERTIFICATE_BASE64: ${{ secrets.BUILD_CERTIFICATE_BASE64 }}
          P12_PASSWORD: ${{ secrets.P12_PASSWORD }}
          BUILD_PROVISION_PROFILE_BASE64: ${{ secrets.BUILD_PROVISION_PROFILE_BASE64 }}
        run: |
          CERTIFICATE_PATH=$RUNNER_TEMP/build_certificate.p12
          PP_PATH=$RUNNER_TEMP/build_pp.mobileprovision
          KEYCHAIN_PATH=$RUNNER_TEMP/app-signing.keychain-db

          echo -n "$BUILD_CERTIFICATE_BASE64" | base64 --decode -o $CERTIFICATE_PATH
          echo -n "$BUILD_PROVISION_PROFILE_BASE64" | base64 --decode -o $PP_PATH

          security create-keychain -p "$KEYCHAIN_PASSWORD" $KEYCHAIN_PATH
          security set-keychain-settings -lut 21600 $KEYCHAIN_PATH
          security unlock-keychain -p "$KEYCHAIN_PASSWORD" $KEYCHAIN_PATH
          security import $CERTIFICATE_PATH -P "$P12_PASSWORD" -A -t cert -f pkcs12 -k $KEYCHAIN_PATH
          security list-keychain -d user -s $KEYCHAIN_PATH

          mkdir -p ~/Library/MobileDevice/Provisioning\ Profiles
          cp $PP_PATH ~/Library/MobileDevice/Provisioning\ Profiles

      - run: flutter pub get
      - run: flutter pub run build_runner build --delete-conflicting-outputs
      - name: Build IPA
        run: flutter build ipa --flavor prod -t lib/main_prod.dart --release

      - name: Upload to TestFlight
        uses: apple-actions/upload-testflight-build@v1
        with:
          app-path: build/ios/ipa/MyApp.ipa
          issuer-id: ${{ secrets.APPSTORE_ISSUER_ID }}
          api-key-id: ${{ secrets.APPSTORE_API_KEY_ID }}
          api-private-key: ${{ secrets.APPSTORE_API_PRIVATE_KEY }}
```

---

## Fastlane Automation

```ruby
# fastlane/Fastfile
default_platform(:ios)

platform :android do
  desc "Deploy to Play Store internal track"
  lane :internal do
    gradle(
      task: "bundle",
      flavor: "prod",
      build_type: "Release",
      project_dir: "android/"
    )
    upload_to_play_store(
      track: "internal",
      aab: "build/app/outputs/bundle/prodRelease/app-prod-release.aab"
    )
  end
end

platform :ios do
  desc "Deploy to TestFlight"
  lane :beta do
    build_app(
      workspace: "ios/Runner.xcworkspace",
      scheme: "prod",
      export_method: "app-store"
    )
    upload_to_testflight
  end
end
```

---

## Web Deployment

```bash
# Build for web
flutter build web --release --web-renderer canvaskit

# Deploy to Firebase Hosting
firebase deploy --only hosting

# Deploy to Vercel
vercel build/web

# Deploy to GitHub Pages
# Copy build/web contents to gh-pages branch
```

### Web Performance Flags

```bash
# CanvasKit renderer — better fidelity, larger size (~4MB)
flutter build web --web-renderer canvaskit

# HTML renderer — smaller size, less fidelity
flutter build web --web-renderer html

# Auto — CanvasKit for desktop, HTML for mobile
flutter build web --web-renderer auto

# PWA support (enabled by default)
# Edit web/manifest.json for PWA config
```

---

## App Versioning

```yaml
# pubspec.yaml
version: 1.2.3+45
#        ^major.minor.patch+build_number
```

```bash
# Bump version in CI
NEW_VERSION="1.2.4+46"
flutter pub run pubspec_manager set version $NEW_VERSION
# or manually update pubspec.yaml
```

### Semantic Versioning Guide

| Change | Version Bump |
|--------|-------------|
| Bug fix | Patch (1.0.x) |
| New feature | Minor (1.x.0) |
| Breaking change | Major (x.0.0) |
| CI/CD build | Build number only (+x) |

---

## Code Push / OTA Updates

**Shorebird** — Dart-level code push for Flutter (no full store release).

```bash
# Install Shorebird
curl --proto '=https' --tlsv1.2 https://raw.githubusercontent.com/shorebirdtech/install/main/install.sh -sSf | bash

# Initialize in project
shorebird init

# Release (uploads to Shorebird + uploads to store)
shorebird release android
shorebird release ios

# Patch (OTA update — no store review)
shorebird patch android
shorebird patch ios
```

**Limitations**: Can only patch Dart code, not native code or assets. Cannot update pubspec.yaml plugins.

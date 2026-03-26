# Flutter Project Architecture

## Table of Contents
1. [Directory Structure](#directory-structure)
2. [Feature-First Clean Architecture](#feature-first-clean-architecture)
3. [Layer Responsibilities](#layer-responsibilities)
4. [Dependency Injection with Riverpod](#dependency-injection-with-riverpod)
5. [Code Generation Setup](#code-generation-setup)
6. [Linting & Analysis Options](#linting--analysis-options)
7. [Environment Configuration](#environment-configuration)

---

## Directory Structure

Use **feature-first** organization. Every feature is self-contained with its own data/domain/presentation layers.

```
lib/
├── main.dart                     # Entry point, ProviderScope, app bootstrap
├── app.dart                      # MaterialApp / CupertinoApp + GoRouter setup
├── core/
│   ├── constants/
│   │   ├── app_constants.dart    # Timeouts, pagination limits, etc.
│   │   └── app_strings.dart      # Non-localized strings (keys)
│   ├── errors/
│   │   ├── exceptions.dart       # Custom exception classes
│   │   └── failures.dart         # Failure sealed classes
│   ├── extensions/
│   │   ├── context_extension.dart
│   │   ├── string_extension.dart
│   │   └── datetime_extension.dart
│   ├── network/
│   │   ├── dio_client.dart       # Dio singleton + interceptors
│   │   └── api_endpoints.dart    # All endpoint constants
│   ├── router/
│   │   ├── app_router.dart       # GoRouter configuration
│   │   └── route_names.dart      # Named route constants
│   ├── theme/
│   │   ├── app_theme.dart        # ThemeData light/dark
│   │   ├── app_colors.dart       # Color palette
│   │   └── app_text_styles.dart  # Text style definitions
│   └── utils/
│       ├── logger.dart           # Logging utility
│       └── validators.dart       # Form validators
│
├── features/
│   ├── auth/
│   │   ├── data/
│   │   │   ├── datasources/
│   │   │   │   ├── auth_remote_datasource.dart
│   │   │   │   └── auth_local_datasource.dart
│   │   │   ├── models/
│   │   │   │   └── user_model.dart       # JSON-serializable, extends entity
│   │   │   └── repositories/
│   │   │       └── auth_repository_impl.dart
│   │   ├── domain/
│   │   │   ├── entities/
│   │   │   │   └── user.dart             # Pure Dart entity, no framework deps
│   │   │   ├── repositories/
│   │   │   │   └── auth_repository.dart  # Abstract interface
│   │   │   └── usecases/
│   │   │       ├── sign_in_usecase.dart
│   │   │       └── sign_out_usecase.dart
│   │   └── presentation/
│   │       ├── providers/
│   │       │   └── auth_provider.dart    # Riverpod providers
│   │       ├── screens/
│   │       │   ├── login_screen.dart
│   │       │   └── register_screen.dart
│   │       └── widgets/
│   │           └── login_form.dart
│   │
│   ├── home/
│   │   └── ... (same structure)
│   └── profile/
│       └── ... (same structure)
│
├── shared/
│   ├── widgets/
│   │   ├── app_button.dart
│   │   ├── app_text_field.dart
│   │   ├── loading_overlay.dart
│   │   └── error_widget.dart
│   └── providers/
│       └── shared_providers.dart
│
test/
├── features/
│   └── auth/
│       ├── data/
│       ├── domain/
│       └── presentation/
integration_test/
└── app_test.dart
```

---

## Feature-First Clean Architecture

### The Three Layers

```
Presentation  →  Domain  ←  Data
(UI + state)     (business)   (API + storage)
```

**Rule**: Dependencies always point inward. Domain has ZERO dependencies on Data or Presentation. Data and Presentation depend on Domain only.

### Domain Entity — Pure Dart

```dart
// features/auth/domain/entities/user.dart
class User {
  const User({
    required this.id,
    required this.email,
    required this.name,
    this.avatarUrl,
  });

  final String id;
  final String email;
  final String name;
  final String? avatarUrl;

  User copyWith({String? id, String? email, String? name, String? avatarUrl}) {
    return User(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is User && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
```

### Domain Repository Interface

```dart
// features/auth/domain/repositories/auth_repository.dart
abstract interface class AuthRepository {
  Future<User> signIn({required String email, required String password});
  Future<void> signOut();
  Future<User?> getCurrentUser();
  Stream<User?> get authStateChanges;
}
```

### Data Model — JSON Serializable

```dart
// features/auth/data/models/user_model.dart
import 'package:json_annotation/json_annotation.dart';
import '../../domain/entities/user.dart';

part 'user_model.g.dart';

@JsonSerializable()
class UserModel extends User {
  const UserModel({
    required super.id,
    required super.email,
    required super.name,
    super.avatarUrl,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) =>
      _$UserModelFromJson(json);

  Map<String, dynamic> toJson() => _$UserModelToJson(this);

  factory UserModel.fromEntity(User user) => UserModel(
        id: user.id,
        email: user.email,
        name: user.name,
        avatarUrl: user.avatarUrl,
      );
}
```

### Repository Implementation

```dart
// features/auth/data/repositories/auth_repository_impl.dart
import 'package:injectable/injectable.dart';

@LazySingleton(as: AuthRepository)
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
  });

  final AuthRemoteDataSource remoteDataSource;
  final AuthLocalDataSource localDataSource;

  @override
  Future<User> signIn({required String email, required String password}) async {
    try {
      final userModel = await remoteDataSource.signIn(
        email: email,
        password: password,
      );
      await localDataSource.cacheUser(userModel);
      return userModel;
    } on ServerException catch (e) {
      throw ServerFailure(message: e.message);
    } on NetworkException {
      // Fallback to cache
      final cached = await localDataSource.getCachedUser();
      if (cached != null) return cached;
      throw const NetworkFailure();
    }
  }

  @override
  Future<void> signOut() async {
    await Future.wait([
      remoteDataSource.signOut(),
      localDataSource.clearUser(),
    ]);
  }

  @override
  Future<User?> getCurrentUser() => localDataSource.getCachedUser();

  @override
  Stream<User?> get authStateChanges => remoteDataSource.authStateChanges;
}
```

### Use Case

```dart
// features/auth/domain/usecases/sign_in_usecase.dart
class SignInUseCase {
  const SignInUseCase(this._repository);
  final AuthRepository _repository;

  Future<User> call({required String email, required String password}) =>
      _repository.signIn(email: email, password: password);
}
```

---

## Layer Responsibilities

| Layer | Knows About | Must Not Know About |
|-------|-------------|---------------------|
| **Domain** (entities, repos, usecases) | Pure Dart only | Flutter, Dio, Hive, Firebase |
| **Data** (models, datasources, repo impls) | Domain, Dio, Hive, Firebase | Flutter widgets, Riverpod |
| **Presentation** (screens, widgets, providers) | Domain, Riverpod | Dio, Hive, Firebase directly |

---

## Dependency Injection with Riverpod

Riverpod replaces the need for a DI container. Providers are the DI graph.

```dart
// core/providers/repository_providers.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'repository_providers.g.dart';

@riverpod
AuthRemoteDataSource authRemoteDataSource(AuthRemoteDataSourceRef ref) {
  return AuthRemoteDataSourceImpl(dio: ref.watch(dioClientProvider));
}

@riverpod
AuthLocalDataSource authLocalDataSource(AuthLocalDataSourceRef ref) {
  return AuthLocalDataSourceImpl(box: ref.watch(hiveBoxProvider('auth')));
}

@riverpod
AuthRepository authRepository(AuthRepositoryRef ref) {
  return AuthRepositoryImpl(
    remoteDataSource: ref.watch(authRemoteDataSourceProvider),
    localDataSource: ref.watch(authLocalDataSourceProvider),
  );
}

@riverpod
SignInUseCase signInUseCase(SignInUseCaseRef ref) {
  return SignInUseCase(ref.watch(authRepositoryProvider));
}
```

---

## Code Generation Setup

Run after creating/modifying annotated files:

```bash
# One-time generation
flutter pub run build_runner build --delete-conflicting-outputs

# Watch mode during development
flutter pub run build_runner watch --delete-conflicting-outputs
```

**Required packages for code generation:**

```yaml
dev_dependencies:
  build_runner: ^2.4.9
  riverpod_generator: ^2.4.3
  json_serializable: ^6.8.0
  freezed: ^2.5.2          # For immutable models with pattern matching
  freezed_annotation: ^2.4.1
```

### Freezed Model (alternative to manual copyWith)

```dart
import 'package:freezed_annotation/freezed_annotation.dart';

part 'user.freezed.dart';
part 'user.g.dart';

@freezed
class User with _$User {
  const factory User({
    required String id,
    required String email,
    required String name,
    String? avatarUrl,
  }) = _User;

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
}
```

---

## Linting & Analysis Options

```yaml
# analysis_options.yaml
include: package:flutter_lints/flutter.yaml

analyzer:
  exclude:
    - '**/*.g.dart'
    - '**/*.freezed.dart'
  errors:
    invalid_annotation_target: ignore
  strong-mode:
    implicit-casts: false
    implicit-dynamic: false

linter:
  rules:
    # Style
    - always_use_package_imports
    - prefer_const_constructors
    - prefer_const_declarations
    - prefer_final_fields
    - prefer_final_locals
    # Safety
    - avoid_dynamic_calls
    - avoid_print
    - avoid_slow_async_io
    - cancel_subscriptions
    - close_sinks
    # Flutter specific
    - use_key_in_widget_constructors
    - sized_box_for_whitespace
    - avoid_unnecessary_containers
```

---

## Environment Configuration

Use `--dart-define` or `--dart-define-from-file` for environment-specific config.

```dart
// core/constants/env.dart
class Env {
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.dev.example.com',
  );
  static const sentryDsn = String.fromEnvironment('SENTRY_DSN');
  static const isProduction = bool.fromEnvironment('IS_PRODUCTION');
}
```

```bash
# Run with env vars
flutter run --dart-define=API_BASE_URL=https://api.prod.example.com --dart-define=IS_PRODUCTION=true

# Or from file (Flutter 3.7+)
flutter run --dart-define-from-file=.env.json
```

```json
// .env.json (gitignored)
{
  "API_BASE_URL": "https://api.dev.example.com",
  "SENTRY_DSN": "https://...",
  "IS_PRODUCTION": "false"
}
```

**Build flavors** (for separate dev/staging/prod apps): see `references/12-deployment.md`.

# Flutter Common Patterns

## Table of Contents
1. [Error Handling Patterns](#error-handling-patterns)
2. [Dependency Injection](#dependency-injection)
3. [Localization (l10n)](#localization-l10n)
4. [Accessibility](#accessibility)
5. [Logging](#logging)
6. [Feature Flags](#feature-flags)
7. [Offline-First Pattern](#offline-first-pattern)
8. [Repository Pattern with Sync](#repository-pattern-with-sync)
9. [Optimistic UI Updates](#optimistic-ui-updates)
10. [Extension Methods](#extension-methods)

---

## Error Handling Patterns

### Sealed Failure Classes

```dart
// core/errors/failures.dart
sealed class Failure {
  const Failure({required this.message});
  final String message;
}

class ServerFailure extends Failure {
  const ServerFailure({required super.message, this.statusCode});
  final int? statusCode;
}

class NetworkFailure extends Failure {
  const NetworkFailure() : super(message: 'No internet connection');
}

class CacheFailure extends Failure {
  const CacheFailure({required super.message});
}

class AuthFailure extends Failure {
  const AuthFailure({required super.message});
}

class ValidationFailure extends Failure {
  const ValidationFailure({required super.message, required this.errors});
  final Map<String, List<String>> errors;
}
```

### Global Error Widget

```dart
// Shown when any error occurs throughout the app
class AppErrorView extends StatelessWidget {
  const AppErrorView({
    super.key,
    required this.error,
    this.onRetry,
    this.message,
  });

  final Object error;
  final VoidCallback? onRetry;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final displayMessage = message ?? _messageForError(error);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _iconForError(error),
              size: 64,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              displayMessage,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _messageForError(Object error) => switch (error) {
        NetworkFailure() => 'No internet connection.\nCheck your connection and try again.',
        AuthFailure(message: final msg) => msg,
        ServerFailure(message: final msg) => msg,
        _ => 'Something went wrong.\nPlease try again.',
      };

  IconData _iconForError(Object error) => switch (error) {
        NetworkFailure() => Icons.wifi_off_rounded,
        AuthFailure() => Icons.lock_outlined,
        _ => Icons.error_outline_rounded,
      };
}
```

### AsyncValue Extension

```dart
extension AsyncValueUI<T> on AsyncValue<T> {
  Widget when({
    required Widget Function(T data) data,
    Widget Function()? loading,
    Widget Function(Object error, VoidCallback? retry)? error,
    VoidCallback? onRetry,
  }) {
    return this.when(
      data: data,
      loading: loading ?? () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => error != null
          ? error(err, onRetry)
          : AppErrorView(error: err, onRetry: onRetry),
    );
  }
}
```

---

## Dependency Injection

Riverpod IS the DI container. But here are key patterns:

### Service Locator Pattern (for testing flexibility)

```dart
// core/providers/service_providers.dart
@Riverpod(keepAlive: true)
AnalyticsService analyticsService(AnalyticsServiceRef ref) {
  return FirebaseAnalyticsService();
}

// In tests — override with fake
final container = ProviderContainer(
  overrides: [
    analyticsServiceProvider.overrideWithValue(FakeAnalyticsService()),
  ],
);
```

### Overriding Providers at the ProviderScope Level

```dart
// Per-feature provider scope (isolate feature dependencies)
ProviderScope(
  overrides: [
    // This feature uses a read-only version of the repo
    postRepositoryProvider.overrideWith((ref) => ReadOnlyPostRepository()),
  ],
  child: const GuestPostsScreen(),
)
```

### Late-Bound Providers (initialized from async data)

```dart
@Riverpod(keepAlive: true)
Future<Database> database(DatabaseRef ref) async {
  final db = AppDatabase();
  // Warm up / migrate
  await db.customSelect('PRAGMA journal_mode=WAL').get();
  ref.onDispose(db.close);
  return db;
}

// Other providers wait for db
@riverpod
Future<List<Post>> cachedPosts(CachedPostsRef ref) async {
  final db = await ref.watch(databaseProvider.future);
  return db.getAllPosts();
}
```

---

## Localization (l10n)

### Setup

```yaml
# pubspec.yaml
flutter:
  generate: true

dependencies:
  flutter_localizations:
    sdk: flutter
  intl: ^0.19.0
```

```yaml
# l10n.yaml
arb-dir: lib/l10n
template-arb-file: app_en.arb
output-localization-file: app_localizations.dart
output-class: AppLocalizations
```

### ARB Files

```json
// lib/l10n/app_en.arb
{
  "@@locale": "en",
  "appTitle": "My App",
  "@appTitle": { "description": "The title of the application" },
  "welcome": "Welcome, {name}!",
  "@welcome": {
    "description": "Welcome message with user name",
    "placeholders": {
      "name": { "type": "String", "example": "Alice" }
    }
  },
  "itemCount": "{count, plural, =0{No items} =1{One item} other{{count} items}}",
  "@itemCount": {
    "placeholders": {
      "count": { "type": "int" }
    }
  }
}
```

```json
// lib/l10n/app_es.arb
{
  "@@locale": "es",
  "appTitle": "Mi Aplicación",
  "welcome": "¡Bienvenido, {name}!",
  "itemCount": "{count, plural, =0{Sin elementos} =1{Un elemento} other{{count} elementos}}"
}
```

### MaterialApp Setup

```dart
MaterialApp.router(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: ref.watch(localeProvider),
  routerConfig: appRouter,
)
```

### Usage

```dart
// In widget
final l10n = AppLocalizations.of(context)!;

Text(l10n.appTitle)
Text(l10n.welcome(user.name))
Text(l10n.itemCount(items.length))
```

### Dynamic Locale Switching

```dart
@Riverpod(keepAlive: true)
class LocaleNotifier extends _$LocaleNotifier {
  @override
  Locale? build() {
    // null = system locale
    return null;
  }

  Future<void> setLocale(Locale? locale) async {
    state = locale;
    final prefs = await ref.read(sharedPreferencesProvider.future);
    if (locale != null) {
      await prefs.setString('locale', locale.languageCode);
    } else {
      await prefs.remove('locale');
    }
  }
}
```

---

## Accessibility

### Semantics Widget

```dart
Semantics(
  label: 'Profile picture of ${user.name}',
  excludeSemantics: true,  // Excludes children from accessibility tree
  child: CircleAvatar(backgroundImage: NetworkImage(user.avatarUrl)),
)

// Button with custom semantics
Semantics(
  button: true,
  label: 'Delete post ${post.title}',
  hint: 'Double tap to delete',
  child: IconButton(
    icon: const Icon(Icons.delete),
    onPressed: _deletePost,
  ),
)

// Mark decorative images as excluded
Semantics(
  excludeSemantics: true,
  child: Image.asset('assets/decorative_bg.png'),
)
```

### ExcludeSemantics for Redundant Elements

```dart
// ❌ Screen reader reads both the icon and the text separately
Row(children: [Icon(Icons.email), Text('Send Email')])

// ✅ Treat as single semantic unit
Semantics(
  label: 'Send Email',
  child: Row(children: [
    ExcludeSemantics(child: Icon(Icons.email)),
    const Text('Send Email'),
  ]),
)
```

### Focus Management

```dart
// Request focus after async operation
final focusNode = FocusNode();

Future<void> _onError() async {
  await _doSomething();
  if (mounted) focusNode.requestFocus();
}

TextField(focusNode: focusNode)
```

### Minimum Touch Target Size (48x48dp)

```dart
// ❌ Icon too small (24dp)
IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () {})

// ✅ Enforce minimum touch target
SizedBox(
  width: 48,
  height: 48,
  child: IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () {}),
)
// Or use minimumSize on ButtonStyle:
IconButton(
  style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
  icon: const Icon(Icons.close),
  onPressed: () {},
)
```

### Text Scale Factor Support

```dart
// ❌ Fixed text sizes break when user increases font scale
SizedBox(height: 20, child: Text('Title'))

// ✅ Allow layout to respond to text size
ConstrainedBox(
  constraints: const BoxConstraints(minHeight: 20),
  child: Text('Title'),
)

// For containers that hold text — avoid fixed heights
```

---

## Logging

```yaml
dependencies:
  logger: ^2.3.0
```

```dart
// core/utils/logger.dart
import 'package:logger/logger.dart';

final logger = Logger(
  printer: PrettyPrinter(
    methodCount: 2,
    errorMethodCount: 8,
    lineLength: 120,
    colors: true,
    printEmojis: true,
    dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
  ),
  level: kDebugMode ? Level.debug : Level.warning,
);

// Structured logging
extension LogContext on Logger {
  void request(String method, String url, {dynamic body}) {
    d('[$method] $url ${body != null ? '\n$body' : ''}');
  }

  void response(int statusCode, String url, {dynamic body}) {
    if (statusCode >= 400) {
      e('[$statusCode] $url ${body ?? ''}');
    } else {
      d('[$statusCode] $url');
    }
  }
}

// Usage
logger.i('App started');
logger.d('Fetching users');
logger.w('Token expires soon');
logger.e('Failed to sign in', error: e, stackTrace: st);
```

---

## Feature Flags

### Simple Local Feature Flags

```dart
// core/config/feature_flags.dart
abstract final class FeatureFlags {
  // Build-time flags
  static const bool chatEnabled = bool.fromEnvironment(
    'FEATURE_CHAT',
    defaultValue: false,
  );

  // Remote Config flags (from Firebase Remote Config)
  static bool get advancedSearch =>
      FirebaseRemoteConfig.instance.getBool('feature_advanced_search');
}

// Usage
if (FeatureFlags.chatEnabled) {
  context.push('/chat');
}
```

### Riverpod Feature Flag Provider

```dart
@riverpod
bool featureFlag(FeatureFlagRef ref, String key) {
  final remoteConfig = ref.watch(remoteConfigServiceProvider);
  return remoteConfig.valueOrNull?.getFeatureFlag(key) ?? false;
}

// Usage
final chatEnabled = ref.watch(featureFlagProvider('chat_enabled'));
if (chatEnabled) ...
```

---

## Offline-First Pattern

```dart
@riverpod
class PostsNotifier extends _$PostsNotifier {
  @override
  Future<List<Post>> build() async {
    // 1. Emit cached data immediately
    final cached = ref.read(postsLocalDataSourceProvider).getCachedPosts();

    // 2. Start background fetch
    unawaited(_syncFromNetwork());

    // 3. Return cached (may be empty)
    if (cached.isNotEmpty) return cached.map((c) => c.toEntity()).toList();

    // 4. No cache — wait for network
    return _fetchFromNetwork();
  }

  Future<void> _syncFromNetwork() async {
    try {
      final posts = await _fetchFromNetwork();
      if (state.valueOrNull != posts) {
        state = AsyncData(posts);
      }
    } on NetworkException {
      // Silently fail — cached data is already shown
    } catch (e, st) {
      // Only show error if we have no cached data
      if (state.valueOrNull?.isEmpty ?? true) {
        state = AsyncError(e, st);
      }
    }
  }

  Future<List<Post>> _fetchFromNetwork() async {
    final posts = await ref.read(postRepositoryProvider).getPosts();
    // Cache the fresh data
    await ref.read(postsLocalDataSourceProvider).cachePosts(posts);
    return posts;
  }
}
```

---

## Optimistic UI Updates

Update UI immediately, then sync with server. Roll back on failure.

```dart
Future<void> toggleLike(String postId) async {
  // 1. Save current state for rollback
  final previousState = state;

  // 2. Optimistic update
  state = AsyncData(
    state.valueOrNull?.map((post) {
      if (post.id != postId) return post;
      return post.copyWith(
        isLiked: !post.isLiked,
        likeCount: post.isLiked ? post.likeCount - 1 : post.likeCount + 1,
      );
    }).toList() ?? [],
  );

  // 3. Call API
  try {
    await ref.read(postRepositoryProvider).toggleLike(postId);
  } catch (e) {
    // 4. Rollback on failure
    state = previousState;
    rethrow;  // Let UI show error
  }
}
```

---

## Extension Methods

```dart
// core/extensions/context_extension.dart
extension BuildContextX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;
  MediaQueryData get mediaQuery => MediaQuery.of(this);
  Size get screenSize => MediaQuery.sizeOf(this);
  double get screenWidth => MediaQuery.sizeOf(this).width;
  double get screenHeight => MediaQuery.sizeOf(this).height;
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  void showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? colorScheme.error : null,
      ),
    );
  }

  Future<bool?> showConfirmDialog({
    required String title,
    required String content,
    String? confirmText,
    String? cancelText,
  }) {
    return showAdaptiveDialog<bool>(
      context: this,
      builder: (ctx) => AlertDialog.adaptive(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(cancelText ?? 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmText ?? 'Confirm'),
          ),
        ],
      ),
    );
  }
}

// core/extensions/string_extension.dart
extension StringX on String {
  String get capitalized =>
      isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';

  String get titleCase => split(' ')
      .map((word) => word.capitalized)
      .join(' ');

  bool get isValidEmail =>
      RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(this);

  bool get isValidPhone =>
      RegExp(r'^\+?[\d\s\-\(\)]{10,}$').hasMatch(this);

  String truncate(int maxLength, {String suffix = '...'}) =>
      length <= maxLength ? this : '${substring(0, maxLength - suffix.length)}$suffix';
}

// core/extensions/datetime_extension.dart
extension DateTimeX on DateTime {
  String get relativeTime {
    final diff = DateTime.now().difference(this);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${day}/${month}/${year}';
  }

  bool get isToday {
    final now = DateTime.now();
    return year == now.year && month == now.month && day == now.day;
  }
}

// core/extensions/list_extension.dart
extension ListX<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
  T? get lastOrNull => isEmpty ? null : last;

  List<T> separated(T separator) {
    if (isEmpty) return this;
    return [
      for (int i = 0; i < length; i++) ...[
        this[i],
        if (i < length - 1) separator,
      ],
    ];
  }
}

// num extension for spacing
extension NumSpacing on num {
  SizedBox get h => SizedBox(height: toDouble());
  SizedBox get w => SizedBox(width: toDouble());
  EdgeInsets get all => EdgeInsets.all(toDouble());
  EdgeInsets get horizontal => EdgeInsets.symmetric(horizontal: toDouble());
  EdgeInsets get vertical => EdgeInsets.symmetric(vertical: toDouble());
}

// Usage: 16.h, 8.w, 16.all
```

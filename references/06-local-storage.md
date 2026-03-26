# Flutter Local Storage

## Table of Contents
1. [Storage Decision Guide](#storage-decision-guide)
2. [SharedPreferences — Simple Key-Value](#sharedpreferences--simple-key-value)
3. [Hive — Fast NoSQL](#hive--fast-nosql)
4. [Drift — Type-Safe SQLite](#drift--type-safe-sqlite)
5. [flutter_secure_storage — Sensitive Data](#flutter_secure_storage--sensitive-data)
6. [File System](#file-system)
7. [Caching Patterns](#caching-patterns)

---

## Storage Decision Guide

```
What are you storing?
│
├─ Auth tokens, API keys, passwords?
│   └─ flutter_secure_storage (encrypted keychain/keystore)
│
├─ User preferences (theme, language, settings)?
│   └─ SharedPreferences
│
├─ Structured objects, offline cache?
│   ├─ Small/medium dataset (< 10k records) → Hive (fast, no schema)
│   └─ Large dataset, complex queries, relations → Drift (SQLite + type-safe)
│
├─ Files, images, documents?
│   └─ path_provider + dart:io
│
└─ Large binary blobs?
    └─ File system + store only path in Hive/Drift
```

---

## SharedPreferences — Simple Key-Value

```yaml
dependencies:
  shared_preferences: ^2.2.3
```

```dart
// core/storage/preferences_service.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'preferences_service.g.dart';

@Riverpod(keepAlive: true)
Future<SharedPreferences> sharedPreferences(SharedPreferencesRef ref) {
  return SharedPreferences.getInstance();
}

// Usage in provider
@Riverpod(keepAlive: true)
class ThemePreference extends _$ThemePreference {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final prefs = ref.watch(sharedPreferencesProvider).valueOrNull;
    final saved = prefs?.getString(_key);
    return switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setTheme(ThemeMode mode) async {
    final prefs = await ref.read(sharedPreferencesProvider.future);
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      _ => 'system',
    };
    await prefs.setString(_key, value);
    state = mode;
  }
}
```

### Initialize before runApp

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWith((_) => prefs),
      ],
      child: const MyApp(),
    ),
  );
}
```

---

## Hive — Fast NoSQL

Best for: structured objects, fast reads, offline cache, no complex queries.

```yaml
dependencies:
  hive_flutter: ^1.1.0

dev_dependencies:
  hive_generator: ^2.0.1
  build_runner: ^2.4.9
```

### Type Adapter (Code Generated)

```dart
import 'package:hive_flutter/hive_flutter.dart';

part 'cached_post.g.dart';

@HiveType(typeId: 0)   // Unique typeId per model, never reuse
class CachedPost extends HiveObject {
  CachedPost({
    required this.id,
    required this.title,
    required this.body,
    required this.cachedAt,
  });

  @HiveField(0)
  String id;

  @HiveField(1)
  String title;

  @HiveField(2)
  String body;

  @HiveField(3)
  DateTime cachedAt;
}
```

### Initialize

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();

  // Register adapters
  Hive.registerAdapter(CachedPostAdapter());

  // Open boxes
  await Hive.openBox<CachedPost>('posts');
  await Hive.openBox('settings');

  runApp(const ProviderScope(child: MyApp()));
}
```

### Repository with Hive

```dart
@Riverpod(keepAlive: true)
Box<CachedPost> postsBox(PostsBoxRef ref) => Hive.box<CachedPost>('posts');

class PostsLocalDataSource {
  const PostsLocalDataSource(this._box);
  final Box<CachedPost> _box;

  Future<void> cachePosts(List<CachedPost> posts) async {
    final map = {for (final p in posts) p.id: p};
    await _box.putAll(map);
  }

  List<CachedPost> getCachedPosts() {
    return _box.values.toList()
      ..sort((a, b) => b.cachedAt.compareTo(a.cachedAt));
  }

  CachedPost? getCachedPost(String id) => _box.get(id);

  Future<void> clearOlderThan(Duration maxAge) async {
    final cutoff = DateTime.now().subtract(maxAge);
    final staleKeys = _box.keys.where((key) {
      final post = _box.get(key);
      return post != null && post.cachedAt.isBefore(cutoff);
    });
    await _box.deleteAll(staleKeys);
  }

  // Listen to changes — reactive stream
  Stream<BoxEvent> get changes => _box.watch();
}
```

### Hive Encrypted Box (for sensitive structured data)

```dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';

Future<Box<T>> openEncryptedBox<T>(String name) async {
  const secureStorage = FlutterSecureStorage();
  var encryptionKey = await secureStorage.read(key: 'hive_key_$name');

  if (encryptionKey == null) {
    final key = Hive.generateSecureKey();
    await secureStorage.write(
      key: 'hive_key_$name',
      value: base64UrlEncode(key),
    );
    encryptionKey = base64UrlEncode(key);
  }

  return Hive.openBox<T>(
    name,
    encryptionCipher: HiveAesCipher(base64Url.decode(encryptionKey)),
  );
}
```

---

## Drift — Type-Safe SQLite

Best for: relational data, complex queries, large datasets, full-text search.

```yaml
dependencies:
  drift: ^2.18.0
  sqlite3_flutter_libs: ^0.5.22
  path_provider: ^2.1.3
  path: ^1.9.0

dev_dependencies:
  drift_dev: ^2.18.0
  build_runner: ^2.4.9
```

### Database Definition

```dart
// core/database/app_database.dart
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io';

part 'app_database.g.dart';

// Table definitions
class Posts extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get authorId => text().references(Users, #id)();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get imageUrl => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class Users extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get email => text().unique()();
  TextColumn get avatarUrl => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Posts, Users])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(posts, posts.isSynced);
          }
        },
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'app.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
```

### DAO — Data Access Object

```dart
// features/posts/data/datasources/posts_dao.dart
part of '../../../core/database/app_database.dart';

extension PostsDao on AppDatabase {
  // Insert / upsert
  Future<void> upsertPost(PostsCompanion post) =>
      into(posts).insertOnConflictUpdate(post);

  Future<void> upsertPosts(List<PostsCompanion> entries) async {
    await batch((batch) => batch.insertAllOnConflictUpdate(posts, entries));
  }

  // Query
  Future<List<Post>> getAllPosts() => select(posts).get();

  Stream<List<Post>> watchAllPosts() => select(posts).watch();

  Future<Post?> getPostById(String id) =>
      (select(posts)..where((p) => p.id.equals(id))).getSingleOrNull();

  // Join
  Stream<List<PostWithAuthor>> watchPostsWithAuthors() {
    final query = select(posts).join([
      innerJoin(users, users.id.equalsExp(posts.authorId)),
    ]);
    return query.watch().map((rows) {
      return rows.map((row) => PostWithAuthor(
        post: row.readTable(posts),
        author: row.readTable(users),
      )).toList();
    });
  }

  // Full-text search (requires enabling FTS5)
  Future<List<Post>> searchPosts(String query) {
    return (select(posts)
          ..where((p) =>
              p.title.like('%$query%') | p.body.like('%$query%')))
        .get();
  }

  // Pagination
  Future<List<Post>> getPostsPaginated({int page = 0, int pageSize = 20}) {
    return (select(posts)
          ..orderBy([(p) => OrderingTerm.desc(p.createdAt)])
          ..limit(pageSize, offset: page * pageSize))
        .get();
  }

  // Delete
  Future<int> deletePost(String id) =>
      (delete(posts)..where((p) => p.id.equals(id))).go();

  Future<void> deleteAllPosts() => delete(posts).go();

  // Update
  Future<bool> markPostSynced(String id) {
    return (update(posts)..where((p) => p.id.equals(id)))
        .write(const PostsCompanion(isSynced: Value(true)));
  }
}

class PostWithAuthor {
  const PostWithAuthor({required this.post, required this.author});
  final Post post;
  final User author;
}
```

### Drift Provider

```dart
@Riverpod(keepAlive: true)
AppDatabase appDatabase(AppDatabaseRef ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
}
```

---

## flutter_secure_storage — Sensitive Data

```yaml
dependencies:
  flutter_secure_storage: ^9.0.0
```

```dart
// core/storage/secure_storage_service.dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'secure_storage_service.g.dart';

@Riverpod(keepAlive: true)
SecureStorageService secureStorage(SecureStorageRef ref) {
  return SecureStorageService();
}

class SecureStorageService {
  const SecureStorageService();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static const _tokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await Future.wait([
      _storage.write(key: _tokenKey, value: accessToken),
      _storage.write(key: _refreshTokenKey, value: refreshToken),
    ]);
  }

  Future<String?> get accessToken => _storage.read(key: _tokenKey);
  Future<String?> get refreshToken => _storage.read(key: _refreshTokenKey);

  Future<void> clearTokens() async {
    await Future.wait([
      _storage.delete(key: _tokenKey),
      _storage.delete(key: _refreshTokenKey),
    ]);
  }

  Future<void> clearAll() => _storage.deleteAll();
}
```

---

## File System

```yaml
dependencies:
  path_provider: ^2.1.3
  path: ^1.9.0
```

```dart
// core/storage/file_storage_service.dart
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class FileStorageService {
  // App-specific directories
  static Future<Directory> get documentsDir => getApplicationDocumentsDirectory();
  static Future<Directory> get cacheDir => getTemporaryDirectory();
  static Future<Directory> get supportDir => getApplicationSupportDirectory();

  static Future<File> getFile(String fileName, {bool cache = false}) async {
    final dir = cache ? await cacheDir : await documentsDir;
    return File(p.join(dir.path, fileName));
  }

  static Future<String> saveFile(String fileName, List<int> bytes, {bool cache = false}) async {
    final file = await getFile(fileName, cache: cache);
    await file.writeAsBytes(bytes);
    return file.path;
  }

  static Future<List<int>?> readFile(String fileName) async {
    final file = await getFile(fileName);
    if (!file.existsSync()) return null;
    return file.readAsBytes();
  }

  static Future<void> deleteFile(String fileName) async {
    final file = await getFile(fileName);
    if (file.existsSync()) await file.delete();
  }

  // Clear old cache files
  static Future<void> clearCacheOlderThan(Duration age) async {
    final dir = await cacheDir;
    final cutoff = DateTime.now().subtract(age);
    await for (final entity in dir.list()) {
      if (entity is File) {
        final stat = await entity.stat();
        if (stat.modified.isBefore(cutoff)) await entity.delete();
      }
    }
  }
}
```

---

## Caching Patterns

### Stale-While-Revalidate with Hive

```dart
@riverpod
class PostsNotifier extends _$PostsNotifier {
  @override
  Future<List<Post>> build() async {
    // 1. Return cached data immediately if available
    final cached = ref.read(postsLocalDataSourceProvider).getCachedPosts();
    if (cached.isNotEmpty) {
      // Schedule background refresh
      _refreshInBackground();
      return cached.map((c) => c.toEntity()).toList();
    }
    // 2. No cache — fetch from network
    return _fetchFromNetwork();
  }

  void _refreshInBackground() {
    Future.microtask(() async {
      try {
        final fresh = await _fetchFromNetwork();
        state = AsyncData(fresh);
      } catch (_) {
        // Background refresh failed — keep stale data, don't surface error
      }
    });
  }

  Future<List<Post>> _fetchFromNetwork() async {
    final posts = await ref.read(postsRepositoryProvider).getPosts();
    return posts;
  }
}
```

### Cache Invalidation Strategy

```dart
// Tag-based invalidation — invalidate all posts when user actions affect them
void onPostCreated() {
  ref.invalidate(postsNotifierProvider);
  ref.invalidate(userPostCountProvider);
}

// Time-based invalidation
@riverpod
Future<List<Post>> freshPosts(FreshPostsRef ref) async {
  final posts = await ref.watch(postsNotifierProvider.future);
  // Auto-refresh every 5 minutes
  final timer = Timer(const Duration(minutes: 5), () => ref.invalidateSelf());
  ref.onDispose(timer.cancel);
  return posts;
}
```

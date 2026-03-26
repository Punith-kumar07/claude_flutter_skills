# Flutter Firebase Integration

## Table of Contents
1. [Firebase Setup](#firebase-setup)
2. [Firebase Authentication](#firebase-authentication)
3. [Cloud Firestore](#cloud-firestore)
4. [Firebase Storage](#firebase-storage)
5. [Firebase Cloud Messaging (Push Notifications)](#firebase-cloud-messaging-push-notifications)
6. [Firebase Analytics & Crashlytics](#firebase-analytics--crashlytics)
7. [Firebase Remote Config](#firebase-remote-config)
8. [Cloud Functions](#cloud-functions)
9. [Security Rules](#security-rules)

---

## Firebase Setup

### Install FlutterFire CLI

```bash
dart pub global activate flutterfire_cli
flutterfire configure   # Generates firebase_options.dart automatically
```

### pubspec.yaml

```yaml
dependencies:
  firebase_core: ^2.30.1
  firebase_auth: ^4.19.4
  cloud_firestore: ^4.17.2
  firebase_storage: ^11.7.4
  firebase_messaging: ^14.9.2
  firebase_analytics: ^10.10.2
  firebase_crashlytics: ^3.5.2
  firebase_remote_config: ^4.4.2
```

### Initialize in main.dart

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Set up Crashlytics as Flutter error handler
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  runApp(const ProviderScope(child: MyApp()));
}
```

---

## Firebase Authentication

### Auth Notifier

```dart
// features/auth/presentation/providers/auth_notifier.dart
@Riverpod(keepAlive: true)
class AuthNotifier extends _$AuthNotifier {
  @override
  Stream<User?> build() {
    return FirebaseAuth.instance.authStateChanges();
  }

  Future<void> signInWithEmail(String email, String password) async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> signUpWithEmail({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await credential.user?.updateDisplayName(name);
      // Create Firestore user document
      await FirebaseFirestore.instance.collection('users').doc(credential.user!.uid).set({
        'name': name,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> signInWithGoogle() async {
    final googleUser = await GoogleSignIn().signIn();
    if (googleUser == null) return; // User cancelled

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    await FirebaseAuth.instance.signInWithCredential(credential);
  }

  Future<void> signInWithApple() async {
    final appleCredential = await SignInWithApple.getAppleIDCredential(
      scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
    );
    final oAuthProvider = OAuthProvider('apple.com');
    final credential = oAuthProvider.credential(
      idToken: appleCredential.identityToken,
      accessToken: appleCredential.authorizationCode,
    );
    await FirebaseAuth.instance.signInWithCredential(credential);
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
  }

  Future<void> signOut() async {
    await Future.wait([
      FirebaseAuth.instance.signOut(),
      GoogleSignIn().signOut(),
    ]);
  }

  AppException _mapAuthException(FirebaseAuthException e) {
    return switch (e.code) {
      'user-not-found' || 'wrong-password' || 'invalid-credential' =>
        const AuthException('Invalid email or password'),
      'email-already-in-use' => const AuthException('Email is already registered'),
      'weak-password' => const AuthException('Password is too weak'),
      'too-many-requests' => const AuthException('Too many attempts. Try again later.'),
      'user-disabled' => const AuthException('This account has been disabled'),
      _ => AuthException(e.message ?? 'Authentication failed'),
    };
  }
}
```

### Current Firebase User Provider

```dart
@riverpod
User? currentFirebaseUser(CurrentFirebaseUserRef ref) {
  return ref.watch(authNotifierProvider).valueOrNull;
}

@riverpod
bool isAuthenticated(IsAuthenticatedRef ref) {
  return ref.watch(currentFirebaseUserProvider) != null;
}
```

---

## Cloud Firestore

### Service Layer

```dart
// features/posts/data/datasources/firestore_posts_service.dart
class FirestorePostsService {
  FirestorePostsService() : _db = FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _postsRef =>
      _db.collection('posts');

  // Create
  Future<String> createPost({required String title, required String body, required String authorId}) async {
    final doc = await _postsRef.add({
      'title': title,
      'body': body,
      'authorId': authorId,
      'createdAt': FieldValue.serverTimestamp(),
      'likeCount': 0,
    });
    return doc.id;
  }

  // Read once
  Future<PostModel?> getPost(String id) async {
    final doc = await _postsRef.doc(id).get();
    if (!doc.exists) return null;
    return PostModel.fromFirestore(doc);
  }

  // Real-time stream
  Stream<List<PostModel>> watchPosts({int limit = 20}) {
    return _postsRef
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(PostModel.fromFirestore).toList());
  }

  // Paginated query
  Future<List<PostModel>> getPosts({
    int limit = 20,
    DocumentSnapshot? startAfter,
  }) async {
    Query<Map<String, dynamic>> query = _postsRef
        .orderBy('createdAt', descending: true)
        .limit(limit);

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snap = await query.get();
    return snap.docs.map(PostModel.fromFirestore).toList();
  }

  // Update
  Future<void> updatePost(String id, {String? title, String? body}) async {
    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
      if (title != null) 'title': title,
      if (body != null) 'body': body,
    };
    await _postsRef.doc(id).update(updates);
  }

  // Atomic increment
  Future<void> likePost(String postId, String userId) async {
    final batch = _db.batch();
    batch.update(_postsRef.doc(postId), {
      'likeCount': FieldValue.increment(1),
    });
    batch.set(
      _postsRef.doc(postId).collection('likes').doc(userId),
      {'likedAt': FieldValue.serverTimestamp()},
    );
    await batch.commit();
  }

  // Delete
  Future<void> deletePost(String id) => _postsRef.doc(id).delete();
}
```

### Firestore Model with Converter

```dart
@freezed
class PostModel with _$PostModel {
  const factory PostModel({
    required String id,
    required String title,
    required String body,
    required String authorId,
    required DateTime createdAt,
  }) = _PostModel;

  factory PostModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return PostModel(
      id: doc.id,
      title: data['title'] as String,
      body: data['body'] as String,
      authorId: data['authorId'] as String,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'body': body,
    'authorId': authorId,
    'createdAt': Timestamp.fromDate(createdAt),
  };
}
```

### Riverpod + Firestore Streams

```dart
@riverpod
Stream<List<PostModel>> userPosts(UserPostsRef ref, String userId) {
  return FirebaseFirestore.instance
      .collection('posts')
      .where('authorId', isEqualTo: userId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map(PostModel.fromFirestore).toList());
}

// Widget
class UserPostsScreen extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentFirebaseUserProvider)!.uid;
    final postsAsync = ref.watch(userPostsProvider(userId));

    return postsAsync.when(
      data: (posts) => PostList(posts: posts),
      loading: () => const SkeletonList(),
      error: (e, _) => ErrorView(message: e.toString()),
    );
  }
}
```

---

## Firebase Storage

```dart
class FirebaseStorageService {
  final _storage = FirebaseStorage.instance;

  Future<String> uploadImage({
    required String path,
    required Uint8List bytes,
    String? contentType,
    void Function(double)? onProgress,
  }) async {
    final ref = _storage.ref(path);
    final uploadTask = ref.putData(
      bytes,
      SettableMetadata(contentType: contentType ?? 'image/jpeg'),
    );

    if (onProgress != null) {
      uploadTask.snapshotEvents.listen((snapshot) {
        final progress = snapshot.bytesTransferred / snapshot.totalBytes;
        onProgress(progress);
      });
    }

    await uploadTask;
    return ref.getDownloadURL();
  }

  Future<String> uploadFile({
    required String path,
    required File file,
    void Function(double)? onProgress,
  }) async {
    final ref = _storage.ref(path);
    final uploadTask = ref.putFile(file);

    if (onProgress != null) {
      uploadTask.snapshotEvents.listen((snapshot) {
        onProgress(snapshot.bytesTransferred / snapshot.totalBytes);
      });
    }

    await uploadTask;
    return ref.getDownloadURL();
  }

  Future<void> deleteFile(String path) => _storage.ref(path).delete();

  String getUserAvatarPath(String userId) => 'avatars/$userId/profile.jpg';
  String getPostImagePath(String postId, String fileName) =>
      'posts/$postId/images/$fileName';
}
```

---

## Firebase Cloud Messaging (Push Notifications)

```dart
// core/notifications/notification_service.dart
class NotificationService {
  final _messaging = FirebaseMessaging.instance;

  Future<void> initialize() async {
    // Request permissions (iOS)
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    // Get FCM token
    final token = await _messaging.getToken();
    if (token != null) await _saveTokenToServer(token);

    // Token refresh
    _messaging.onTokenRefresh.listen(_saveTokenToServer);

    // Initialize local notifications for foreground display
    await _initLocalNotifications();

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle notification tap when app in background
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    // Handle notification tap when app was terminated
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) _handleNotificationTap(initialMessage);
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;

    _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      _notificationDetails,
      payload: jsonEncode(message.data),
    );
  }

  void _handleNotificationTap(RemoteMessage message) {
    final data = message.data;
    final type = data['type'] as String?;

    switch (type) {
      case 'post':
        _router.push('/post/${data['postId']}');
      case 'chat':
        _router.push('/chat/${data['roomId']}');
    }
  }

  Future<void> subscribeToTopic(String topic) =>
      _messaging.subscribeToTopic(topic);

  Future<void> unsubscribeFromTopic(String topic) =>
      _messaging.unsubscribeFromTopic(topic);
}
```

### Android Notification Channel (required for Android 8+)

```dart
// In NotificationService._initLocalNotifications()
const androidChannel = AndroidNotificationChannel(
  'high_importance_channel',
  'High Importance Notifications',
  importance: Importance.max,
  enableVibration: true,
);
await _localNotifications
    .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
    ?.createNotificationChannel(androidChannel);
```

---

## Firebase Analytics & Crashlytics

```dart
// core/analytics/analytics_service.dart
class AnalyticsService {
  final _analytics = FirebaseAnalytics.instance;
  final _crashlytics = FirebaseCrashlytics.instance;

  // Screen tracking
  Future<void> logScreenView(String screenName) async {
    await _analytics.logScreenView(screenName: screenName);
  }

  // Custom events
  Future<void> logEvent(String name, [Map<String, Object>? params]) async {
    await _analytics.logEvent(name: name, parameters: params);
  }

  // E-commerce events
  Future<void> logPurchase({
    required double value,
    required String currency,
    required String transactionId,
  }) async {
    await _analytics.logPurchase(
      value: value,
      currency: currency,
      transactionId: transactionId,
    );
  }

  // User properties
  Future<void> setUser(String userId, {String? email, String? name}) async {
    await _analytics.setUserId(id: userId);
    _crashlytics.setUserIdentifier(userId);
    if (email != null) await _analytics.setUserProperty(name: 'email', value: email);
  }

  // Error recording
  void recordError(Object error, StackTrace? stack, {bool fatal = false}) {
    _crashlytics.recordError(error, stack, fatal: fatal);
  }

  // Custom log (shows in Crashlytics breadcrumbs)
  void log(String message) => _crashlytics.log(message);
}
```

---

## Firebase Remote Config

```dart
@Riverpod(keepAlive: true)
class RemoteConfigService extends _$RemoteConfigService {
  @override
  Future<void> build() async {
    final config = FirebaseRemoteConfig.instance;

    await config.setConfigSettings(RemoteConfigSettings(
      fetchTimeout: const Duration(minutes: 1),
      minimumFetchInterval: kDebugMode
          ? const Duration(seconds: 10)
          : const Duration(hours: 12),
    ));

    // Set defaults
    await config.setDefaults({
      'feature_chat_enabled': false,
      'max_upload_size_mb': 10,
      'home_banner_url': '',
    });

    await config.fetchAndActivate();
  }

  bool getFeatureFlag(String key) =>
      FirebaseRemoteConfig.instance.getBool(key);

  String getString(String key) =>
      FirebaseRemoteConfig.instance.getString(key);

  int getInt(String key) =>
      FirebaseRemoteConfig.instance.getInt(key);
}
```

---

## Security Rules

### Firestore Rules

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    // Helper functions
    function isAuthenticated() {
      return request.auth != null;
    }

    function isOwner(userId) {
      return isAuthenticated() && request.auth.uid == userId;
    }

    function hasRole(role) {
      return isAuthenticated() &&
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == role;
    }

    function validPost() {
      return request.resource.data.keys().hasAll(['title', 'body', 'authorId'])
        && request.resource.data.title is string
        && request.resource.data.title.size() > 0
        && request.resource.data.title.size() <= 200
        && request.resource.data.authorId == request.auth.uid;
    }

    // Users collection
    match /users/{userId} {
      allow read: if isAuthenticated();
      allow create: if isOwner(userId);
      allow update: if isOwner(userId);
      allow delete: if false; // Never delete users via client
    }

    // Posts collection
    match /posts/{postId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated() && validPost();
      allow update: if isOwner(resource.data.authorId)
                    && request.resource.data.authorId == resource.data.authorId;
      allow delete: if isOwner(resource.data.authorId) || hasRole('admin');
    }
  }
}
```

### Storage Rules

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /avatars/{userId}/{allPaths=**} {
      allow read: if request.auth != null;
      allow write: if request.auth.uid == userId
                   && request.resource.size < 5 * 1024 * 1024  // 5MB max
                   && request.resource.contentType.matches('image/.*');
    }

    match /posts/{postId}/{allPaths=**} {
      allow read: if request.auth != null;
      allow write: if request.auth != null
                   && request.resource.size < 20 * 1024 * 1024  // 20MB max
                   && (request.resource.contentType.matches('image/.*')
                       || request.resource.contentType.matches('video/.*'));
    }
  }
}
```

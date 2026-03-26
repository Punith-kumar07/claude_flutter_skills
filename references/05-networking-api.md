# Flutter Networking & API Integration

## Table of Contents
1. [Package Selection](#package-selection)
2. [Dio Setup & Configuration](#dio-setup--configuration)
3. [Interceptors](#interceptors)
4. [API Client Pattern](#api-client-pattern)
5. [Error Handling](#error-handling)
6. [JSON Serialization](#json-serialization)
7. [File Upload & Download](#file-upload--download)
8. [GraphQL](#graphql)
9. [WebSockets & SSE](#websockets--sse)
10. [Connectivity Handling](#connectivity-handling)

---

## Package Selection

| Package | Use Case |
|---------|----------|
| `dio` | Default choice — interceptors, FormData, cancellation, progress |
| `http` | Simple requests, minimal overhead, no interceptors needed |
| `retrofit` | Type-safe REST client (code gen on top of Dio) |
| `graphql_flutter` | GraphQL with caching |
| `web_socket_channel` | WebSocket connections |

---

## Dio Setup & Configuration

```yaml
dependencies:
  dio: ^5.4.3
  pretty_dio_logger: ^1.3.1   # dev logging
```

```dart
// core/network/dio_client.dart
import 'package:dio/dio.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'dio_client.g.dart';

@Riverpod(keepAlive: true)
Dio dioClient(DioClientRef ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );

  dio.interceptors.addAll([
    AuthInterceptor(ref),
    RetryInterceptor(dio: dio, retries: 3),
    if (kDebugMode) PrettyDioLogger(
      requestHeader: true,
      requestBody: true,
      responseBody: true,
      responseHeader: false,
      compact: false,
    ),
  ]);

  return dio;
}
```

---

## Interceptors

### Auth Token Interceptor

```dart
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._ref);
  final Ref _ref;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _ref.read(authTokenProvider);
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode == 401) {
      // Try to refresh token
      try {
        final newToken = await _ref.read(authRepositoryProvider).refreshToken();
        _ref.read(authTokenProvider.notifier).state = newToken;

        // Retry the failed request with new token
        final opts = err.requestOptions;
        opts.headers['Authorization'] = 'Bearer $newToken';
        final response = await _ref.read(dioClientProvider).fetch(opts);
        handler.resolve(response);
        return;
      } catch (_) {
        // Refresh failed — sign out
        _ref.read(authNotifierProvider.notifier).signOut();
      }
    }
    handler.next(err);
  }
}
```

### Retry Interceptor

```dart
class RetryInterceptor extends Interceptor {
  RetryInterceptor({required this.dio, this.retries = 3});
  final Dio dio;
  final int retries;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final extra = err.requestOptions.extra;
    final currentRetry = extra['retry_count'] as int? ?? 0;

    final shouldRetry =
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError;

    if (shouldRetry && currentRetry < retries) {
      err.requestOptions.extra['retry_count'] = currentRetry + 1;
      await Future.delayed(Duration(seconds: currentRetry + 1)); // Exponential backoff
      try {
        final response = await dio.fetch(err.requestOptions);
        handler.resolve(response);
        return;
      } catch (_) {}
    }
    handler.next(err);
  }
}
```

---

## API Client Pattern

### Retrofit-style Type-safe Client

```dart
// features/posts/data/datasources/posts_api.dart
import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'posts_api.g.dart';

@RestApi()
abstract class PostsApi {
  factory PostsApi(Dio dio, {String? baseUrl}) = _PostsApi;

  @GET('/posts')
  Future<List<PostModel>> getPosts({
    @Query('page') int page = 1,
    @Query('limit') int limit = 20,
  });

  @GET('/posts/{id}')
  Future<PostModel> getPost(@Path('id') String id);

  @POST('/posts')
  Future<PostModel> createPost(@Body() CreatePostDto dto);

  @PUT('/posts/{id}')
  Future<PostModel> updatePost(
    @Path('id') String id,
    @Body() UpdatePostDto dto,
  );

  @DELETE('/posts/{id}')
  Future<void> deletePost(@Path('id') String id);
}
```

```yaml
dev_dependencies:
  retrofit_generator: ^8.1.0
  json_serializable: ^6.8.0
```

### Manual Dio Client (no code gen)

```dart
class PostsRemoteDataSource {
  const PostsRemoteDataSource(this._dio);
  final Dio _dio;

  Future<List<PostModel>> getPosts({int page = 1, int limit = 20}) async {
    final response = await _dio.get(
      ApiEndpoints.posts,
      queryParameters: {'page': page, 'limit': limit},
    );
    final data = response.data as List<dynamic>;
    return data.map((e) => PostModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<PostModel> getPost(String id) async {
    final response = await _dio.get('${ApiEndpoints.posts}/$id');
    return PostModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<PostModel> createPost(CreatePostDto dto) async {
    final response = await _dio.post(
      ApiEndpoints.posts,
      data: dto.toJson(),
    );
    return PostModel.fromJson(response.data as Map<String, dynamic>);
  }
}
```

---

## Error Handling

### Custom Exceptions

```dart
// core/errors/exceptions.dart
sealed class AppException implements Exception {
  const AppException({required this.message, this.statusCode});
  final String message;
  final int? statusCode;
}

class ServerException extends AppException {
  const ServerException({required super.message, super.statusCode});
}

class NetworkException extends AppException {
  const NetworkException() : super(message: 'No internet connection');
}

class UnauthorizedException extends AppException {
  const UnauthorizedException() : super(message: 'Unauthorized', statusCode: 401);
}

class NotFoundException extends AppException {
  const NotFoundException({required super.message}) : super(statusCode: 404);
}

class ValidationException extends AppException {
  const ValidationException({required super.message, required this.errors})
      : super(statusCode: 422);
  final Map<String, List<String>> errors;
}
```

### DioException to AppException Mapping

```dart
// core/network/error_handler.dart
AppException handleDioException(DioException e) {
  return switch (e.type) {
    DioExceptionType.connectionError => const NetworkException(),
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout =>
      const ServerException(message: 'Request timed out'),
    DioExceptionType.badResponse => _handleResponseError(e.response!),
    _ => ServerException(message: e.message ?? 'Unknown error'),
  };
}

AppException _handleResponseError(Response response) {
  final data = response.data;
  final message = data is Map ? data['message'] as String? ?? 'Server error' : 'Server error';

  return switch (response.statusCode) {
    401 => const UnauthorizedException(),
    404 => NotFoundException(message: message),
    422 => ValidationException(
        message: message,
        errors: (data['errors'] as Map<String, dynamic>?)
                ?.map((k, v) => MapEntry(k, List<String>.from(v as List))) ??
            {},
      ),
    _ => ServerException(message: message, statusCode: response.statusCode),
  };
}
```

### In Repository

```dart
Future<Post> getPost(String id) async {
  try {
    final model = await _remoteDataSource.getPost(id);
    return model;
  } on DioException catch (e) {
    throw handleDioException(e);
  }
}
```

### AsyncValue Error Display

```dart
usersAsync.when(
  data: (users) => UserList(users: users),
  loading: () => const SkeletonList(),
  error: (error, _) {
    final message = switch (error) {
      NetworkException() => 'No internet connection. Pull to refresh.',
      UnauthorizedException() => 'Session expired. Please login again.',
      ServerException(message: final msg) => msg,
      _ => 'Something went wrong',
    };
    return ErrorView(message: message, onRetry: () => ref.invalidate(usersProvider));
  },
),
```

---

## JSON Serialization

### json_serializable (recommended for models)

```dart
import 'package:json_annotation/json_annotation.dart';

part 'post_model.g.dart';

@JsonSerializable(explicitToJson: true)
class PostModel {
  const PostModel({
    required this.id,
    required this.title,
    required this.body,
    required this.author,
    required this.createdAt,
    this.imageUrl,
  });

  final String id;
  final String title;
  final String body;
  final UserModel author;
  @JsonKey(name: 'created_at')
  final DateTime createdAt;
  @JsonKey(name: 'image_url')
  final String? imageUrl;

  factory PostModel.fromJson(Map<String, dynamic> json) =>
      _$PostModelFromJson(json);

  Map<String, dynamic> toJson() => _$PostModelToJson(this);
}
```

### Custom Converters

```dart
// Enum with custom JSON value
@JsonEnum(valueField: 'value')
enum Status {
  active('active'),
  inactive('inactive'),
  banned('banned');

  const Status(this.value);
  final String value;
}

// Custom DateTime converter
class UnixTimestampConverter implements JsonConverter<DateTime, int> {
  const UnixTimestampConverter();

  @override
  DateTime fromJson(int json) => DateTime.fromMillisecondsSinceEpoch(json * 1000);

  @override
  int toJson(DateTime object) => object.millisecondsSinceEpoch ~/ 1000;
}

// Usage
@JsonSerializable()
class EventModel {
  @UnixTimestampConverter()
  final DateTime timestamp;
  // ...
}
```

---

## File Upload & Download

### Upload File (FormData)

```dart
Future<String> uploadAvatar(File file) async {
  final fileName = path.basename(file.path);
  final formData = FormData.fromMap({
    'file': await MultipartFile.fromFile(
      file.path,
      filename: fileName,
      contentType: MediaType('image', 'jpeg'),
    ),
  });

  final response = await _dio.post(
    '/upload/avatar',
    data: formData,
    onSendProgress: (sent, total) {
      final progress = sent / total;
      // Update progress state
    },
  );
  return response.data['url'] as String;
}
```

### Download File with Progress

```dart
Future<File> downloadFile(String url, String savePath) async {
  await _dio.download(
    url,
    savePath,
    onReceiveProgress: (received, total) {
      if (total != -1) {
        final progress = received / total;
        // Update download progress
      }
    },
    options: Options(
      responseType: ResponseType.bytes,
      followRedirects: true,
    ),
  );
  return File(savePath);
}
```

---

## GraphQL

```yaml
dependencies:
  graphql_flutter: ^5.1.2
```

```dart
// Setup client
ValueNotifier<GraphQLClient> clientNotifier = ValueNotifier(
  GraphQLClient(
    link: AuthLink(
      getToken: () async => 'Bearer ${await getToken()}',
    ).concat(HttpLink('https://api.example.com/graphql')),
    cache: GraphQLCache(store: HiveStore()),
  ),
);

// Wrap app
GraphQLProvider(
  client: clientNotifier,
  child: const MyApp(),
)

// Query
Query(
  options: QueryOptions(
    document: gql(r'''
      query GetPosts($page: Int!) {
        posts(page: $page) {
          id
          title
          author { name }
        }
      }
    '''),
    variables: {'page': 1},
  ),
  builder: (result, {fetchMore, refetch}) {
    if (result.isLoading) return const CircularProgressIndicator();
    if (result.hasException) return Text(result.exception.toString());
    final posts = result.data?['posts'] as List;
    return PostList(posts: posts);
  },
)

// Mutation
Mutation(
  options: MutationOptions(
    document: gql(r'''
      mutation CreatePost($input: CreatePostInput!) {
        createPost(input: $input) { id title }
      }
    '''),
    onCompleted: (data) => context.pop(),
  ),
  builder: (runMutation, result) {
    return ElevatedButton(
      onPressed: result?.isLoading == true
          ? null
          : () => runMutation({'input': {'title': title, 'body': body}}),
      child: const Text('Create Post'),
    );
  },
)
```

---

## WebSockets & SSE

### WebSocket with web_socket_channel

```dart
import 'package:web_socket_channel/web_socket_channel.dart';

class WebSocketService {
  WebSocketChannel? _channel;
  StreamController<dynamic>? _controller;

  Stream<dynamic> get messageStream => _controller!.stream;

  void connect(String url, {String? token}) {
    _controller = StreamController.broadcast();
    _channel = WebSocketChannel.connect(
      Uri.parse(url),
      protocols: token != null ? ['Bearer_$token'] : null,
    );

    _channel!.stream.listen(
      (message) => _controller!.add(message),
      onError: (error) => _controller!.addError(error),
      onDone: () {
        _controller!.close();
        // Reconnect logic
      },
    );
  }

  void send(Map<String, dynamic> data) {
    _channel?.sink.add(jsonEncode(data));
  }

  void disconnect() {
    _channel?.sink.close();
    _controller?.close();
  }
}
```

### Riverpod WebSocket Provider

```dart
@riverpod
Stream<ChatMessage> chatMessages(ChatMessagesRef ref, String roomId) async* {
  final wsService = ref.watch(webSocketServiceProvider);
  wsService.connect('wss://api.example.com/ws/chat/$roomId');
  ref.onDispose(wsService.disconnect);

  await for (final raw in wsService.messageStream) {
    yield ChatMessage.fromJson(jsonDecode(raw as String));
  }
}
```

---

## Connectivity Handling

```yaml
dependencies:
  connectivity_plus: ^5.0.2
```

```dart
@Riverpod(keepAlive: true)
Stream<ConnectivityResult> connectivity(ConnectivityRef ref) {
  return Connectivity().onConnectivityChanged;
}

@riverpod
bool isOnline(IsOnlineRef ref) {
  final result = ref.watch(connectivityProvider).valueOrNull;
  return result != null && result != ConnectivityResult.none;
}

// In repository — offline-first pattern
Future<List<Post>> getPosts() async {
  final isOnline = ref.read(isOnlineProvider);
  if (!isOnline) {
    final cached = await _localDataSource.getCachedPosts();
    if (cached.isNotEmpty) return cached;
    throw const NetworkException();
  }

  final posts = await _remoteDataSource.getPosts();
  await _localDataSource.cachePosts(posts);
  return posts;
}
```

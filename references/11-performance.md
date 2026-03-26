# Flutter Performance Optimization

## Table of Contents
1. [Performance Principles](#performance-principles)
2. [Build Method Optimization](#build-method-optimization)
3. [List Performance](#list-performance)
4. [Image Optimization](#image-optimization)
5. [Isolates & Compute](#isolates--compute)
6. [Memory Management](#memory-management)
7. [Profiling Tools](#profiling-tools)
8. [Platform-Specific Optimizations](#platform-specific-optimizations)

---

## Performance Principles

**Target**: 60fps (16ms per frame) on mid-range devices. 120fps on high-refresh displays.

**Three types of jank** to avoid:
1. **Raster jank** — GPU can't render in time (expensive paint/shaders)
2. **UI jank** — Dart VM can't build in time (heavy `build()` methods)
3. **Shader jank** — First time a shader is compiled (warm up shaders)

**Profile mode is the only truthful mode**:
```bash
flutter run --profile    # Real performance numbers
# NEVER trust debug mode for performance — it's 2-10x slower
```

---

## Build Method Optimization

### Extract Widgets — Don't Extract Methods

```dart
// ❌ BAD — private method, entire parent rebuilds trigger this rebuild
Widget _buildHeader() {
  return Column(children: [...]);
}

// ✅ GOOD — separate widget with its own BuildContext and rebuild scope
class _Header extends StatelessWidget {
  const _Header();
  @override
  Widget build(BuildContext context) => Column(children: [...]);
}
```

### const Constructors

```dart
// ❌ Creates new object every frame
return Container(
  decoration: BoxDecoration(color: Colors.blue),  // New BoxDecoration each build
  child: Text('Hello', style: TextStyle(fontSize: 16)),  // New TextStyle each build
);

// ✅ Compile-time constants — never recreated
return const ColoredBox(
  color: Colors.blue,
  child: Text('Hello', style: TextStyle(fontSize: 16)),
);
```

### RepaintBoundary — Isolate Expensive Widgets

```dart
// Prevents the animated widget from triggering repaints in surrounding tree
RepaintBoundary(
  child: AnimatedWidget(animation: _controller),
)

// Also useful for complex static widgets surrounded by frequently-updating content
RepaintBoundary(
  child: ExpensiveChart(data: chartData),
)
```

### Selector and select() — Targeted Rebuilds

```dart
// ❌ Rebuilds whenever ANY user property changes
final user = ref.watch(userProvider);
return Text(user.name);

// ✅ Rebuilds ONLY when name changes
final name = ref.watch(userProvider.select((u) => u.name));
return Text(name);
```

### Avoid Rebuilding Expensive Subtrees

```dart
// ✅ Pass static child into AnimatedBuilder — not rebuilt on each frame
AnimatedBuilder(
  animation: _controller,
  builder: (context, child) {
    return Transform.rotate(
      angle: _controller.value * 2 * pi,
      child: child,  // 'child' is the pre-built subtree below
    );
  },
  child: const ExpensiveStaticWidget(),  // Only built once
)
```

### AutomaticKeepAlive for Tabs

```dart
class _FeedTabState extends State<FeedTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;  // Prevents dispose when tab switches

  @override
  Widget build(BuildContext context) {
    super.build(context);  // Required call
    return const FeedList();
  }
}
```

---

## List Performance

### Always Use ListView.builder / SliverList.builder

```dart
// ❌ Creates all items at once
ListView(children: items.map((i) => ItemTile(item: i)).toList())

// ✅ Lazy — only builds visible items
ListView.builder(
  itemCount: items.length,
  // Hint Flutter about item height for faster scroll position calculation
  itemExtent: 80,  // if all items are same height
  // OR
  prototypeItem: const ItemTile(item: placeholderItem),  // let Flutter measure
  itemBuilder: (context, index) => ItemTile(item: items[index]),
)
```

### Cache Extent — Preload Just-Off-Screen Items

```dart
ListView.builder(
  cacheExtent: 500,  // Prerender 500 logical pixels off-screen (default: 250)
  itemCount: items.length,
  itemBuilder: (_, i) => ItemTile(item: items[i]),
)
```

### Avoid addAutomaticKeepAlives in Lists

```dart
ListView.builder(
  addAutomaticKeepAlives: false,  // Don't keep disposed items alive
  addRepaintBoundaries: true,     // Isolate each item's repaint
  itemCount: items.length,
  itemBuilder: (_, i) => ItemTile(item: items[i]),
)
```

### Pagination

```dart
@riverpod
class PaginatedPostsNotifier extends _$PaginatedPostsNotifier {
  static const _pageSize = 20;
  final List<Post> _posts = [];
  int _page = 0;
  bool _hasMore = true;

  @override
  Future<List<Post>> build() async {
    return _fetchNextPage();
  }

  Future<void> fetchMore() async {
    if (!_hasMore || state.isLoading) return;
    state = const AsyncLoading();
    final newPosts = await _fetchNextPage();
    state = AsyncData([..._posts, ...newPosts]);
  }

  Future<List<Post>> _fetchNextPage() async {
    final posts = await ref.read(postRepositoryProvider).getPosts(
      page: _page,
      pageSize: _pageSize,
    );
    _posts.addAll(posts);
    _page++;
    _hasMore = posts.length == _pageSize;
    return _posts;
  }
}

// In widget — detect scroll near bottom
NotificationListener<ScrollNotification>(
  onNotification: (notification) {
    if (notification is ScrollEndNotification) {
      final metrics = notification.metrics;
      if (metrics.pixels >= metrics.maxScrollExtent * 0.8) {
        ref.read(paginatedPostsNotifierProvider.notifier).fetchMore();
      }
    }
    return false;
  },
  child: ListView.builder(...),
)
```

---

## Image Optimization

### Resize Before Display

```dart
// ❌ Downloads full-res image and downsamples in Dart
Image.network('https://example.com/image.jpg')

// ✅ Let the network serve correct size
Image.network(
  'https://example.com/image.jpg?w=400&h=400',  // CDN resize params
  width: 200,
  height: 200,
  fit: BoxFit.cover,
  // Decode image at correct size to save memory
  cacheWidth: 400,   // 2x for high-DPI (logical * devicePixelRatio)
  cacheHeight: 400,
)
```

### Cached Network Images

```yaml
dependencies:
  cached_network_image: ^3.3.1
```

```dart
CachedNetworkImage(
  imageUrl: user.avatarUrl,
  width: 48,
  height: 48,
  memCacheWidth: 96,   // 2x for high-DPI
  memCacheHeight: 96,
  fit: BoxFit.cover,
  placeholder: (_, __) => const CircleShimmer(),
  errorWidget: (_, __, ___) => const DefaultAvatar(),
)
```

### Preload Images

```dart
// Preload an image before navigation
@override
void didChangeDependencies() {
  super.didChangeDependencies();
  precacheImage(NetworkImage(nextScreen.heroImageUrl), context);
}
```

---

## Isolates & Compute

Heavy computation on the main isolate causes jank. Offload to `compute()` or explicit `Isolate`.

### compute() — Simple Background Work

```dart
// ❌ Parses large JSON on main thread — causes jank
Future<List<Product>> fetchProducts() async {
  final response = await dio.get('/products');
  return (response.data as List)
      .map((e) => Product.fromJson(e))
      .toList();  // Heavy parsing blocks UI
}

// ✅ Parse in a background isolate
Future<List<Product>> fetchProducts() async {
  final response = await dio.get('/products');
  return compute(_parseProducts, response.data as List<dynamic>);
}

// Must be a top-level function (not a closure or method)
List<Product> _parseProducts(List<dynamic> data) {
  return data.map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
}
```

### Flutter Isolates for Long-Running Work

```dart
class ImageProcessor {
  static Future<Uint8List> processImage(Uint8List imageBytes) async {
    final receivePort = ReceivePort();
    await Isolate.spawn(_processInIsolate, [receivePort.sendPort, imageBytes]);
    return await receivePort.first as Uint8List;
  }

  static void _processInIsolate(List<dynamic> args) {
    final sendPort = args[0] as SendPort;
    final bytes = args[1] as Uint8List;
    // Heavy image processing...
    final processed = _applyFilters(bytes);
    sendPort.send(processed);
  }
}
```

### When to Use compute() vs Isolate

| compute() | Explicit Isolate |
|-----------|-----------------|
| One-shot task | Long-running or repeated |
| Simple input/output | Bidirectional communication |
| Auto cleanup | Manual lifecycle management |

---

## Memory Management

### Dispose Everything

```dart
class _MyState extends State<My> {
  // Controllers
  late final TextEditingController _controller = TextEditingController();
  late final AnimationController _animController;
  late final ScrollController _scrollController = ScrollController();

  // Subscriptions
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: 300.ms);
    _sub = someStream.listen((_) {});
  }

  @override
  void dispose() {
    _controller.dispose();
    _animController.dispose();
    _scrollController.dispose();
    _sub?.cancel();
    super.dispose();
  }
}
```

### Image Cache Size

```dart
// Adjust based on app's image usage
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Limit image cache (default: 100MB)
  PaintingBinding.instance.imageCache.maximumSizeBytes = 50 * 1024 * 1024; // 50MB

  runApp(const ProviderScope(child: MyApp()));
}
```

### Avoid Retaining Large Objects

```dart
// ❌ Entire list retained in closure
final items = await fetchLargeList();
ref.listen(someProvider, (_, __) {
  print(items.length);  // items captured in closure, never GC'd
});

// ✅ Pass only what you need
final count = items.length;
ref.listen(someProvider, (_, __) => print(count));
```

---

## Profiling Tools

### Flutter DevTools

```bash
flutter run --profile
# Then open DevTools URL from terminal
```

**Key DevTools panels**:
- **Performance**: Frame timing, jank detection, widget rebuild counts
- **Memory**: Heap snapshots, leak detection
- **Widget Inspector**: Widget tree, repaint highlights

### Enable Repaint Rainbow

```dart
// Wrap app to visualize repaints (every repaint changes border color)
import 'package:flutter/rendering.dart';

void main() {
  debugRepaintRainbowEnabled = true;  // In development only
  runApp(const MyApp());
}
```

### Performance Overlay

```dart
MaterialApp(
  showPerformanceOverlay: kDebugMode && _showOverlay,
  // Shows GPU and UI thread usage in real time
)
```

### Timeline Tracing

```dart
import 'dart:developer' as developer;

Future<void> _expensiveOperation() async {
  developer.Timeline.startSync('ExpensiveOp');
  try {
    await _doWork();
  } finally {
    developer.Timeline.finishSync();
  }
}
```

---

## Platform-Specific Optimizations

### Shader Warm-Up (Reduces First-Frame Jank)

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Warm up shaders before first render
  final shaderWarmUp = const DefaultShaderWarmUp();
  await shaderWarmUp.warmUpOnCanvas(
    PictureRecorder().beginRecording(Rect.largest),
  );

  runApp(const MyApp());
}
```

### Android App Bundle vs APK

```bash
# App Bundle — smaller downloads (Google Play handles ABI/density splits)
flutter build appbundle --release

# Single APK for direct install
flutter build apk --split-per-abi --release
```

### iOS Build Optimization

```bash
# Archive for App Store
flutter build ipa --release

# Enable Bitcode (deprecated in Xcode 14+, skip)
# Use tree shaking (enabled by default in release mode)
```

### Tree Shaking & Deferred Loading

```dart
// Deferred imports — loads code on demand (web only)
import 'package:my_app/features/heavy_feature/heavy_screen.dart' deferred as heavy;

// Load when needed
await heavy.loadLibrary();
final screen = heavy.HeavyScreen();
```

# Flutter Navigation & Routing

## Table of Contents
1. [Navigation Decision Guide](#navigation-decision-guide)
2. [GoRouter — Recommended](#gorouter--recommended)
3. [Route Guards & Redirects](#route-guards--redirects)
4. [Deep Linking](#deep-linking)
5. [Nested Navigation & Shell Routes](#nested-navigation--shell-routes)
6. [Navigator 2.0 (Manual)](#navigator-20-manual)
7. [Navigator 1.0 (Legacy)](#navigator-10-legacy)
8. [Passing Data Between Routes](#passing-data-between-routes)

---

## Navigation Decision Guide

```
New project?
└─ Use GoRouter (declarative, deep linking, web support)

Existing project using Navigator 1.0?
└─ Keep for simple flows, migrate complex flows to GoRouter

Need bottom nav + persistent state per tab?
└─ GoRouter with ShellRoute

Need nested navigators (onboarding wizard)?
└─ GoRouter with nested StatefulShellRoute

Web app with URL bar?
└─ GoRouter — critical for URL management
```

---

## GoRouter — Recommended

```yaml
dependencies:
  go_router: ^13.2.0
```

### Basic Setup

```dart
// core/router/app_router.dart
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

@riverpod
GoRouter appRouter(AppRouterRef ref) {
  // Watch auth state for redirect
  final authState = ref.watch(currentUserProvider);

  return GoRouter(
    initialLocation: '/home',
    debugLogDiagnostics: kDebugMode,
    redirect: (context, state) {
      final isAuthenticated = authState.valueOrNull != null;
      final isLoggingIn = state.matchedLocation == '/login';

      if (!isAuthenticated && !isLoggingIn) return '/login';
      if (isAuthenticated && isLoggingIn) return '/home';
      return null; // No redirect
    },
    routes: [
      GoRoute(
        path: '/login',
        name: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(
            path: '/home',
            name: RouteNames.home,
            builder: (context, state) => const HomeScreen(),
            routes: [
              GoRoute(
                path: 'post/:id',
                name: RouteNames.postDetail,
                builder: (context, state) {
                  final id = state.pathParameters['id']!;
                  return PostDetailScreen(postId: id);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/profile',
            name: RouteNames.profile,
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/settings',
            name: RouteNames.settings,
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => NotFoundScreen(error: state.error),
  );
}
```

```dart
// core/router/route_names.dart
abstract final class RouteNames {
  static const login = 'login';
  static const home = 'home';
  static const postDetail = 'post-detail';
  static const profile = 'profile';
  static const settings = 'settings';
}
```

### Use in MaterialApp

```dart
class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      routerConfig: router,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
    );
  }
}
```

### Navigation Methods

```dart
// Push (adds to stack)
context.push('/profile');
context.pushNamed(RouteNames.profile);

// Go (replaces stack)
context.go('/home');
context.goNamed(RouteNames.home);

// Pop
context.pop();
context.pop(result); // Pop with result

// Replace current route
context.replace('/login');

// Push with path parameters
context.pushNamed(
  RouteNames.postDetail,
  pathParameters: {'id': postId},
);

// Go with query parameters
context.go('/home?tab=2');
context.goNamed(
  RouteNames.home,
  queryParameters: {'tab': '2'},
);

// Check if can pop
if (context.canPop()) context.pop();
```

### Reading Route Parameters

```dart
GoRoute(
  path: '/post/:id',
  builder: (context, state) {
    // Path parameter
    final id = state.pathParameters['id']!;
    // Query parameter
    final tab = state.uri.queryParameters['tab'];
    // Extra (arbitrary object passed via push)
    final post = state.extra as Post?;

    return PostDetailScreen(postId: id, initialTab: tab, cachedPost: post);
  },
),

// Navigate with extra object (not serialized — lost on deep link/refresh)
context.push('/post/123', extra: post);
```

---

## Route Guards & Redirects

```dart
// Multi-condition redirect
redirect: (context, state) {
  final authState = ref.read(currentUserProvider);
  final onboardingComplete = ref.read(onboardingProvider);

  // Auth guard
  final publicRoutes = ['/login', '/register', '/forgot-password'];
  final isPublicRoute = publicRoutes.contains(state.matchedLocation);

  if (authState.isLoading) return null; // Wait

  final isAuthenticated = authState.valueOrNull != null;

  if (!isAuthenticated && !isPublicRoute) {
    // Save intended destination for redirect after login
    return '/login?redirect=${Uri.encodeComponent(state.uri.toString())}';
  }

  if (isAuthenticated && !onboardingComplete && state.matchedLocation != '/onboarding') {
    return '/onboarding';
  }

  if (isAuthenticated && isPublicRoute) {
    return '/home';
  }

  return null;
},
```

### Per-Route Redirect

```dart
GoRoute(
  path: '/admin',
  redirect: (context, state) {
    final role = ref.read(userRoleProvider);
    if (role != UserRole.admin) return '/home';
    return null;
  },
  builder: (context, state) => const AdminScreen(),
),
```

---

## Deep Linking

### Android — AndroidManifest.xml

```xml
<activity android:name=".MainActivity" ...>
  <intent-filter android:autoVerify="true">
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="https" android:host="example.com" android:pathPrefix="/app" />
  </intent-filter>
  <!-- Custom scheme -->
  <intent-filter>
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="myapp" />
  </intent-filter>
</activity>
```

### iOS — Info.plist

```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLName</key>
    <string>com.example.myapp</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>myapp</string>
    </array>
  </dict>
</array>
<!-- Universal Links -->
<key>com.apple.developer.associated-domains</key>
<array>
  <string>applinks:example.com</string>
</array>
```

### GoRouter handles deep links automatically when routes match URL structure.

```dart
// GoRouter deep link config
GoRouter(
  // For custom scheme: myapp://
  // For universal links: https://example.com/
  initialLocation: '/',
  routes: [
    GoRoute(path: '/product/:id', ...),  // Handles myapp://product/123
  ],
)
```

---

## Nested Navigation & Shell Routes

### Bottom Navigation with Persistent State (StatefulShellRoute)

```dart
StatefulShellRoute.indexedStack(
  builder: (context, state, navigationShell) {
    return BottomNavScaffold(navigationShell: navigationShell);
  },
  branches: [
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, __) => const HomeScreen(),
          routes: [
            GoRoute(
              path: 'post/:id',
              builder: (context, state) =>
                  PostDetailScreen(postId: state.pathParameters['id']!),
            ),
          ],
        ),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '/explore',
          builder: (_, __) => const ExploreScreen(),
        ),
      ],
    ),
    StatefulShellBranch(
      routes: [
        GoRoute(
          path: '/profile',
          builder: (_, __) => const ProfileScreen(),
        ),
      ],
    ),
  ],
),
```

```dart
class BottomNavScaffold extends StatelessWidget {
  const BottomNavScaffold({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          // Keep position when re-selecting same tab
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.explore), label: 'Explore'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
```

---

## Navigator 2.0 (Manual)

Only use if GoRouter doesn't cover your case. Rarely needed.

```dart
// Custom RouterDelegate — complex, avoid unless necessary
class AppRouterDelegate extends RouterDelegate<AppRoute>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<AppRoute> {
  // Implementation involves managing a page stack manually
  // Prefer GoRouter instead
}
```

---

## Navigator 1.0 (Legacy)

Use only in simple apps with no deep linking requirement.

```dart
// Push
Navigator.of(context).push(
  MaterialPageRoute(builder: (_) => const DetailScreen()),
);

// Push and get result
final result = await Navigator.of(context).push<String>(
  MaterialPageRoute(builder: (_) => const InputScreen()),
);

// Pop with result
Navigator.of(context).pop('user input here');

// Push named (requires routes in MaterialApp)
Navigator.of(context).pushNamed('/detail', arguments: {'id': '123'});

// Replace
Navigator.of(context).pushReplacementNamed('/home');

// Clear stack and go
Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);

// Custom transition
Navigator.of(context).push(
  PageRouteBuilder(
    pageBuilder: (_, animation, __) => const DetailScreen(),
    transitionsBuilder: (_, animation, __, child) {
      return FadeTransition(opacity: animation, child: child);
    },
    transitionDuration: const Duration(milliseconds: 300),
  ),
);
```

---

## Passing Data Between Routes

### GoRouter Approach (Type-safe with extra)

```dart
// Define typed route extra
class PostDetailRouteArgs {
  const PostDetailRouteArgs({required this.postId, this.cachedPost});
  final String postId;
  final Post? cachedPost;
}

// Navigate
context.push(
  '/post/123',
  extra: const PostDetailRouteArgs(postId: '123', cachedPost: post),
);

// Receive
GoRoute(
  path: '/post/:id',
  builder: (context, state) {
    final args = state.extra as PostDetailRouteArgs?;
    final id = args?.postId ?? state.pathParameters['id']!;
    return PostDetailScreen(postId: id, cachedPost: args?.cachedPost);
  },
)
```

### Returning Data from a Route

```dart
// From calling screen
final result = await context.push<bool>('/confirm');
if (result == true) {
  // User confirmed
}

// In confirm screen
ElevatedButton(
  onPressed: () => context.pop(true),
  child: const Text('Confirm'),
)
```

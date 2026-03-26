# Flutter State Management

## Table of Contents
1. [State Management Decision Guide](#state-management-decision-guide)
2. [Riverpod — Recommended Default](#riverpod--recommended-default)
3. [BLoC Pattern](#bloc-pattern)
4. [Provider (Legacy)](#provider-legacy)
5. [setState & ValueNotifier](#setstate--valuenotifier)
6. [Comparison Table](#comparison-table)

---

## State Management Decision Guide

```
What kind of state?
│
├─ Local UI state (form field, toggle, tab index)?
│   └─ StatefulWidget + setState, or ValueNotifier
│
├─ Async data from API or database?
│   └─ Riverpod AsyncNotifierProvider or StreamProvider
│
├─ Global app state (auth, theme, cart)?
│   └─ Riverpod — global NotifierProvider
│
├─ Complex event-driven flows (e.g., multi-step checkout)?
│   └─ BLoC with explicit events and states
│
├─ Existing codebase already uses Provider?
│   └─ Keep Provider, migrate feature-by-feature to Riverpod
│
└─ New project, team familiar with MVVM?
    └─ Riverpod with NotifierProvider (clearest MVVM mapping)
```

---

## Riverpod — Recommended Default

### Setup

```yaml
dependencies:
  flutter_riverpod: ^2.5.1
  riverpod_annotation: ^2.3.5

dev_dependencies:
  riverpod_generator: ^2.4.3
  build_runner: ^2.4.9
```

```dart
// main.dart — wrap entire app
void main() {
  runApp(const ProviderScope(child: MyApp()));
}
```

### Provider Types Quick Reference

| Provider | Use For | Returns |
|----------|---------|---------|
| `@riverpod` (function) | Computed/derived values, services | Any value |
| `NotifierProvider` | Mutable synchronous state | Notifier |
| `AsyncNotifierProvider` | Mutable async state | AsyncNotifier |
| `StreamProvider` | Real-time streams | AsyncValue<T> |
| `FutureProvider` | One-shot async fetch | AsyncValue<T> |
| `StateProvider` | Simple primitive state | T |

### Simple Provider (Computed/Service)

```dart
// providers/dio_provider.dart
@riverpod
Dio dioClient(DioClientRef ref) {
  final dio = Dio(BaseOptions(baseUrl: Env.apiBaseUrl));
  dio.interceptors.add(AuthInterceptor(ref));
  return dio;
}
```

### NotifierProvider — Synchronous Mutable State

```dart
// Generated code approach (recommended)
part 'counter_provider.g.dart';

@riverpod
class Counter extends _$Counter {
  @override
  int build() => 0;    // Initial state

  void increment() => state++;
  void decrement() => state--;
  void reset() => state = 0;
}
```

### AsyncNotifierProvider — Async Mutable State

```dart
part 'users_provider.g.dart';

@riverpod
class UsersNotifier extends _$UsersNotifier {
  @override
  Future<List<User>> build() async {
    // Called on first watch + after invalidate
    return ref.watch(userRepositoryProvider).getUsers();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(userRepositoryProvider).getUsers());
  }

  Future<void> deleteUser(String id) async {
    // Optimistic update
    final previous = state;
    state = AsyncData(
      state.valueOrNull?.where((u) => u.id != id).toList() ?? [],
    );
    try {
      await ref.read(userRepositoryProvider).deleteUser(id);
    } catch (e, st) {
      state = previous; // Rollback
      rethrow;
    }
  }
}
```

### StreamProvider — Real-time Data

```dart
@riverpod
Stream<User?> currentUser(CurrentUserRef ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
}
```

### Consuming Providers in Widgets

```dart
// ConsumerWidget — for entire widget depends on provider
class UserListScreen extends ConsumerWidget {
  const UserListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(usersNotifierProvider);

    return usersAsync.when(
      data: (users) => ListView.builder(
        itemCount: users.length,
        itemBuilder: (_, i) => UserTile(user: users[i]),
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Error: $error')),
    );
  }
}

// Consumer — for part of widget tree
class MyScreen extends StatelessWidget {
  const MyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Consumer(
          builder: (context, ref, _) {
            final name = ref.watch(userProvider.select((u) => u.name));
            return Text(name);
          },
        ),
      ),
      body: const _Body(),
    );
  }
}
```

### Select — Prevent Unnecessary Rebuilds

```dart
// Only rebuilds when user's name changes, not any other field
final userName = ref.watch(userProvider.select((user) => user.name));

// Only rebuilds when list length changes
final count = ref.watch(usersProvider.select((users) => users.length));
```

### Family — Parameterized Providers

```dart
@riverpod
Future<Post> post(PostRef ref, String postId) async {
  return ref.watch(postRepositoryProvider).getPost(postId);
}

// Usage
final post = ref.watch(postProvider('post-123'));
```

### Provider Lifecycle & Disposal

```dart
@Riverpod(keepAlive: true)  // Never disposed — for global singletons
class AuthNotifier extends _$AuthNotifier { ... }

// Default: providers are disposed when last subscriber leaves
// keepAlive: false (default) — good for screen-level state

// Manual invalidation
ref.invalidate(usersNotifierProvider);  // Forces rebuild/refetch
ref.refresh(usersNotifierProvider);     // Invalidate + immediately start new computation
```

### Side Effects & ref.listen

```dart
// In widget build
ref.listen<AsyncValue<User>>(
  authNotifierProvider,
  (previous, next) {
    next.whenOrNull(
      error: (error, _) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      },
    );
  },
);

// Navigate on auth change
ref.listen(currentUserProvider, (_, next) {
  next.whenData((user) {
    if (user == null) {
      context.go('/login');
    } else {
      context.go('/home');
    }
  });
});
```

### Testing Riverpod Providers

```dart
void main() {
  test('UsersNotifier loads users', () async {
    final container = ProviderContainer(
      overrides: [
        userRepositoryProvider.overrideWith(
          (ref) => MockUserRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);

    // Await the initial async build
    final result = await container.read(usersNotifierProvider.future);
    expect(result, isA<List<User>>());
  });
}
```

---

## BLoC Pattern

Use BLoC when: complex event-driven flows, team is familiar, or need strict event/state separation.

```yaml
dependencies:
  flutter_bloc: ^8.1.5
  equatable: ^2.0.5  # For value equality on events/states
```

### Sealed States + Events (Dart 3)

```dart
// bloc/auth_event.dart
sealed class AuthEvent {
  const AuthEvent();
}

class SignInRequested extends AuthEvent {
  const SignInRequested({required this.email, required this.password});
  final String email;
  final String password;
}

class SignOutRequested extends AuthEvent {
  const SignOutRequested();
}

// bloc/auth_state.dart
sealed class AuthState {
  const AuthState();
}

class AuthInitial extends AuthState { const AuthInitial(); }
class AuthLoading extends AuthState { const AuthLoading(); }
class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user);
  final User user;
}
class AuthUnauthenticated extends AuthState { const AuthUnauthenticated(); }
class AuthError extends AuthState {
  const AuthError(this.message);
  final String message;
}
```

### BLoC Implementation

```dart
// bloc/auth_bloc.dart
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required this.signInUseCase, required this.signOutUseCase})
      : super(const AuthInitial()) {
    on<SignInRequested>(_onSignInRequested);
    on<SignOutRequested>(_onSignOutRequested);
  }

  final SignInUseCase signInUseCase;
  final SignOutUseCase signOutUseCase;

  Future<void> _onSignInRequested(
    SignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final user = await signInUseCase(
        email: event.email,
        password: event.password,
      );
      emit(AuthAuthenticated(user));
    } on ServerFailure catch (e) {
      emit(AuthError(e.message));
    } catch (_) {
      emit(const AuthError('An unexpected error occurred'));
    }
  }

  Future<void> _onSignOutRequested(
    SignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await signOutUseCase();
    emit(const AuthUnauthenticated());
  }
}
```

### BLoC in Widget

```dart
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AuthBloc(
        signInUseCase: context.read<SignInUseCase>(),
        signOutUseCase: context.read<SignOutUseCase>(),
      ),
      child: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthAuthenticated) {
            context.go('/home');
          } else if (state is AuthError) {
            ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.message)));
          }
        },
        builder: (context, state) {
          return Scaffold(
            body: switch (state) {
              AuthLoading() => const Center(child: CircularProgressIndicator()),
              _ => LoginForm(
                  onSubmit: (email, password) {
                    context.read<AuthBloc>().add(
                      SignInRequested(email: email, password: password),
                    );
                  },
                ),
            },
          );
        },
      ),
    );
  }
}
```

### Cubit — Simplified BLoC (no events)

```dart
class CounterCubit extends Cubit<int> {
  CounterCubit() : super(0);

  void increment() => emit(state + 1);
  void decrement() => emit(state - 1);
}
```

---

## Provider (Legacy)

Keep using if already in codebase. Migrate to Riverpod for new features.

```dart
// ChangeNotifier approach
class CartNotifier extends ChangeNotifier {
  final List<CartItem> _items = [];
  List<CartItem> get items => List.unmodifiable(_items);
  int get totalCount => _items.fold(0, (sum, item) => sum + item.quantity);

  void addItem(Product product) {
    final existing = _items.indexWhere((i) => i.product.id == product.id);
    if (existing >= 0) {
      _items[existing] = _items[existing].copyWith(
        quantity: _items[existing].quantity + 1,
      );
    } else {
      _items.add(CartItem(product: product, quantity: 1));
    }
    notifyListeners();
  }
}

// Provide at app level
ChangeNotifierProvider<CartNotifier>(create: (_) => CartNotifier())

// Consume
final cart = context.watch<CartNotifier>();
final cart = context.read<CartNotifier>(); // No rebuild
```

---

## setState & ValueNotifier

### setState — Local UI Only

```dart
class _TabBarState extends State<TabBar> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: List.generate(
            widget.tabs.length,
            (i) => TextButton(
              onPressed: () => setState(() => _selectedIndex = i),
              child: Text(widget.tabs[i]),
            ),
          ),
        ),
        widget.children[_selectedIndex],
      ],
    );
  }
}
```

### ValueNotifier — Lightweight reactive state without rebuild scope issues

```dart
class _ExpandableCardState extends State<ExpandableCard> {
  final ValueNotifier<bool> _expanded = ValueNotifier(false);

  @override
  void dispose() {
    _expanded.dispose(); // ALWAYS dispose
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _expanded,
      builder: (context, expanded, child) {
        return Column(
          children: [
            GestureDetector(
              onTap: () => _expanded.value = !_expanded.value,
              child: child!, // Header never rebuilds — passed as child
            ),
            if (expanded) const _ExpandedContent(),
          ],
        );
      },
      child: const _CardHeader(), // Doesn't rebuild on value change
    );
  }
}
```

---

## Comparison Table

| | Riverpod | BLoC | Provider | setState |
|-|----------|------|----------|----------|
| **Learning curve** | Medium | High | Low | None |
| **Boilerplate** | Low (with generator) | High | Low | None |
| **Testability** | Excellent | Excellent | Good | Poor |
| **Code generation** | Yes (optional) | No | No | No |
| **Async support** | First-class | Manual | Manual | Manual |
| **DevTools support** | Yes | Yes | Basic | No |
| **Best for** | All new projects | Complex event-driven | Legacy / simple | Pure UI state |

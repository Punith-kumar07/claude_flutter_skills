# Flutter Testing

## Table of Contents
1. [Testing Strategy](#testing-strategy)
2. [Unit Tests](#unit-tests)
3. [Widget Tests](#widget-tests)
4. [Integration Tests](#integration-tests)
5. [Golden Tests](#golden-tests)
6. [Mocking](#mocking)
7. [Testing Riverpod Providers](#testing-riverpod-providers)
8. [Testing BLoC](#testing-bloc)
9. [Coverage & CI](#coverage--ci)

---

## Testing Strategy

```
Test Pyramid (Flutter)
│
├─ Integration Tests (5–10%)
│   └─ Full app flows on real device/emulator
│       Slow but highest confidence
│
├─ Widget Tests (30–40%)
│   └─ Individual screens and components in isolation
│       Uses flutter_test — no real device needed
│
└─ Unit Tests (50–60%)
    └─ Repositories, use cases, notifiers, utilities
        Fastest, most numerous
```

**Rule**: Unit test pure logic. Widget test user interactions. Integration test critical user journeys.

```yaml
dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^3.0.0
  mockito: ^5.4.4
  build_runner: ^2.4.9
  bloc_test: ^9.1.7
  riverpod_test: ^2.0.0   # or just use ProviderContainer directly
  network_image_mock: ^2.1.1
  patrol: ^3.6.0          # For integration tests
```

---

## Unit Tests

### Testing a Use Case

```dart
// test/features/auth/domain/usecases/sign_in_usecase_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';

import 'sign_in_usecase_test.mocks.dart';

@GenerateMocks([AuthRepository])
void main() {
  late SignInUseCase useCase;
  late MockAuthRepository mockRepository;

  setUp(() {
    mockRepository = MockAuthRepository();
    useCase = SignInUseCase(mockRepository);
  });

  group('SignInUseCase', () {
    const email = 'test@example.com';
    const password = 'password123';
    const user = User(id: '1', email: email, name: 'Test User');

    test('returns User on successful sign in', () async {
      when(mockRepository.signIn(email: email, password: password))
          .thenAnswer((_) async => user);

      final result = await useCase(email: email, password: password);

      expect(result, user);
      verify(mockRepository.signIn(email: email, password: password)).called(1);
    });

    test('propagates ServerFailure when repository throws', () async {
      when(mockRepository.signIn(email: email, password: password))
          .thenThrow(const ServerFailure(message: 'Invalid credentials'));

      expect(
        () => useCase(email: email, password: password),
        throwsA(isA<ServerFailure>()),
      );
    });

    test('propagates NetworkFailure when no internet', () async {
      when(mockRepository.signIn(email: email, password: password))
          .thenThrow(const NetworkFailure());

      expect(
        () => useCase(email: email, password: password),
        throwsA(isA<NetworkFailure>()),
      );
    });
  });
}
```

### Testing a Repository

```dart
@GenerateMocks([AuthRemoteDataSource, AuthLocalDataSource])
void main() {
  late AuthRepositoryImpl repository;
  late MockAuthRemoteDataSource mockRemote;
  late MockAuthLocalDataSource mockLocal;

  setUp(() {
    mockRemote = MockAuthRemoteDataSource();
    mockLocal = MockAuthLocalDataSource();
    repository = AuthRepositoryImpl(
      remoteDataSource: mockRemote,
      localDataSource: mockLocal,
    );
  });

  group('signIn', () {
    const model = UserModel(id: '1', email: 'a@a.com', name: 'A');

    test('caches user on success', () async {
      when(mockRemote.signIn(email: anyNamed('email'), password: anyNamed('password')))
          .thenAnswer((_) async => model);
      when(mockLocal.cacheUser(any)).thenAnswer((_) async {});

      await repository.signIn(email: 'a@a.com', password: 'pass');

      verify(mockLocal.cacheUser(model)).called(1);
    });

    test('falls back to cache on network error', () async {
      when(mockRemote.signIn(email: anyNamed('email'), password: anyNamed('password')))
          .thenThrow(const NetworkException());
      when(mockLocal.getCachedUser()).thenAnswer((_) async => model);

      final result = await repository.signIn(email: 'a@a.com', password: 'pass');

      expect(result, model);
    });

    test('throws NetworkFailure when no cache on network error', () async {
      when(mockRemote.signIn(email: anyNamed('email'), password: anyNamed('password')))
          .thenThrow(const NetworkException());
      when(mockLocal.getCachedUser()).thenAnswer((_) async => null);

      expect(
        () => repository.signIn(email: 'a@a.com', password: 'pass'),
        throwsA(isA<NetworkFailure>()),
      );
    });
  });
}
```

### Testing Utility Functions

```dart
void main() {
  group('Validators', () {
    group('email', () {
      test('returns null for valid email', () {
        expect(Validators.email('test@example.com'), isNull);
        expect(Validators.email('user.name+tag@sub.domain.co.uk'), isNull);
      });

      test('returns error for invalid email', () {
        expect(Validators.email(''), isNotNull);
        expect(Validators.email('notanemail'), isNotNull);
        expect(Validators.email('@nodomain.com'), isNotNull);
      });
    });
  });
}
```

---

## Widget Tests

### Testing a Screen

```dart
// test/features/auth/presentation/screens/login_screen_test.dart
void main() {
  group('LoginScreen', () {
    Widget buildScreen() {
      return ProviderScope(
        overrides: [
          authNotifierProvider.overrideWith(FakeAuthNotifier.new),
        ],
        child: const MaterialApp(home: LoginScreen()),
      );
    }

    testWidgets('shows email and password fields', (tester) async {
      await tester.pumpWidget(buildScreen());

      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
    });

    testWidgets('shows validation errors when submitting empty form', (tester) async {
      await tester.pumpWidget(buildScreen());

      await tester.tap(find.text('Login'));
      await tester.pump();

      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);
    });

    testWidgets('shows loading indicator during sign in', (tester) async {
      await tester.pumpWidget(buildScreen());

      await tester.enterText(find.byKey(const Key('email_field')), 'test@example.com');
      await tester.enterText(find.byKey(const Key('password_field')), 'password123');
      await tester.tap(find.text('Login'));
      await tester.pump();  // Trigger rebuild after tap

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('navigates to home on successful login', (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
          GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
        ],
        initialLocation: '/login',
      );

      await tester.pumpWidget(ProviderScope(
        overrides: [authNotifierProvider.overrideWith(FakeAuthNotifier.new)],
        child: MaterialApp.router(routerConfig: router),
      ));

      // Submit form
      await tester.enterText(find.byKey(const Key('email_field')), 'test@example.com');
      await tester.enterText(find.byKey(const Key('password_field')), 'password123');
      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle();  // Wait for navigation

      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });
}
```

### Useful Widget Test Helpers

```dart
// Find by key
find.byKey(const Key('my_widget'))
find.byKey(const ValueKey('item_0'))

// Find by type
find.byType(CircularProgressIndicator)
find.byType(ElevatedButton)

// Find by text
find.text('Submit')
find.textContaining('Error')

// Find by icon
find.byIcon(Icons.search)

// Find by semantics label (accessibility)
find.bySemanticsLabel('Close')

// Interactions
await tester.tap(find.byType(ElevatedButton));
await tester.longPress(find.byType(Card));
await tester.enterText(find.byType(TextField), 'hello');
await tester.drag(find.byType(ListView), const Offset(0, -500));
await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);

// Timing
await tester.pump();              // One frame
await tester.pump(Duration(milliseconds: 500)); // Specific duration
await tester.pumpAndSettle();     // Until no more frames (animations done)

// Network images — mock in tests
void main() {
  setUp(() => HttpOverrides.global = MockHttpOverrides());
}
```

---

## Integration Tests

### Setup

```dart
// integration_test/app_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:my_app/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('End-to-end tests', () {
    testWidgets('full login flow', (tester) async {
      app.main();
      await tester.pumpAndSettle();

      // Should start at login
      expect(find.text('Login'), findsOneWidget);

      // Enter credentials
      await tester.enterText(find.byKey(const Key('email_field')), 'user@test.com');
      await tester.enterText(find.byKey(const Key('password_field')), 'testpass123');
      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Should navigate to home
      expect(find.text('Home'), findsOneWidget);
    });
  });
}
```

```bash
# Run integration tests
flutter test integration_test/app_test.dart
# On specific device
flutter test integration_test/ -d emulator-5554
```

### Patrol — Better Integration Tests

```dart
// integration_test/app_test.dart
import 'package:patrol/patrol.dart';

void main() {
  patrolTest('logs in and views profile', ($) async {
    await $.pumpWidgetAndSettle(const MyApp());

    await $(#emailField).enterText('test@example.com');
    await $(#passwordField).enterText('password123');
    await $('Login').tap();

    await $.pumpAndSettle();

    await $('Profile').tap();
    expect($('John Doe'), findsOneWidget);

    // Native interactions
    await $.native.pressBack();
    await $.native.openNotifications();
  });
}
```

---

## Golden Tests

Screenshot regression testing — catch unexpected UI changes.

```dart
void main() {
  group('ProfileCard golden tests', () {
    testWidgets('renders correctly for standard user', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProfileCard(
              user: User(id: '1', name: 'Jane Doe', email: 'jane@example.com'),
            ),
          ),
        ),
      );

      await expectLater(
        find.byType(ProfileCard),
        matchesGoldenFile('goldens/profile_card_standard.png'),
      );
    });
  });
}
```

```bash
# Generate golden files (first time or when intentionally updating)
flutter test --update-goldens

# Run golden tests (compare against existing files)
flutter test
```

---

## Mocking

### Mockito (Code Generated)

```dart
import 'package:mockito/annotations.dart';

@GenerateMocks([
  AuthRepository,
  UserRepository,
  PostsApi,
])
void main() { ... }
```

```bash
flutter pub run build_runner build
```

### Manual Fake (no code gen needed)

```dart
class FakeAuthRepository implements AuthRepository {
  User? userToReturn;
  bool shouldThrow = false;
  String? errorMessage;

  @override
  Future<User> signIn({required String email, required String password}) async {
    if (shouldThrow) throw ServerFailure(message: errorMessage ?? 'Error');
    return userToReturn ?? const User(id: '1', email: 'test@test.com', name: 'Test');
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<User?> getCurrentUser() async => userToReturn;

  @override
  Stream<User?> get authStateChanges => Stream.value(userToReturn);
}
```

---

## Testing Riverpod Providers

```dart
void main() {
  group('UsersNotifier', () {
    late ProviderContainer container;
    late FakeUserRepository fakeRepo;

    setUp(() {
      fakeRepo = FakeUserRepository();
      container = ProviderContainer(
        overrides: [
          userRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
    });

    tearDown(() => container.dispose());

    test('initial state is loading', () {
      final state = container.read(usersNotifierProvider);
      expect(state, const AsyncLoading<List<User>>());
    });

    test('loads users on build', () async {
      final users = await container.read(usersNotifierProvider.future);
      expect(users, isA<List<User>>());
    });

    test('deleteUser removes user optimistically', () async {
      fakeRepo.users = [
        const User(id: '1', email: 'a@a.com', name: 'A'),
        const User(id: '2', email: 'b@b.com', name: 'B'),
      ];

      await container.read(usersNotifierProvider.future);
      await container.read(usersNotifierProvider.notifier).deleteUser('1');

      final state = container.read(usersNotifierProvider);
      final users = state.valueOrNull;
      expect(users?.map((u) => u.id), isNot(contains('1')));
    });
  });
}
```

---

## Testing BLoC

```dart
import 'package:bloc_test/bloc_test.dart';

void main() {
  group('AuthBloc', () {
    late MockSignInUseCase mockSignIn;
    late AuthBloc bloc;

    setUp(() {
      mockSignIn = MockSignInUseCase();
      bloc = AuthBloc(signInUseCase: mockSignIn, signOutUseCase: MockSignOutUseCase());
    });

    tearDown(() => bloc.close());

    blocTest<AuthBloc, AuthState>(
      'emits [Loading, Authenticated] on successful SignInRequested',
      build: () {
        when(mockSignIn(email: anyNamed('email'), password: anyNamed('password')))
            .thenAnswer((_) async => const User(id: '1', email: 'a@a.com', name: 'A'));
        return bloc;
      },
      act: (bloc) => bloc.add(const SignInRequested(email: 'a@a.com', password: 'pass')),
      expect: () => [
        const AuthLoading(),
        isA<AuthAuthenticated>(),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'emits [Loading, AuthError] on failed sign in',
      build: () {
        when(mockSignIn(email: anyNamed('email'), password: anyNamed('password')))
            .thenThrow(const ServerFailure(message: 'Invalid credentials'));
        return bloc;
      },
      act: (bloc) => bloc.add(const SignInRequested(email: 'a@a.com', password: 'wrong')),
      expect: () => [
        const AuthLoading(),
        const AuthError('Invalid credentials'),
      ],
    );
  });
}
```

---

## Coverage & CI

```bash
# Run all tests with coverage
flutter test --coverage

# Generate HTML coverage report
genhtml coverage/lcov.info -o coverage/html
open coverage/html/index.html

# Coverage threshold check
lcov --list coverage/lcov.info
```

### GitHub Actions CI

```yaml
# .github/workflows/test.yml
name: Test

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.22.x'
          channel: 'stable'

      - name: Install dependencies
        run: flutter pub get

      - name: Run code generation
        run: flutter pub run build_runner build --delete-conflicting-outputs

      - name: Analyze
        run: flutter analyze

      - name: Run tests
        run: flutter test --coverage

      - name: Upload coverage
        uses: codecov/codecov-action@v4
        with:
          file: coverage/lcov.info
```

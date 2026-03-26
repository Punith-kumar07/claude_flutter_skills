# Flutter Widgets, UI & Theming

## Table of Contents
1. [Widget Fundamentals](#widget-fundamentals)
2. [Layout Widgets](#layout-widgets)
3. [Material 3 Theming](#material-3-theming)
4. [Responsive & Adaptive UI](#responsive--adaptive-ui)
5. [Custom Widgets Patterns](#custom-widgets-patterns)
6. [Forms & Validation](#forms--validation)
7. [Lists & Grids](#lists--grids)
8. [Slivers & Custom Scroll](#slivers--custom-scroll)
9. [Platform-Adaptive Design](#platform-adaptive-design)

---

## Widget Fundamentals

### Widget Types — When to Use Each

| Widget Type | Use When |
|-------------|----------|
| `StatelessWidget` | No mutable state; output depends only on config |
| `StatefulWidget` | Local UI state (animation controllers, form state, page index) |
| `InheritedWidget` | Propagate data down the tree (usually wrapped by Provider/Riverpod) |
| `ConsumerWidget` | Riverpod — read providers without `ref.watch` ceremony |
| `HookWidget` | flutter_hooks — lifecycle management with functional approach |

### Widget Best Practices

```dart
// ALWAYS use const constructors
class ProfileCard extends StatelessWidget {
  const ProfileCard({
    super.key,          // Always pass key with super.key
    required this.user,
    this.onTap,
  });

  final User user;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundImage: user.avatarUrl != null
              ? NetworkImage(user.avatarUrl!)
              : null,
          child: user.avatarUrl == null
              ? Text(user.name[0].toUpperCase())
              : null,
        ),
        title: Text(user.name),
        subtitle: Text(user.email),
        onTap: onTap,
      ),
    );
  }
}

// Extract large build methods into private widget methods or separate widgets
// Prefer separate widgets over private methods for reusability and rebuild optimization
class MyScreen extends StatelessWidget {
  const MyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Screen')),
      body: Column(
        children: [
          const _HeaderSection(),  // Separate widget = only rebuilds when its own data changes
          const _ContentSection(),
        ],
      ),
    );
  }
}

class _HeaderSection extends StatelessWidget {
  const _HeaderSection();
  // ...
}
```

---

## Layout Widgets

### Core Layout Cheat Sheet

```dart
// Column / Row — use crossAxisAlignment and mainAxisAlignment
Column(
  mainAxisAlignment: MainAxisAlignment.center,     // Along main axis (vertical for Column)
  crossAxisAlignment: CrossAxisAlignment.stretch,  // Along cross axis (horizontal for Column)
  children: [...],
)

// Flexible vs Expanded
Row(
  children: [
    Expanded(child: widget1),         // Takes all remaining space
    Flexible(flex: 2, child: widget2), // Takes proportional remaining space
    const SizedBox(width: 8),          // Fixed gap
  ],
)

// Stack — absolute positioning
Stack(
  alignment: Alignment.center,
  children: [
    Image.network(url),
    Positioned(
      bottom: 16,
      right: 16,
      child: FloatingActionButton(onPressed: () {}, child: const Icon(Icons.edit)),
    ),
  ],
)

// Padding shortcuts
const Padding(
  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  child: ...,
)
// OR use SizedBox for spacing
const SizedBox(height: 16),
const SizedBox(width: 8),

// Avoid unnecessary Container — use SizedBox or DecoratedBox
// ❌ Container(width: 100, height: 100, child: widget)
// ✅ SizedBox(width: 100, height: 100, child: widget)

// ❌ Container(color: Colors.red, child: widget)
// ✅ ColoredBox(color: Colors.red, child: widget)

// ❌ Container(decoration: BoxDecoration(...), child: widget)
// ✅ DecoratedBox(decoration: BoxDecoration(...), child: widget)
```

### LayoutBuilder — Responsive Constraints

```dart
LayoutBuilder(
  builder: (context, constraints) {
    if (constraints.maxWidth > 600) {
      return const _WideLayout();
    }
    return const _NarrowLayout();
  },
)
```

---

## Material 3 Theming

### ThemeData Setup

```dart
// core/theme/app_theme.dart
import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ),
        textTheme: _textTheme,
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 1,
        ),
        cardTheme: CardTheme(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppColors.outline),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      );

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
        ),
        textTheme: _textTheme,
        // Override same components as light
      );

  static const TextTheme _textTheme = TextTheme(
    displayLarge: TextStyle(fontSize: 57, fontWeight: FontWeight.w400, letterSpacing: -0.25),
    headlineLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w600),
    headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
    titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
    bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400),
    bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, letterSpacing: 0.1),
  );
}
```

### Color Palette

```dart
// core/theme/app_colors.dart
import 'package:flutter/material.dart';

abstract final class AppColors {
  static const primary = Color(0xFF6750A4);
  static const secondary = Color(0xFF625B71);
  static const tertiary = Color(0xFF7D5260);
  static const error = Color(0xFFB3261E);
  static const outline = Color(0xFFCAC4D0);

  // Semantic colors
  static const success = Color(0xFF386A20);
  static const warning = Color(0xFF7C4F00);
  static const info = Color(0xFF00639B);
}
```

### Access Theme in Widgets

```dart
Widget build(BuildContext context) {
  final theme = Theme.of(context);
  final colorScheme = theme.colorScheme;
  final textTheme = theme.textTheme;

  return Container(
    color: colorScheme.surface,
    child: Text(
      'Hello',
      style: textTheme.titleLarge?.copyWith(color: colorScheme.onSurface),
    ),
  );
}
```

### Dynamic Theme with Riverpod

```dart
@riverpod
class ThemeMode extends _$ThemeMode {
  @override
  ThemeMode build() => ThemeMode.system;

  void toggle() {
    state = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
  }
}

// In MaterialApp:
class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: appRouter,
    );
  }
}
```

---

## Responsive & Adaptive UI

### Breakpoints

```dart
// core/utils/responsive.dart
enum ScreenSize { mobile, tablet, desktop }

extension ResponsiveContext on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  double get screenHeight => MediaQuery.sizeOf(this).height;

  ScreenSize get screenSize {
    final width = screenWidth;
    if (width < 600) return ScreenSize.mobile;
    if (width < 1200) return ScreenSize.tablet;
    return ScreenSize.desktop;
  }

  bool get isMobile => screenSize == ScreenSize.mobile;
  bool get isTablet => screenSize == ScreenSize.tablet;
  bool get isDesktop => screenSize == ScreenSize.desktop;

  T responsive<T>({required T mobile, T? tablet, T? desktop}) {
    return switch (screenSize) {
      ScreenSize.desktop => desktop ?? tablet ?? mobile,
      ScreenSize.tablet => tablet ?? mobile,
      ScreenSize.mobile => mobile,
    };
  }
}
```

```dart
// Usage
Widget build(BuildContext context) {
  return Padding(
    padding: EdgeInsets.symmetric(
      horizontal: context.responsive(mobile: 16.0, tablet: 32.0, desktop: 64.0),
    ),
    child: context.isMobile
        ? const _MobileLayout()
        : const _DesktopLayout(),
  );
}
```

### Adaptive Layouts with NavigationBar / NavigationRail

```dart
class AdaptiveScaffold extends StatelessWidget {
  const AdaptiveScaffold({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    if (context.isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              labelType: NavigationRailLabelType.all,
              destinations: destinations
                  .map((d) => NavigationRailDestination(
                        icon: d.icon,
                        label: Text(d.label),
                      ))
                  .toList(),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
        destinations: destinations,
      ),
    );
  }
}
```

---

## Custom Widgets Patterns

### Reusable Button with States

```dart
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.variant = AppButtonVariant.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final AppButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final child = isLoading
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : icon != null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [Icon(icon, size: 18), const SizedBox(width: 8), Text(label)],
              )
            : Text(label);

    return switch (variant) {
      AppButtonVariant.primary => ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          child: child,
        ),
      AppButtonVariant.secondary => OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          child: child,
        ),
      AppButtonVariant.text => TextButton(
          onPressed: isLoading ? null : onPressed,
          child: child,
        ),
    };
  }
}

enum AppButtonVariant { primary, secondary, text }
```

### Shimmer Loading Skeleton

```dart
// Add shimmer: ^3.0.0 to pubspec
import 'package:shimmer/shimmer.dart';

class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    final baseColor = Theme.of(context).colorScheme.surfaceVariant;
    final highlightColor = Theme.of(context).colorScheme.surface;

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(width: double.infinity, height: 16, color: Colors.white),
              const SizedBox(height: 8),
              Container(width: 200, height: 16, color: Colors.white),
              const SizedBox(height: 8),
              Container(width: 150, height: 12, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}
```

---

## Forms & Validation

```dart
class LoginForm extends StatefulWidget {
  const LoginForm({super.key, required this.onSubmit});
  final void Function(String email, String password) onSubmit;

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      widget.onSubmit(_emailController.text.trim(), _passwordController.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) return 'Email is required';
              if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
                return 'Enter a valid email';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outlined),
              suffixIcon: IconButton(
                icon: Icon(_obscurePassword ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) return 'Password is required';
              if (value.length < 8) return 'Password must be at least 8 characters';
              return null;
            },
          ),
          const SizedBox(height: 24),
          AppButton(label: 'Login', onPressed: _submit),
        ],
      ),
    );
  }
}
```

---

## Lists & Grids

```dart
// ListView.builder — always for large/dynamic lists
ListView.builder(
  itemCount: items.length,
  itemBuilder: (context, index) => ItemTile(item: items[index]),
  // Add this for performance:
  addAutomaticKeepAlives: false,
  addRepaintBoundaries: true,
)

// SeparatedListView
ListView.separated(
  itemCount: items.length,
  separatorBuilder: (_, __) => const Divider(height: 1),
  itemBuilder: (context, index) => ItemTile(item: items[index]),
)

// GridView with responsive columns
GridView.builder(
  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: context.responsive(mobile: 2, tablet: 3, desktop: 4),
    childAspectRatio: 0.75,
    crossAxisSpacing: 16,
    mainAxisSpacing: 16,
  ),
  itemCount: items.length,
  itemBuilder: (context, index) => ItemCard(item: items[index]),
)

// For variable height items — use SliverMasonryGrid (flutter_staggered_grid_view package)
```

---

## Slivers & Custom Scroll

```dart
CustomScrollView(
  slivers: [
    // Collapsing app bar with image
    SliverAppBar.large(
      expandedHeight: 200,
      pinned: true,
      flexibleSpace: FlexibleSpaceBar(
        title: const Text('Title'),
        background: Image.network(imageUrl, fit: BoxFit.cover),
      ),
    ),
    // Sticky section header
    SliverPersistentHeader(
      pinned: true,
      delegate: _SectionHeaderDelegate(title: 'Section'),
    ),
    // Grid
    SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2),
      itemCount: items.length,
      itemBuilder: (context, index) => ItemCard(item: items[index]),
    ),
    // List
    SliverList.separated(
      itemCount: moreItems.length,
      itemBuilder: (context, index) => ItemTile(item: moreItems[index]),
      separatorBuilder: (_, __) => const SizedBox(height: 8),
    ),
  ],
)

class _SectionHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _SectionHeaderDelegate({required this.title});
  final String title;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }

  @override
  double get maxExtent => 48;
  @override
  double get minExtent => 48;
  @override
  bool shouldRebuild(_SectionHeaderDelegate oldDelegate) => title != oldDelegate.title;
}
```

---

## Platform-Adaptive Design

```dart
import 'dart:io' show Platform;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class AdaptiveButton extends StatelessWidget {
  const AdaptiveButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (Platform.isIOS || Platform.isMacOS) {
      return CupertinoButton.filled(onPressed: onPressed, child: Text(label));
    }
    return ElevatedButton(onPressed: onPressed, child: Text(label));
  }
}

// Adaptive Dialog
Future<bool?> showAdaptiveConfirmDialog(
  BuildContext context, {
  required String title,
  required String content,
}) {
  if (Platform.isIOS || Platform.isMacOS) {
    return showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
      ],
    ),
  );
}
```

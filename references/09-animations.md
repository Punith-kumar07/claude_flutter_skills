# Flutter Animations

## Table of Contents
1. [Animation Decision Guide](#animation-decision-guide)
2. [Implicit Animations](#implicit-animations)
3. [Explicit Animations](#explicit-animations)
4. [Hero Animations](#hero-animations)
5. [Page Transitions](#page-transitions)
6. [Staggered Animations](#staggered-animations)
7. [Lottie Animations](#lottie-animations)
8. [Rive Animations](#rive-animations)
9. [Custom Painter Animations](#custom-painter-animations)
10. [Physics-Based Animations](#physics-based-animations)

---

## Animation Decision Guide

```
What animation do you need?
│
├─ Simple property change (opacity, size, position)?
│   └─ AnimatedContainer, AnimatedOpacity, TweenAnimationBuilder
│       (implicit — just set target value, Flutter animates)
│
├─ Complex multi-step or sequenced animation?
│   └─ AnimationController + Tween + AnimatedBuilder (explicit)
│
├─ Navigate between two screens sharing an element?
│   └─ Hero widget
│
├─ List items appearing/disappearing?
│   └─ AnimatedList or SliverAnimatedList
│
├─ Pre-designed animation file?
│   ├─ After Effects / Bodymovin JSON? → Lottie
│   └─ Rive file (.riv)? → Rive
│
├─ Custom drawn animation?
│   └─ CustomPainter + AnimationController
│
└─ Bouncy/spring-like feel?
    └─ SpringSimulation or CurvedAnimation with Curves.elasticOut
```

---

## Implicit Animations

No `AnimationController` needed — just change the value and Flutter animates.

### AnimatedContainer

```dart
class _CardState extends State<Card> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        height: _expanded ? 200 : 80,
        width: _expanded ? double.infinity : 200,
        decoration: BoxDecoration(
          color: _expanded ? Colors.blue : Colors.grey,
          borderRadius: BorderRadius.circular(_expanded ? 16 : 8),
        ),
        child: const Center(child: Text('Tap to expand')),
      ),
    );
  }
}
```

### TweenAnimationBuilder — Custom implicit animation

```dart
TweenAnimationBuilder<double>(
  tween: Tween(begin: 0, end: progress),  // progress is a variable
  duration: const Duration(milliseconds: 600),
  curve: Curves.easeOut,
  builder: (context, value, child) {
    return LinearProgressIndicator(value: value);
  },
)
```

### Built-in Animated Widgets

```dart
// Opacity
AnimatedOpacity(
  opacity: _visible ? 1.0 : 0.0,
  duration: const Duration(milliseconds: 200),
  child: widget,
)

// Cross-fade between two widgets
AnimatedCrossFade(
  firstChild: const LoadingWidget(),
  secondChild: const ContentWidget(),
  crossFadeState: _isLoading ? CrossFadeState.showFirst : CrossFadeState.showSecond,
  duration: const Duration(milliseconds: 300),
)

// Switch between different widgets
AnimatedSwitcher(
  duration: const Duration(milliseconds: 300),
  transitionBuilder: (child, animation) => FadeTransition(
    opacity: animation,
    child: child,
  ),
  child: _isLoading
      ? const Key('loading') == child.key ? ... // Needs unique keys
      : ...,
)
// Correct usage with keys:
AnimatedSwitcher(
  duration: const Duration(milliseconds: 300),
  child: _isLoading
      ? const CircularProgressIndicator(key: ValueKey('loading'))
      : Text(_value, key: const ValueKey('content')),
)

// Position
AnimatedPositioned(
  duration: const Duration(milliseconds: 400),
  curve: Curves.fastOutSlowIn,
  left: _active ? 0 : -200,
  top: 50,
  child: widget,
)

// Padding
AnimatedPadding(
  duration: const Duration(milliseconds: 300),
  padding: EdgeInsets.all(_padded ? 32 : 8),
  child: widget,
)
```

---

## Explicit Animations

Use when you need precise control: sequencing, repeating, reversing, listening to status.

### Basic AnimationController

```dart
class _PulseButtonState extends State<PulseButton>
    with SingleTickerProviderStateMixin {  // Use SingleTickerProviderStateMixin for 1 controller
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,  // Syncs with screen refresh
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    // Repeat forever, alternating
    _controller.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();  // ALWAYS dispose
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: child,  // child doesn't rebuild on each frame
        );
      },
      child: ElevatedButton(
        onPressed: widget.onPressed,
        child: Text(widget.label),
      ),
    );
  }
}
```

### Multiple Animations — TickerProviderStateMixin

```dart
class _ComplexAnimationState extends State<ComplexAnimation>
    with TickerProviderStateMixin {  // Multiple controllers
  late AnimationController _slideController;
  late AnimationController _fadeController;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 1), // Start below
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeOut));

    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeIn);
  }

  void _show() async {
    _fadeController.forward();
    await Future.delayed(const Duration(milliseconds: 100));
    _slideController.forward();
  }

  void _hide() async {
    await _slideController.reverse();
    _fadeController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: widget.child,
      ),
    );
  }
}
```

### Animation Status Listener

```dart
_controller.addStatusListener((status) {
  switch (status) {
    case AnimationStatus.completed:
      // Animation finished forward
      _controller.reverse();
    case AnimationStatus.dismissed:
      // Animation finished reverse
      widget.onComplete?.call();
    case AnimationStatus.forward:
    case AnimationStatus.reverse:
      // In progress
  }
});
```

---

## Hero Animations

Animates a shared widget between two routes.

```dart
// Source screen
Hero(
  tag: 'product-image-${product.id}',  // Must be unique and match target
  child: Image.network(product.imageUrl, width: 80, height: 80, fit: BoxFit.cover),
)

// Detail screen
Hero(
  tag: 'product-image-${product.id}',  // Same tag
  child: Image.network(product.imageUrl, width: double.infinity, fit: BoxFit.contain),
)

// Custom Hero flight animation
Hero(
  tag: 'avatar',
  flightShuttleBuilder: (_, animation, direction, fromCtx, toCtx) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, __) => CircleAvatar(
        radius: Tween<double>(begin: 20, end: 60).evaluate(animation),
        backgroundImage: NetworkImage(user.avatarUrl),
      ),
    );
  },
  child: CircleAvatar(radius: 20, backgroundImage: NetworkImage(user.avatarUrl)),
)
```

---

## Page Transitions

```dart
// GoRouter custom transition
GoRoute(
  path: '/detail/:id',
  pageBuilder: (context, state) => CustomTransitionPage(
    key: state.pageKey,
    child: DetailScreen(id: state.pathParameters['id']!),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
        child: child,
      );
    },
  ),
),

// Fade transition
transitionsBuilder: (context, animation, secondaryAnimation, child) {
  return FadeTransition(opacity: animation, child: child);
},

// Scale transition
transitionsBuilder: (context, animation, secondaryAnimation, child) {
  return ScaleTransition(
    scale: Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: animation, curve: Curves.easeOut),
    ),
    child: FadeTransition(opacity: animation, child: child),
  );
},
```

---

## Staggered Animations

```dart
class StaggeredList extends StatefulWidget {
  const StaggeredList({super.key, required this.items});
  final List<Widget> items;

  @override
  State<StaggeredList> createState() => _StaggeredListState();
}

class _StaggeredListState extends State<StaggeredList>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: Duration(milliseconds: 300 + widget.items.length * 50),
      vsync: this,
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: widget.items.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        final delay = index * 0.05;  // 50ms stagger between items

        final animation = CurvedAnimation(
          parent: _controller,
          curve: Interval(delay, delay + 0.4, curve: Curves.easeOut),
        );

        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            return Opacity(
              opacity: animation.value,
              child: Transform.translate(
                offset: Offset(0, 20 * (1 - animation.value)),
                child: child,
              ),
            );
          },
          child: item,
        );
      }).toList(),
    );
  }
}
```

---

## Lottie Animations

```yaml
dependencies:
  lottie: ^3.1.2
```

```dart
// From assets
Lottie.asset(
  'assets/animations/loading.json',
  width: 200,
  height: 200,
  fit: BoxFit.contain,
  repeat: true,
)

// From network
Lottie.network('https://assets.lottiefiles.com/packages/lf20_abc.json')

// Controlled Lottie
class ControlledLottie extends StatefulWidget {
  const ControlledLottie({super.key});

  @override
  State<ControlledLottie> createState() => _ControlledLottieState();
}

class _ControlledLottieState extends State<ControlledLottie>
    with SingleTickerProviderStateMixin {
  late AnimationController _lottieController;

  @override
  void initState() {
    super.initState();
    _lottieController = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _lottieController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Lottie.asset(
      'assets/animations/success.json',
      controller: _lottieController,
      onLoaded: (composition) {
        _lottieController
          ..duration = composition.duration
          ..forward();  // Play once
      },
      repeat: false,
    );
  }
}
```

---

## Rive Animations

```yaml
dependencies:
  rive: ^0.13.5
```

```dart
// Simple playback
RiveAnimation.asset(
  'assets/animations/character.riv',
  artboard: 'Character',
  animations: ['idle'],  // State machine or animation name
  fit: BoxFit.contain,
)

// Controlled with state machine
class InteractiveRive extends StatefulWidget {
  const InteractiveRive({super.key});

  @override
  State<InteractiveRive> createState() => _InteractiveRiveState();
}

class _InteractiveRiveState extends State<InteractiveRive> {
  StateMachineController? _controller;
  SMIInput<bool>? _isHovering;

  void _onRiveInit(Artboard artboard) {
    _controller = StateMachineController.fromArtboard(artboard, 'ButtonMachine');
    if (_controller == null) return;
    artboard.addController(_controller!);
    _isHovering = _controller!.findInput<bool>('isHovering');
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _isHovering?.change(true),
      onTapUp: (_) => _isHovering?.change(false),
      child: RiveAnimation.asset(
        'assets/animations/button.riv',
        onInit: _onRiveInit,
      ),
    );
  }
}
```

---

## Custom Painter Animations

```dart
class WaveAnimationPainter extends CustomPainter {
  WaveAnimationPainter({required this.animation}) : super(repaint: animation);
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.blue.withOpacity(0.5)
      ..style = PaintingStyle.fill;

    final path = Path();
    final offset = animation.value * size.width;

    path.moveTo(0, size.height * 0.5);
    for (double x = 0; x <= size.width; x++) {
      final y = size.height * 0.5 +
          sin((x + offset) * 2 * pi / size.width) * 20;
      path.lineTo(x, y);
    }
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(WaveAnimationPainter old) => animation != old.animation;
}

// Usage
AnimatedBuilder(
  animation: _controller,
  builder: (context, _) {
    return CustomPaint(
      painter: WaveAnimationPainter(animation: _controller),
      size: const Size(double.infinity, 100),
    );
  },
)
```

---

## Physics-Based Animations

```dart
// Spring simulation
class SpringWidget extends StatefulWidget {
  const SpringWidget({super.key});

  @override
  State<SpringWidget> createState() => _SpringWidgetState();
}

class _SpringWidgetState extends State<SpringWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    _animation = _controller.drive(
      Tween<double>(begin: 0, end: 1).chain(
        CurveTween(curve: Curves.elasticOut),
      ),
    );
  }

  void _bounce() {
    _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _bounce,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Transform.scale(
            scale: _animation.value,
            child: child,
          );
        },
        child: Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: Colors.blue,
            borderRadius: BorderRadius.circular(50),
          ),
        ),
      ),
    );
  }
}
```

### Common Curves Reference

| Curve | Feel |
|-------|------|
| `Curves.easeIn` | Starts slow, ends fast |
| `Curves.easeOut` | Starts fast, ends slow (most natural) |
| `Curves.easeInOut` | Slow start and end |
| `Curves.fastOutSlowIn` | Material default — recommended for most |
| `Curves.elasticOut` | Springy overshoot at end |
| `Curves.bounceOut` | Bounces at end |
| `Curves.decelerate` | Fast start, decelerates to stop |

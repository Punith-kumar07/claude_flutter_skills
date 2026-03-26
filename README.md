# Claude Flutter Skill

> An expert Flutter development skill for Claude Code — covering every aspect of production-grade cross-platform app development.

## What This Skill Does

When installed, Claude gains deep expertise in:

- **Project architecture** — Feature-first clean architecture, domain/data/presentation layers
- **Widgets & UI** — Material 3, theming, responsive design, custom widgets
- **State management** — Riverpod (default), BLoC, Provider, setState
- **Navigation** — GoRouter, deep linking, shell routes, route guards
- **Networking** — Dio, Retrofit, GraphQL, WebSockets, error handling
- **Local storage** — Hive, Drift (SQLite), SharedPreferences, secure storage
- **Firebase** — Auth, Firestore, Storage, FCM, Crashlytics, Remote Config
- **Platform features** — Camera, GPS, notifications, biometrics, platform channels
- **Animations** — Implicit/explicit, Hero, Lottie, Rive, custom painters
- **Testing** — Unit, widget, integration, golden tests, mocking, CI/CD
- **Performance** — Jank prevention, list optimization, isolates, profiling
- **Deployment** — Build flavors, code signing, GitHub Actions, Fastlane, Shorebird

---

## Installation

### Method 1 — Claude Code Marketplace (Recommended)

```bash
# Install via Claude Code CLI
/plugin marketplace add Punith-kumar07/claude_flutter_skills
```

Then in Claude Code:
```bash
/plugin install claude-flutter-skills
```

### Method 2 — Manual Installation via Claude Code Settings

1. Open Claude Code
2. Go to **Settings** → **Skills** → **Add Skill**
3. Enter the repository URL:
   ```
   https://github.com/Punith-kumar07/claude_flutter_skills
   ```
4. Click **Install**

### Method 3 — Clone and Install Locally

```bash
# Clone the repository
git clone https://github.com/Punith-kumar07/claude_flutter_skills.git

# Navigate to your Claude skills directory
# macOS/Linux:
cd ~/.claude/skills/

# Copy the skill folder
cp -r /path/to/claude_flutter_skills ~/.claude/skills/flutter
```

Then add to your `~/.claude/settings.json`:
```json
{
  "skills": [
    {
      "name": "flutter",
      "path": "~/.claude/skills/flutter"
    }
  ]
}
```

### Method 4 — Project-Level Installation

To install only for a specific project (recommended for Flutter projects):

```bash
# From inside your Flutter project root
mkdir -p .claude/skills
git clone https://github.com/Punith-kumar07/claude_flutter_skills.git .claude/skills/flutter
```

Add to your project's `.claude/settings.json`:
```json
{
  "skills": [
    {
      "name": "flutter",
      "path": ".claude/skills/flutter"
    }
  ]
}
```

---

## Usage

Once installed, the skill triggers **automatically** when Claude detects Flutter context:

### Auto-Trigger Conditions

The skill activates when you:
- Mention **Flutter**, **Dart**, **widgets**, or **pubspec.yaml**
- Ask to build a **mobile** or **cross-platform app**
- Open a `.dart` file in Claude Code
- Run `flutter run`, `flutter build`, or `flutter test` commands
- Ask about **Riverpod**, **BLoC**, **GoRouter**, **Firebase** in Flutter context

### Example Prompts

**Starting a new project:**
```
Create a new Flutter app with clean architecture, Riverpod state management,
GoRouter navigation, and Dio for networking. Include auth flow.
```

**Adding a feature:**
```
Add a posts feed screen that fetches from REST API, caches offline with Hive,
shows shimmer loading, and handles errors with retry.
```

**State management:**
```
Implement a shopping cart with Riverpod — add/remove items,
calculate total, persist to Hive, and show badge count on app bar.
```

**Testing:**
```
Write unit tests for the AuthRepository, widget tests for LoginScreen,
and set up the GitHub Actions CI pipeline.
```

**Firebase:**
```
Set up Firebase Authentication with email/password and Google Sign-In.
Include auth state routing with GoRouter guards.
```

**Performance:**
```
My ListView is janky with 1000+ items. Optimize it and add pagination.
```

**Deployment:**
```
Set up dev/staging/prod build flavors for Android and iOS with
separate bundle IDs and Firebase projects.
```

---

## Skill Architecture

```
claude_flutter_skills/
│
├── SKILL.md                          ← Main entry point (loaded on trigger)
│   ├── Quick Task Reference table    ← Routes Claude to the right reference
│   ├── Defaults (SDK, state mgmt)    ← Consistent decisions across sessions
│   ├── Dart 3 language features      ← Records, patterns, sealed classes
│   ├── Project bootstrap tree        ← Simple/medium/large app decisions
│   ├── Core widget patterns          ← Always-applicable rules
│   ├── State management tree         ← When to use what
│   └── Common pitfalls               ← Anti-patterns to avoid
│
├── references/                       ← Deep-dive files (loaded on demand)
│   ├── 01-project-architecture.md   ← Clean arch, DI, code gen, analysis
│   ├── 02-widgets-ui.md             ← Material 3, responsive, forms, slivers
│   ├── 03-state-management.md       ← Riverpod, BLoC, Provider deep-dive
│   ├── 04-navigation-routing.md     ← GoRouter, deep links, shell routes
│   ├── 05-networking-api.md         ← Dio, interceptors, error handling
│   ├── 06-local-storage.md          ← Hive, Drift, SecureStorage, caching
│   ├── 07-firebase-integration.md   ← Full Firebase suite + security rules
│   ├── 08-platform-features.md      ← Camera, GPS, notifications, channels
│   ├── 09-animations.md             ← All animation types + Lottie + Rive
│   ├── 10-testing.md                ← Full test pyramid + CI/CD
│   ├── 11-performance.md            ← Jank, isolates, profiling
│   ├── 12-deployment.md             ← Flavors, signing, GitHub Actions
│   ├── 13-packages-ecosystem.md     ← All essential packages + plugin creation
│   └── 14-common-patterns.md        ← Error handling, l10n, a11y, extensions
│
└── scripts/
    ├── new_feature.sh               ← Scaffolds clean arch for a new feature
    └── check_health.sh              ← Full project health check
```

### Progressive Disclosure

The skill uses a **three-level loading** strategy to stay lean:

1. **Always loaded** — `SKILL.md` frontmatter (name, description, trigger conditions)
2. **Loaded on trigger** — Full `SKILL.md` body (defaults, decision trees, pitfalls)
3. **Loaded on demand** — Reference files (only the ones relevant to your task)

This keeps Claude's context window efficient while having comprehensive knowledge available.

---

## Scripts

### `scripts/new_feature.sh` — Feature Scaffolder

Generates the complete clean architecture folder structure for a new feature:

```bash
chmod +x scripts/new_feature.sh
./scripts/new_feature.sh auth
```

Creates:
```
lib/features/auth/
├── data/
│   ├── datasources/
│   ├── models/          ← auth_model.dart (with JSON annotations)
│   └── repositories/
├── domain/
│   ├── entities/        ← auth.dart (pure Dart entity)
│   ├── repositories/    ← auth_repository.dart (abstract interface)
│   └── usecases/
└── presentation/
    ├── providers/       ← auth_provider.dart (Riverpod notifier)
    ├── screens/
    └── widgets/

test/features/auth/      ← Mirror test structure
```

### `scripts/check_health.sh` — Project Health Check

```bash
chmod +x scripts/check_health.sh
./scripts/check_health.sh
```

Runs:
- `flutter pub get`
- `build_runner build` (code generation)
- `flutter analyze`
- `flutter test --coverage`
- `flutter pub outdated`

---

## What's Covered in Each Reference

| Reference | Key Topics |
|-----------|-----------|
| `01-project-architecture` | Feature-first dirs, clean arch layers, Riverpod DI, Freezed, `analysis_options.yaml`, env config |
| `02-widgets-ui` | `const` constructors, layout optimization, Material 3 theming, responsive breakpoints, forms, slivers |
| `03-state-management` | Full Riverpod guide (all provider types, `select`, `family`, testing), BLoC with sealed states, comparison table |
| `04-navigation-routing` | GoRouter setup, route guards, deep linking (Android + iOS), `StatefulShellRoute` for bottom nav, data passing |
| `05-networking-api` | Dio config, auth interceptor, retry interceptor, Retrofit type-safe client, error mapping, file upload, GraphQL, WebSockets |
| `06-local-storage` | Hive with code gen, Drift ORM with migrations + DAO, `flutter_secure_storage`, cache invalidation patterns |
| `07-firebase-integration` | FirebaseAuth with Google/Apple SSO, Firestore CRUD + streams + pagination, Storage upload, FCM setup, Security Rules |
| `08-platform-features` | `permission_handler`, `image_picker`, camera, GPS streaming, local notifications scheduling, biometrics, platform channels (Kotlin + Swift) |
| `09-animations` | `AnimatedContainer`, `TweenAnimationBuilder`, `AnimationController`, Hero, page transitions, staggered list, Lottie, Rive state machines |
| `10-testing` | `mockito` code gen, Riverpod `ProviderContainer`, `bloc_test`, widget test patterns, golden files, integration test + Patrol, GitHub Actions |
| `11-performance` | `const`, `RepaintBoundary`, `select()`, `ListView.builder` optimizations, `compute()`, isolates, `DevTools` profiling, shader warm-up |
| `12-deployment` | Multi-flavor setup (Dart + Android + iOS), keystore signing, GitHub Actions full pipeline (Android + iOS), Fastlane, Shorebird OTA |
| `13-packages-ecosystem` | Curated package list with versions, evaluation criteria, version constraints, package creation, plugin creation, Melos monorepo |
| `14-common-patterns` | Sealed failures, global error widget, Riverpod DI overrides, `flutter_localizations`, a11y semantics, offline-first, optimistic updates, extension methods |

---

## Default Technology Choices

When starting a new project, this skill defaults to:

| Concern | Default Choice | Alternative |
|---------|---------------|-------------|
| State management | Riverpod + riverpod_generator | BLoC (for complex event-driven) |
| Navigation | GoRouter | Navigator 1.0 (simple apps only) |
| Networking | Dio + Retrofit | http (minimal apps) |
| Local cache | Hive | Drift (complex queries), SharedPreferences (primitives) |
| Auth tokens | flutter_secure_storage | — |
| Serialization | json_serializable + Freezed | Manual |
| Architecture | Feature-first clean arch | — |
| Dart version | Dart 3.x (records, patterns) | — |

---

## Requirements

- **Flutter SDK** `>=3.10.0` (stable channel)
- **Dart SDK** `>=3.0.0`
- **Claude Code** with Skills support enabled

---

## Contributing

Found an issue or want to add coverage for a package/pattern?

1. Fork this repository
2. Create a feature branch: `git checkout -b feature/add-supabase-reference`
3. Add or update the relevant reference file in `references/`
4. Submit a pull request

Please keep reference files focused, production-quality, and under 600 lines. Use the existing file structure and code style as a guide.

---

## License

MIT — see [LICENSE.txt](LICENSE.txt)

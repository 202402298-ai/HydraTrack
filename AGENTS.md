# HydraTrack

Flutter daily hydration tracker app (Spanish UI). Single package, all app code in `hydration_tracker/`.

## Project layout

```
HydraTrack/
  hydration_tracker/    ← Flutter project root (pubspec.yaml lives here)
    lib/main.dart       ← sole Dart file (~590 lines), contains everything
    test/widget_test.dart
```

## Key commands

All commands must be run from `hydration_tracker/`.

```bash
cd hydration_tracker
flutter pub get
flutter analyze
flutter test
flutter run
```

No custom scripts, Makefile, or CI pipeline. Standard Flutter CLI only.

## Stack

- Flutter 3.x, Dart SDK >=3.0.0 <4.0.0
- Material 3 (`useMaterial3: true`)
- Persistence: `shared_preferences` (key-value, daily reset based on date)
- Notification dependency: `flutter_local_notifications` (declared but not yet wired in code)
- Linting: `flutter_lints` via `analysis_options.yaml`

## Conventions

- UI text is in Spanish (button labels, dialogs, status messages)
- All code is in a single `lib/main.dart` file; no file/package splitting yet
- Custom painters (`WaterGlassPainter`) and model classes (`WaterEntry`) are defined inline
- Data model uses pipe-delimited string serialization (`amount|epochMillis`)
- Default daily goal: 2000 ml; quick-add amounts: 150, 250, 350, 500 ml

## Gotchas

- `flutter_local_notifications` is in `pubspec.yaml` but unused in code — dependency exists without implementation
- Test coverage is minimal (single smoke test that only checks title text renders)
- `AnimatedBuilder` is used at line 258 — correct Flutter API, not a typo
- Working directory for CLI commands is `hydration_tracker/`, not the repo root

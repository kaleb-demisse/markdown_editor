# Markdown Editor

A minimalist, cross-platform Markdown note-taking and writing application built with Flutter and Firebase. Designed for distraction-free writing across desktop, web, and mobile with monochrome light and dark themes.

## Features

- **Markdown Writing & Live Preview** — Switch between **Write**, **Split** (wide screens), and **Preview** modes with a built-in formatting toolbar, Undo/Redo, monospace or sans-serif editor typography, and live word, character, and reading-time statistics.
- **Customizable Note Surfaces** — Notes default to a clean white background in light mode (adapting to neutral charcoal in dark mode), with a selectable palette of subtle paper and grayscale shades.
- **Light & Neutral Dark Themes** — Switch between System, Light, and pure-grayscale Dark modes with persisted theme preferences.
- **Search, Sort & Organization** — Filter notes instantaneously by title, content, or optional category; sort by update date, title, or word count; pin key notes to the top; and toggle between grid and list views.
- **Import & Export `.md` Files** — Import `.md` / `.markdown` / `.txt` files directly into your library and export any note back to Markdown across Android, Linux, macOS, Windows, and Web.
- **Cloud Sync & Accounts** — Email/password authentication, password reset, account statistics, and real-time synchronization backed by Firebase Authentication and Cloud Firestore (via FlutterFire on Android/Web/Apple/Windows and Firebase REST on Linux desktop).
- **Keyboard Shortcuts** — Desktop and web shortcuts for Save (`Ctrl/Cmd + S`), Bold (`Ctrl/Cmd + B`), Italic (`Ctrl/Cmd + I`), Link (`Ctrl/Cmd + K`), Toggle Preview (`Ctrl/Cmd + Shift + P`), New Note (`Ctrl/Cmd + N`), and Search (`Ctrl/Cmd + F`).

## Tech Stack

- **Framework:** Flutter (`material_ui`, `google_fonts`)
- **Markdown Rendering:** `flutter_markdown_plus`
- **Backend & Sync:** `firebase_core`, `firebase_auth`, `cloud_firestore`, `http`
- **Local Preferences & Files:** `shared_preferences`, `file_picker`, `path_provider`

## Project Structure

```text
lib/
├── main.dart                         # App bootstrap and reactive auth routing
├── models/
│   └── note.dart                     # Note data model and Markdown metrics
├── screens/
│   ├── home_screen.dart              # Search, sort, pin, import, and note library
│   ├── note_editor.dart              # Create note screen
│   ├── edit_note.dart                # Edit note screen
│   ├── note_reader.dart              # Distraction-free note reader and export
│   ├── log_in.dart                   # Email sign-in and password reset
│   ├── sign_up.dart                  # Account registration
│   └── settings_screen.dart          # Account stats, appearance settings, sign-out
├── services/
│   ├── app_services.dart             # Platform backend selector
│   ├── auth_service.dart             # Authentication interface
│   ├── notes_service.dart            # Notes repository interface
│   ├── flutterfire_backend.dart      # FlutterFire implementation
│   ├── linux_firebase_rest_backend.dart # Linux Firebase Auth/Firestore REST client
│   └── markdown_file_service.dart    # Cross-platform .md import/export
├── theme/
│   ├── app_theme.dart                # Monochrome theme tokens and note palette
│   ├── markdown_style.dart           # Editorial Markdown stylesheet
│   └── theme_controller.dart         # Persisted ThemeMode controller
├── utils/
│   ├── markdown_formatter.dart       # Selection-aware formatting transforms
│   └── note_query.dart               # Filtering and sorting helpers
└── widgets/
    ├── markdown_editor_view.dart     # Shared Write/Split/Preview editor
    ├── markdown_toolbar.dart         # Formatting ribbon
    ├── note_card.dart                # Library card preview
    └── note_color_picker.dart        # Background swatch selector
```

## Getting Started

### Prerequisites

- Flutter SDK (`>= 3.47.0`, Dart `^3.12.0`)
- A Firebase project with **Email/Password Authentication** and **Cloud Firestore** enabled

### Firebase Setup

Sensitive Firebase configuration files are excluded via `.gitignore`. Before running locally:

1. Generate `lib/firebase_options.dart` with the FlutterFire CLI:
   ```bash
   flutterfire configure
   ```
   Or copy [lib/firebase_options.example.dart](lib/firebase_options.example.dart) to `lib/firebase_options.dart` (renaming `ExampleFirebaseOptions` to `DefaultFirebaseOptions`) and fill in your project keys. See [.env.example](.env.example) for the required configuration fields.
2. For Android builds, place your `google-services.json` inside `android/app/`.
3. For Apple builds, place `GoogleService-Info.plist` inside `ios/Runner/` and `macos/Runner/`.

### Install & Run

```bash
flutter pub get

# Linux Desktop
flutter run -d linux

# Chrome (Web)
flutter run -d chrome

# Android
flutter run
```

## Testing & Verification

```bash
flutter analyze
flutter test
```

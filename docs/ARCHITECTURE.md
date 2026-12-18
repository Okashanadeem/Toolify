# Architecture & Build Guide

## Tech Stack
- **Framework**: Flutter (Dart, Material 3) — native ARM AOT compilation, no WebView/browser wrapper.
- **Target Platform**: Android (`com.okashadev.my_tools`).
- **CI / APK Builder**: GitHub Actions (`.github/workflows/build-apk.yml`).

---

## Directory Structure

```text
Toolify/
├── .github/workflows/
│   └── build-apk.yml          # Automated APK build & artifact upload
├── android/                   # Android native project & manifest (<queries> for https/tel)
├── docs/
│   ├── ARCHITECTURE.md        # This file
│   ├── MONTHLY_RATE_LIST_SPEC.md
│   └── demo_rate_list.csv     # Sample CSV matching bulk import schema
├── lib/
│   ├── main.dart              # MyToolsApp entry point & Material 3 themes
│   ├── models/
│   │   └── tool_item.dart     # Tool registry metadata
│   ├── pages/
│   │   ├── shell_page.dart    # Scaffold, AppBar, Drawer & page switcher
│   │   ├── home_page.dart     # Minimal Home dashboard
│   │   └── about_page.dart    # Developer info & contact actions
│   └── widgets/
│       └── app_sidebar.dart   # Drawer with tools list & bottom-pinned About tile
├── test/
│   └── widget_test.dart       # Widget smoke tests
└── pubspec.yaml
```

---

## Navigation & UI Design Principles
1. **Minimal UI**: Clean neutral surface palette, crisp typography, generous spacing, and zero clutter.
2. **Sidebar Pattern**:
   - Top header: App identity (`My Tools`).
   - Middle (`Expanded` scrollable `ListView`): `Home` + registered tools.
   - Bottom (pinned outside `Expanded`): `Divider` + `About / Contact Developer`.
3. **Offline-First**: All tools persist data locally on the phone without requiring an internet connection.

---

## GitHub Actions APK Workflow

The workflow in `.github/workflows/build-apk.yml` runs on `push` to `main`, `pull_request` to `main`, and manual `workflow_dispatch`:
1. Sets up Java 17 (Temurin) and Flutter (`stable` channel with caching).
2. Prepares Android Gradle/wrapper files matching the installed Flutter SDK while preserving `android/app/src/main/AndroidManifest.xml`.
3. Runs `flutter pub get`, `flutter analyze --no-fatal-infos`, and `flutter test`.
4. Builds `build/app/outputs/flutter-apk/app-release.apk` via `flutter build apk --release`.
5. Uploads the APK as the `my-tools-apk` GitHub Actions artifact.

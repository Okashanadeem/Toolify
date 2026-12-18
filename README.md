# My Tools (Toolify)

A fast, offline-first, native Android mobile app built with **Flutter (Dart)** by **Okasha Nadeem**.

- **Developer**: Okasha Nadeem
- **Portfolio**: [https://okashadev.vercel.app](https://okashadev.vercel.app)
- **Contact**: `03013343169`

---

## Project Overview

**My Tools** is a minimal-UI utility suite designed for everyday offline use on Android. All data is stored locally on the device.

### Phase 1 — Core App Shell (Completed)
- **Home Page**: Minimal dashboard listing available and upcoming tools.
- **Sidebar Drawer**: Navigation drawer listing all tools with **About / Contact Developer** pinned to the bottom.
- **About / Contact Developer Page**: Developer info, clickable portfolio link, dialer link, and copy-to-clipboard actions.
- **Automated GitHub APK Builder**: GitHub Actions workflow (`.github/workflows/build-apk.yml`) that runs `flutter analyze`, `flutter test`, builds the release APK, and uploads `my-tools-apk` as a downloadable artifact.

### Phase 2 — Monthly Rate List (Next)
- Section-based item catalog (create/edit/delete sections and items with name, price, and optional code).
- Bulk CSV import with a downloadable **Demo CSV** template.
- Instant item search.
- Step-by-step **Counter (Wizard)** mode + **List** mode with section totals and budget/cash/qarz reconciliation (ported from `Monthly Rate List.html`).
- Local phone storage + **Monthly Records** history.
- **PDF Export** matching the A4 two-column RTL rate list and summary sheet layout.

### Phase 3 — Late Attendance Tracker (Planned)
- Month-based late student attendance tracking stored locally on the device.

---

## Documentation

- [App Architecture & CI Guide](docs/ARCHITECTURE.md)
- [Monthly Rate List Tool Specification](docs/MONTHLY_RATE_LIST_SPEC.md)
- [Demo CSV Template](docs/demo_rate_list.csv)

---

## Building the APK via GitHub Actions

1. Push to `main` (or open the **Actions** tab on GitHub and manually run **Build Android APK**).
2. Wait for the workflow to complete (`Analyze Dart code` -> `Run widget tests` -> `Build release APK` -> `Upload APK artifact`).
3. Download the **`my-tools-apk`** artifact from the workflow summary and install `app-release.apk` on your Android device.

## Local Development

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

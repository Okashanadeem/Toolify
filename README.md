# My Tools (Toolify)

A minimal, fast native Android mobile app built with **Flutter (Dart)** by **Okasha Nadeem**.

## Features (Phase 1)
- **Home Page**: Clean minimal dashboard listing available and upcoming tools.
- **Sidebar Navigation**: Quick access to all tools, with **About / Contact Developer** pinned at the bottom.
- **About / Contact Developer Page**: Developer info, portfolio link (`https://okashadev.vercel.app`), and direct phone contact (`03013343169`).
- **GitHub APK Builder**: Automated GitHub Actions workflow (`.github/workflows/build-apk.yml`) that builds and uploads the Android APK on every push to `main` or manual trigger.

## Upcoming Tools (Phase 2+)
- **Monthly Rate List**: Create, edit, and delete items, save in local phone storage, and bulk item upload.
- **Late Attendance Tracker**: Month-based late student attendance tracking.

## Building APK on GitHub
1. Push to `main` or open the **Actions** tab on GitHub and run **Build Android APK**.
2. Download the `my-tools-apk` artifact from the completed workflow run.

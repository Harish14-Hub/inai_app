# INAAI app icon

The default Flutter launcher icon is replaced with the inaai logo
(white wordmark and yellow dot on black) for Android, iOS, and web.
All icon sizes are already generated in this bundle, so the icon
changes even if you skip the generator step below.

## Apply

1. Extract this zip into the Flutter project root (the folder that
   contains `pubspec.yaml`), overwriting existing files. Extract it
   last, after the earlier bundles. Do not extract an older zip after it.
2. Run:
   ```
   flutter pub get
   dart run flutter_launcher_icons
   flutter clean
   flutter pub get
   ```
3. Rebuild and reinstall the app (for example `flutter run`, or
   `flutter build apk --release` and install the APK).

## If the old Flutter icon still shows

Android and iOS cache launcher icons. Uninstall the old app from the
phone first, then install the new build. A hot reload or hot restart
does not update the launcher icon.

## Files

- `assets/icon/app_icon.png` - 1024x1024 source icon
- `assets/icon/app_icon_foreground.png` - transparent adaptive-icon foreground
- `android/app/src/main/res/mipmap-*/ic_launcher*.png` - Android icons, all densities
- `android/app/src/main/res/mipmap-anydpi-v26/` - adaptive icon XML
- `ios/Runner/Assets.xcassets/AppIcon.appiconset/` - iOS icon set
- `web/icons/` and `web/favicon.png` - web icons
- `pubspec.yaml` - adds `flutter_launcher_icons` and its config

# INAAI Flutter app — full web parity + FCM

## Apply
1. Extract zip: `app/` over Flutter project, `backend/` over backend project. Old app zip extract pannadha.
2. App: `flutter pub get`, `.env` la `API_URL=http://localhost:4000` (Chrome) / PC IP (phone, same Wi-Fi).
3. Backend: `npx prisma db push` + `npx prisma generate`, restart.
4. `flutter analyze` run panni errors irundha screenshot anuppu (inga Flutter SDK illa, compile test pannala).

## Firebase / FCM setup (neeye pannanum)
1. Firebase Console -> project create -> Android app add (package name un app oda) -> `google-services.json` download panni `android/app/` la podu. iOS-na `GoogleService-Info.plist` Runner-la.
2. `android/build.gradle` classpath google-services + `android/app/build.gradle` plugin `com.google.gms.google-services` (FlutterFire docs).
3. Backend `.env`: Firebase Console -> Project settings -> Service accounts -> Generate private key. JSON-la irundhu:
   FIREBASE_PROJECT_ID=, FIREBASE_CLIENT_EMAIL=, FIREBASE_PRIVATE_KEY="-----BEGIN... \n ...\n"
   Never share/commit.
4. AndroidManifest: POST_NOTIFICATIONS, CAMERA, INTERNET permissions (AndroidManifest-changes.txt paar).
5. Google login: `.env` GOOGLE_SERVER_CLIENT_ID=<web client id>.

## Notifications
Login aanadhum token backend-ku pogum. Appointment create / check-in / reminder-na push varum. Tap panna app open aagum. Firebase setup illana app normal-a work aagum, push mattum varadhu.

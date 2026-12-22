# Inaai Flutter App (premium)

## Setup
1. `flutter create Inaai_app`
2. Replace `Inaai_app/lib/` with this `lib/`, replace `pubspec.yaml` with this one.
3. Android camera permission: in `android/app/src/main/AndroidManifest.xml` inside <manifest> add:
   `<uses-permission android:name="android.permission.CAMERA"/>`
   and in <application> add `android:usesCleartextTraffic="true"` (local http backend testing only; remove for production https).
4. `flutter pub get`
5. Backend run pannitu, phone + PC same Wi-Fi:
   `flutter run --dart-define=API_URL=http://<PC-IP>:4000`
   PC IP: `ipconfig` -> IPv4. Emulator-na default 10.0.2.2 work aagum, define theva illa.
6. Login: owner / team / admin ella role-um work aagum.

## Screens
Login/Register/Forgot OTP, Onboarding, Home, Appointments+Visitors, Create appointment + pass QR + WhatsApp/Email share, Verify camera scan + history, Templates + Edit pass + Create my own, Team, Analytics, Billing + Razorpay checkout, Profile & Settings OTP password, Admin dashboard/plans toggle/users.

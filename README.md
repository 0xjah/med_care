# Med-Care (Phase 3: Firebase)

Clinic appointment booking app. Visual Programming project, ASU 2026-1.

## Run

```
flutter pub get
flutter run                          # real Firebase (project med-care-asu-2611)
flutter run --dart-define=DEMO=true  # offline, sample data, demo accounts below
```

Demo mode accounts (password `123456`): `laith@medcare.jo` (patient), `staff@medcare.jo` (staff).

## Firebase

- **Auth:** email/password and Google (`signInWithPopup` on web, `signInWithProvider` on Android and iOS).
- **Firestore:** `users`, `doctors`, `appointments`, `slots`. Rules are in `firestore.rules`; deploy with
  `firebase deploy --only firestore:rules`.
- **Double booking:** each booking writes `slots/{doctor_time}` in the same transaction as the appointment.
  If the slot document already exists the transaction fails, so two patients can never hold one time.
- **Staff accounts:** sign up normally, then in the Firebase console set `users/{uid}.role` to `staff`.
  The first staff sign-in fills the `doctors` collection with the six sample doctors if it is empty.
- **Google on Android:** add the debug SHA-1 to the Android app in the Firebase console
  (`cd android && ./gradlew signingReport`).

## Tests

```
flutter test                                              # 30 tests
flutter test test/screenshots_test.dart --update-goldens  # regenerate test/screenshots/*.png
```

- `test/app_state_test.dart`: auth, slots, booking, reschedule, cancel and undo, staff check-in
- `test/flows_test.dart`: UI flows driven through the real screens
- `test/screenshots_test.dart`: renders every screen in light and dark mode

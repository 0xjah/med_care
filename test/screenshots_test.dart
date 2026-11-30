// Renders every screen to PNG with the real fonts.
// Run: flutter test test/screenshots_test.dart --update-goldens
// Output: test/screenshots/*.png
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:med_care/app_state.dart';
import 'package:med_care/data/demo_backend.dart';
import 'package:med_care/main.dart';
import 'package:med_care/screens/doctors_screen.dart';
import 'package:provider/provider.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  late AppState state;

  Future<NavigatorState> pumpApp(
    WidgetTester t, {
    bool signedIn = true,
    String? as,
    ThemeMode mode = ThemeMode.light,
  }) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    debugDisableShadows = false; // render real soft shadows like a device
    addTearDown(t.view.reset);
    DateTime now() => DateTime(2026, 11, 29, 10, 40);
    state = AppState(DemoBackend(clock: now), clock: now)..setThemeMode(mode);
    await t.pump();
    if (signedIn) await state.signIn(as ?? 'laith@medcare.jo', '123456');
    await t.pumpWidget(
      ChangeNotifierProvider.value(value: state, child: const MedCareApp()),
    );
    // Decode the Google logo up front so it is in the first frame we capture.
    await t.runAsync(
      () => precacheImage(
        const AssetImage('assets/images/google_g.png'),
        t.element(find.byType(MedCareApp)),
      ),
    );
    await t.pumpAndSettle();
    return t.state<NavigatorState>(find.byType(Navigator));
  }

  Future<void> shot(WidgetTester t, String name) async {
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MedCareApp),
      matchesGoldenFile('screenshots/$name.png'),
    );
    debugDisableShadows = true; // the test framework checks this is restored
  }

  testWidgets('01 sign in', (t) async {
    await pumpApp(t, signedIn: false);
    await shot(t, '01_sign_in');
  });

  testWidgets('02 sign up with validation', (t) async {
    final nav = await pumpApp(t, signedIn: false);
    nav.pushNamed(Routes.signUp);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).at(0), 'Saleh Ayed');
    await t.enterText(find.byType(TextFormField).at(1), 'saleh@mail');
    await t.tap(find.text('Create Account').last);
    await shot(t, '02_sign_up_validation');
  });

  testWidgets('03 doctors', (t) async {
    final nav = await pumpApp(t);
    nav.pushReplacementNamed(Routes.home);
    await shot(t, '03_doctors');
  });

  testWidgets('04 book', (t) async {
    final nav = await pumpApp(t);
    nav.pushReplacementNamed(Routes.home);
    await t.pumpAndSettle();
    nav.pushNamed(Routes.book, arguments: BookArgs(state.doctorById('d1')));
    await t.pumpAndSettle();
    await Scrollable.ensureVisible(
      t.element(find.text('14:30')),
      alignment: 0.5,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('14:30'));
    await t.scrollUntilVisible(
      find.byType(TextFormField),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.enterText(
      find.byType(TextFormField),
      'Chest tightness when climbing stairs',
    );
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 1000));
    await shot(t, '04_book');
  });

  testWidgets('05 confirmed', (t) async {
    final nav = await pumpApp(t);
    final a = await state.book(
      state.doctorById('d1'),
      DateTime(2026, 11, 29, 14, 30),
      'Chest tightness when climbing stairs',
    );
    nav.pushReplacementNamed(Routes.confirmed, arguments: a);
    await shot(t, '05_booking_confirmed');
  });

  testWidgets('06 appointments', (t) async {
    final nav = await pumpApp(t);
    nav.pushReplacementNamed(Routes.home);
    await t.pumpAndSettle();
    await t.tap(find.text('Appointments').last);
    await shot(t, '06_appointments');
  });

  testWidgets('07 profile', (t) async {
    final nav = await pumpApp(t);
    nav.pushReplacementNamed(Routes.home);
    await t.pumpAndSettle();
    await t.tap(find.text('Profile').last);
    await shot(t, '07_profile');
  });

  testWidgets('08 edit profile', (t) async {
    final nav = await pumpApp(t);
    nav.pushNamed(Routes.editProfile);
    await shot(t, '08_edit_profile');
  });

  testWidgets('09 staff dashboard dark', (t) async {
    final nav = await pumpApp(t, as: 'staff@medcare.jo', mode: ThemeMode.dark);
    nav.pushReplacementNamed(Routes.staff);
    await shot(t, '09_staff_dashboard_dark');
  });

  testWidgets('10 doctors dark', (t) async {
    final nav = await pumpApp(t, mode: ThemeMode.dark);
    nav.pushReplacementNamed(Routes.home);
    await shot(t, '10_doctors_dark');
  });

  testWidgets('11 cancel dialog', (t) async {
    final nav = await pumpApp(t);
    nav.pushReplacementNamed(Routes.home);
    await t.pumpAndSettle();
    await t.tap(find.text('Appointments').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel Visit').first);
    await t.pumpAndSettle();
    await shot(t, '11_cancel_dialog');
  });

  testWidgets('12 staff actions', (t) async {
    final nav = await pumpApp(t, as: 'staff@medcare.jo');
    nav.pushReplacementNamed(Routes.staff);
    await t.pumpAndSettle();
    await t.tap(find.text('Dana Hijazi'));
    await shot(t, '12_staff_check_in');
  });
}

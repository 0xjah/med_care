// UI tests: drive the real screens the way a user would (demo backend, fixed clock).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:med_care/app_state.dart';
import 'package:med_care/data/demo_backend.dart';
import 'package:med_care/main.dart';
import 'package:provider/provider.dart';

import 'fonts.dart';

DateTime fixedNow() => DateTime(2026, 11, 29, 10, 40);

Future<AppState> startApp(WidgetTester t) async {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final state = AppState(DemoBackend(clock: fixedNow), clock: fixedNow);
  await t.pumpWidget(
    ChangeNotifierProvider.value(value: state, child: const MedCareApp()),
  );
  await t.pumpAndSettle();
  return state;
}

Future<void> signIn(WidgetTester t, String email, String password) async {
  await t.enterText(find.widgetWithText(TextFormField, 'Email'), email);
  await t.enterText(find.widgetWithText(TextFormField, 'Password'), password);
  await t.tap(find.text('Sign In'));
  await t.pumpAndSettle();
}

Future<void> openDoctor(WidgetTester t, String name) async {
  await t.scrollUntilVisible(
    find.text(name),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await t.tap(find.text(name));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('sign-in form shows field errors and refuses wrong passwords', (
    t,
  ) async {
    await startApp(t);
    await t.tap(find.text('Sign In'));
    await t.pumpAndSettle();
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);

    await signIn(t, 'laith@medcare.jo', 'wrong-pass');
    expect(find.text('Email or password is wrong'), findsOneWidget);
    expect(find.text('AVAILABLE THIS WEEK'), findsNothing);
  });

  testWidgets('patient signs in, books a slot and sees it under Appointments', (
    t,
  ) async {
    final state = await startApp(t);
    await signIn(t, 'laith@medcare.jo', '123456');
    expect(find.text('AVAILABLE THIS WEEK'), findsOneWidget);

    await openDoctor(t, 'Dr. Nour Abbadi');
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
    await t.enterText(find.byType(TextFormField), 'Prescription renewal');
    await t.tap(find.text('Book Visit'));
    await t.pumpAndSettle();

    expect(find.text("You're Booked"), findsOneWidget);
    expect(
      state.myUpcoming.any(
        (a) => a.doctorId == 'd5' && a.start == DateTime(2026, 11, 29, 14, 30),
      ),
      isTrue,
    );
    expect(state.isSlotFree('d5', DateTime(2026, 11, 29, 14, 30)), isFalse);

    await t.tap(find.text('View Appointments'));
    await t.pumpAndSettle();
    expect(find.text('Dr. Nour Abbadi'), findsOneWidget);
  });

  testWidgets('booking needs a reason for the visit', (t) async {
    await startApp(t);
    await signIn(t, 'laith@medcare.jo', '123456');
    await openDoctor(t, 'Dr. Nour Abbadi');
    await Scrollable.ensureVisible(
      t.element(find.text('14:30')),
      alignment: 0.5,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('14:30'));
    await t.pump();
    await t.tap(find.text('Book Visit'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byType(TextFormField),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('Tell the clinic briefly why you are coming'),
      findsOneWidget,
    );
  });

  testWidgets('cancel asks first, then undo restores the visit', (t) async {
    final state = await startApp(t);
    await signIn(t, 'laith@medcare.jo', '123456');
    await t.tap(find.text('Appointments').last);
    await t.pumpAndSettle();
    final before = state.myUpcoming.length;

    await t.tap(find.text('Cancel Visit').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Keep Visit'));
    await t.pumpAndSettle();
    expect(state.myUpcoming.length, before);

    await t.tap(find.text('Cancel Visit').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel Visit').last);
    await t.pumpAndSettle();
    expect(state.myUpcoming.length, before - 1);

    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect(state.myUpcoming.length, before);
  });

  testWidgets('staff account opens the dashboard and checks a patient in', (
    t,
  ) async {
    await startApp(t);
    await signIn(t, 'staff@medcare.jo', '123456');
    expect(find.text('Today'), findsWidgets);
    await t.tap(find.text('Dana Hijazi'));
    await t.pumpAndSettle();
    await t.tap(find.text('Check In'));
    await t.pumpAndSettle();
    expect(find.text('Dana Hijazi checked in'), findsOneWidget);
  });

  testWidgets('theme switch changes the app to dark mode', (t) async {
    final state = await startApp(t);
    await signIn(t, 'laith@medcare.jo', '123456');
    await t.tap(find.text('Profile').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Dark'));
    await t.pumpAndSettle();
    expect(state.themeMode, ThemeMode.dark);
    expect(
      Theme.of(t.element(find.text('Profile').first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('sign out returns to the sign-in screen', (t) async {
    final state = await startApp(t);
    await signIn(t, 'laith@medcare.jo', '123456');
    await t.tap(find.text('Profile').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Sign Out'));
    await t.pumpAndSettle();
    expect(state.currentUser, isNull);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('edit profile saves through the form and returns to Profile', (
    t,
  ) async {
    final state = await startApp(t);
    await signIn(t, 'laith@medcare.jo', '123456');
    await t.tap(find.text('Profile').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Edit'));
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextFormField).at(1), '0791');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(
      find.text('Enter a Jordanian mobile number, like 079 512 3480'),
      findsOneWidget,
    );

    await t.enterText(find.byType(TextFormField).at(0), 'Laith D. Yacoub');
    await t.enterText(find.byType(TextFormField).at(1), '0795554444');
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(state.currentUser!.name, 'Laith D. Yacoub');
    expect(state.currentUser!.phone, '0795554444');
    expect(
      find.text('Profile saved'),
      findsOneWidget,
    ); // shown by Profile from the popped result
  });

  testWidgets('staff drawer shows the account header', (t) async {
    await startApp(t);
    await signIn(t, 'staff@medcare.jo', '123456');
    await t.tap(find.byTooltip('Menu'));
    await t.pumpAndSettle();
    expect(find.byType(UserAccountsDrawerHeader), findsOneWidget);
    expect(find.text('staff@medcare.jo'), findsOneWidget);
  });
}

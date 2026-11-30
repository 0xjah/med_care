import 'package:flutter_test/flutter_test.dart';
import 'package:med_care/app_state.dart';
import 'package:med_care/data/backend.dart';
import 'package:med_care/data/demo_backend.dart';
import 'package:med_care/models.dart';

// Fixed clock: Sunday 29 Nov 2026, 10:40.
DateTime fixedNow() => DateTime(2026, 11, 29, 10, 40);

/// AppState on the demo backend, with all initial stream events delivered.
Future<AppState> make() async {
  final s = AppState(DemoBackend(clock: fixedNow), clock: fixedNow);
  await pumpEvents();
  return s;
}

Future<void> pumpEvents() => Future<void>.delayed(Duration.zero);

Future<AppState> signedIn([String email = 'laith@medcare.jo']) async {
  final s = await make();
  expect(await s.signIn(email, '123456'), isNull);
  await pumpEvents();
  return s;
}

void main() {
  group('auth', () {
    test('sign in checks email and password', () async {
      final s = await make();
      expect(
        await s.signIn('nobody@mail.jo', '123456'),
        'Email or password is wrong',
      );
      expect(
        await s.signIn('laith@medcare.jo', 'wrong1'),
        'Email or password is wrong',
      );
      expect(await s.signIn(' Laith@MedCare.jo ', '123456'), isNull);
      await pumpEvents();
      expect(s.currentUser!.name, 'Laith Yacoub');
      await s.signOut();
      await pumpEvents();
      expect(s.currentUser, isNull);
    });

    test('sign up creates a patient and rejects duplicate emails', () async {
      final s = await make();
      expect(await s.signUp('Saleh Ayed', 'saleh@mail.jo', 'abcdef'), isNull);
      await pumpEvents();
      expect(s.currentUser!.isStaff, isFalse);
      expect(
        await s.signUp('Saleh Ayed', 'saleh@mail.jo', 'abcdef'),
        isNotNull,
      );
    });

    test('google sign-in creates a patient session', () async {
      final s = await make();
      expect(await s.signInWithGoogle(), isNull);
      await pumpEvents();
      expect(s.currentUser!.email, 'sara.demo@gmail.com');
      expect(s.currentUser!.isStaff, isFalse);
    });

    test('profile edits are saved', () async {
      final s = await signedIn();
      expect(
        await s.updateProfile(
          name: 'Laith D. Yacoub',
          phone: '0791112222',
          dateOfBirth: '1 Jan 2004',
          bloodType: 'A+',
        ),
        isNull,
      );
      await pumpEvents();
      expect(s.currentUser!.name, 'Laith D. Yacoub');
      expect(s.currentUser!.bloodType, 'A+');
    });
  });

  group('slots', () {
    test('booking days skip Friday and past slots are not free', () async {
      final s = await signedIn();
      expect(s.bookingDays.any((d) => d.weekday == DateTime.friday), isFalse);
      expect(
        s.isSlotFree('d5', DateTime(2026, 11, 29, 10, 0)),
        isFalse,
      ); // already passed
      expect(s.isSlotFree('d5', DateTime(2026, 11, 29, 11, 0)), isTrue);
    });

    test('search filters by name, specialty and chip', () async {
      final s = await make();
      expect(s.searchDoctors('haddad', null).single.id, 'd1');
      expect(s.searchDoctors('pedia', null).single.id, 'd3');
      expect(s.searchDoctors('', 'Dentistry').single.id, 'd6');
      expect(s.searchDoctors('haddad', 'Dentistry'), isEmpty);
    });
  });

  group('appointments', () {
    test('book, reschedule, cancel and undo keep slots consistent', () async {
      final s = await signedIn();
      final doc = s.doctorById('d5');
      final slot = DateTime(2026, 11, 30, 9, 30);

      final a = await s.book(doc, slot, 'Check-up');
      await pumpEvents();
      expect(s.isSlotFree('d5', slot), isFalse);
      expect(s.myUpcoming.map((x) => x.id), contains(a.id));
      expect(
        () => s.book(doc, slot, 'Again'),
        throwsA(isA<SlotTakenException>()),
      );

      final later = DateTime(2026, 11, 30, 13, 0);
      await s.reschedule(a, later, 'Check-up and blood test');
      await pumpEvents();
      expect(s.isSlotFree('d5', slot), isTrue);
      expect(s.isSlotFree('d5', later), isFalse);

      expect(await s.cancel(a), isNull);
      await pumpEvents();
      expect(s.isSlotFree('d5', later), isTrue);
      expect(
        s.myPast.singleWhere((x) => x.id == a.id).status,
        AppointmentStatus.cancelled,
      );

      expect(await s.restore(a), isNull); // undo
      await pumpEvents();
      expect(s.isSlotFree('d5', later), isFalse);
    });

    test('undo fails when someone else took the slot meanwhile', () async {
      final backend = DemoBackend(clock: fixedNow);
      final s = AppState(backend, clock: fixedNow);
      await pumpEvents();
      await s.signIn('laith@medcare.jo', '123456');
      await pumpEvents();
      final a = s.myUpcoming.first;
      await s.cancel(a);
      final other = UserProfile(uid: 'u-x', name: 'Other', email: 'x@mail.jo');
      await backend.book(
        other,
        s.doctorById(a.doctorId),
        a.start,
        'Grabbed it',
      );
      expect(await s.restore(a), 'This slot was just taken');
    });

    test('staff view lists a day in time order and check-in works', () async {
      final s = await signedIn('staff@medcare.jo');
      final today = await s.appointmentsOn(DateTime(2026, 11, 29)).first;
      expect(today, isNotEmpty);
      for (var i = 1; i < today.length; i++) {
        expect(today[i].start.isBefore(today[i - 1].start), isFalse);
      }
      final booked = today.firstWhere(
        (a) => a.status == AppointmentStatus.booked,
      );
      expect(await s.checkIn(booked), isNull);
      final after = await s.appointmentsOn(DateTime(2026, 11, 29)).first;
      expect(
        after.firstWhere((a) => a.id == booked.id).status,
        AppointmentStatus.checkedIn,
      );
    });
  });
}

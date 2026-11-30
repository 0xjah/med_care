import 'dart:async';

import 'package:flutter/material.dart' show DateUtils;

import '../models.dart';
import 'backend.dart';

/// The doctor directory. Also used to seed Firestore the first time a staff account signs in.
const demoDoctors = [
  Doctor(
    id: 'd1',
    name: 'Dr. Rania Haddad',
    specialty: 'Cardiology',
    clinic: 'Khalda Medical Center',
    yearsOfExperience: 12,
    about:
        'Heart health, blood pressure and cholesterol follow-ups. Speaks Arabic and English.',
  ),
  Doctor(
    id: 'd2',
    name: 'Dr. Omar Khalil',
    specialty: 'Dermatology',
    clinic: 'Sweifieh Clinics',
    yearsOfExperience: 9,
    about: 'Skin, hair and nail conditions, acne treatment and mole checks.',
  ),
  Doctor(
    id: 'd3',
    name: 'Dr. Lina Mansour',
    specialty: 'Pediatrics',
    clinic: 'Khalda Medical Center',
    yearsOfExperience: 15,
    about:
        'Care for children from birth to 16: check-ups, vaccinations and common illnesses.',
  ),
  Doctor(
    id: 'd4',
    name: 'Dr. Sami Odeh',
    specialty: 'Orthopedics',
    clinic: 'Al-Rabieh Clinic',
    yearsOfExperience: 11,
    about:
        'Joint, back and sports injuries, fractures and physiotherapy plans.',
  ),
  Doctor(
    id: 'd5',
    name: 'Dr. Nour Abbadi',
    specialty: 'General practice',
    clinic: 'Sweifieh Clinics',
    yearsOfExperience: 7,
    about: 'First visits, general check-ups, prescriptions and referrals.',
  ),
  Doctor(
    id: 'd6',
    name: 'Dr. Khaled Rawashdeh',
    specialty: 'Dentistry',
    clinic: 'Al-Rabieh Clinic',
    yearsOfExperience: 10,
    about: 'Cleaning, fillings, root canal treatment and dental check-ups.',
  ),
];

/// In-memory backend with sample data. Used by tests and `--dart-define=DEMO=true`.
class DemoBackend implements Backend {
  DemoBackend({DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _seed();
  }

  final DateTime Function() _clock;
  final _changes = StreamController<void>.broadcast();
  final _passwords = <String, String>{};
  final _users = <String, UserProfile>{}; // by email
  final _appointments = <Appointment>[];
  UserProfile? _current;
  int _nextId = 4822;

  @override
  bool get isDemo => true;

  void _changed() => _changes.add(null);

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  // ---------- auth ----------
  @override
  Stream<UserProfile?> get user => _watch(() => _current);

  @override
  Future<void> signIn(String email, String password) async {
    final key = email.trim().toLowerCase();
    if (!_users.containsKey(key) || _passwords[key] != password) {
      throw const BackendException('Email or password is wrong');
    }
    _current = _users[key];
    _changed();
  }

  @override
  Future<void> signUp(String name, String email, String password) async {
    final key = email.trim().toLowerCase();
    if (_users.containsKey(key)) {
      throw const BackendException('An account with this email already exists');
    }
    _users[key] = UserProfile(uid: 'u-$key', name: name.trim(), email: key);
    _passwords[key] = password;
    _current = _users[key];
    _changed();
  }

  @override
  Future<void> signInWithGoogle() async {
    const email = 'sara.demo@gmail.com';
    _users.putIfAbsent(
      email,
      () => UserProfile(uid: 'u-$email', name: 'Sara Haddad', email: email),
    );
    _current = _users[email];
    _changed();
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _changed();
  }

  @override
  Future<void> updateProfile(UserProfile profile) async {
    _users[profile.email] = profile;
    if (_current?.uid == profile.uid) _current = profile;
    _changed();
  }

  // ---------- data ----------
  @override
  Stream<List<Doctor>> doctors() => _watch(() => demoDoctors);

  @override
  Stream<Set<String>> takenSlots(DateTime from) => _watch(
    () => {
      for (final a in _appointments)
        if (a.isActive && !a.start.isBefore(from)) a.slotKey,
    },
  );

  @override
  Stream<List<Appointment>> myAppointments(String uid) =>
      _watch(() => _appointments.where((a) => a.patientUid == uid).toList());

  @override
  Stream<List<Appointment>> appointmentsOn(DateTime day) => _watch(
    () =>
        _appointments.where((a) => DateUtils.isSameDay(a.start, day)).toList()
          ..sort((a, b) => a.start.compareTo(b.start)),
  );

  bool _taken(String key, {Appointment? ignore}) =>
      _appointments.any((a) => a != ignore && a.isActive && a.slotKey == key);

  @override
  Future<Appointment> book(
    UserProfile patient,
    Doctor doctor,
    DateTime slot,
    String reason,
  ) async {
    if (_taken(slotKeyOf(doctor.id, slot))) throw const SlotTakenException();
    final a = Appointment(
      id: 'MC-${_nextId++}',
      doctorId: doctor.id,
      patientUid: patient.uid,
      patientEmail: patient.email,
      patientName: patient.name,
      start: slot,
      reason: reason.trim(),
    );
    _appointments.add(a);
    _changed();
    return a;
  }

  @override
  Future<void> reschedule(Appointment a, DateTime slot, String reason) async {
    final live = _find(a);
    if (_taken(slotKeyOf(live.doctorId, slot), ignore: live)) {
      throw const SlotTakenException();
    }
    live
      ..start = slot
      ..reason = reason.trim();
    _changed();
  }

  @override
  Future<void> cancel(Appointment a) async {
    _find(a).status = AppointmentStatus.cancelled;
    _changed();
  }

  @override
  Future<void> restore(Appointment a) async {
    final live = _find(a);
    if (_taken(live.slotKey, ignore: live)) throw const SlotTakenException();
    live.status = AppointmentStatus.booked;
    _changed();
  }

  @override
  Future<void> checkIn(Appointment a) async {
    _find(a).status = AppointmentStatus.checkedIn;
    _changed();
  }

  Appointment _find(Appointment a) =>
      _appointments.firstWhere((x) => x.id == a.id);

  // ---------- sample data ----------
  void _seed() {
    final now = _clock();
    void addUser(UserProfile u, String pw) {
      _users[u.email] = u;
      _passwords[u.email] = pw;
    }

    addUser(
      UserProfile(
        uid: 'u-laith',
        name: 'Laith Yacoub',
        email: 'laith@medcare.jo',
        phone: '079 512 3480',
        dateOfBirth: '14 Mar 2004',
        bloodType: 'O+',
      ),
      '123456',
    );
    addUser(
      UserProfile(
        uid: 'u-staff',
        name: 'Reception, Khalda',
        email: 'staff@medcare.jo',
        isStaff: true,
      ),
      '123456',
    );

    final today = DateUtils.dateOnly(now);
    final days = <DateTime>[];
    for (var i = 0; days.length < 6; i++) {
      final d = today.add(Duration(days: i));
      if (d.weekday != DateTime.friday) days.add(d);
    }
    DateTime at(DateTime d, int h, int m) =>
        DateTime(d.year, d.month, d.day, h, m);
    void add(
      String doc,
      String uid,
      String name,
      DateTime start,
      String reason, [
      AppointmentStatus s = AppointmentStatus.booked,
    ]) => _appointments.add(
      Appointment(
        id: 'MC-${_nextId++}',
        doctorId: doc,
        patientUid: uid,
        patientEmail: '$uid@mail.jo',
        patientName: name,
        start: start,
        reason: reason,
        status: s,
      ),
    );

    // Laith's own history and upcoming visits.
    add(
      'd1',
      'u-laith',
      'Laith Yacoub',
      at(days[2], 10, 30),
      'Follow-up on blood pressure',
    );
    add(
      'd2',
      'u-laith',
      'Laith Yacoub',
      at(days[5], 9, 0),
      'Skin rash on the arm',
    );
    add(
      'd3',
      'u-laith',
      'Laith Yacoub',
      at(today.subtract(const Duration(days: 48)), 11, 0),
      'Vaccination for my brother',
      AppointmentStatus.completed,
    );
    add(
      'd4',
      'u-laith',
      'Laith Yacoub',
      at(today.subtract(const Duration(days: 87)), 13, 30),
      'Knee pain after football',
      AppointmentStatus.completed,
    );
    add(
      'd1',
      'u-laith',
      'Laith Yacoub',
      at(today.subtract(const Duration(days: 103)), 9, 30),
      'Check-up',
      AppointmentStatus.cancelled,
    );

    // Other patients, so the staff dashboard and taken slots look real.
    final others = [
      ('d1', 'Hala Saleh', 9, 30, 'Check-up'),
      ('d3', 'Yousef Nasser', 10, 0, 'Fever'),
      ('d1', 'Ahmad Zoubi', 10, 30, 'ECG review'),
      ('d3', 'Maha Qasem', 11, 0, 'Vaccination'),
      ('d4', 'Tareq Fayez', 11, 30, 'Back pain'),
      ('d1', 'Dana Hijazi', 13, 0, 'Check-up'),
      ('d2', 'Rami Saadeh', 13, 30, 'Acne treatment'),
      ('d5', 'Sara Obeidat', 14, 0, 'Prescription renewal'),
      ('d3', 'Omar Haddadin', 15, 0, 'Ear infection'),
      ('d6', 'Leen Shami', 15, 30, 'Tooth pain'),
    ];
    for (var i = 0; i < others.length; i++) {
      final (doc, name, h, m, reason) = others[i];
      final start = at(today, h, m);
      final status = i == 2
          ? AppointmentStatus.cancelled
          : start.isBefore(now)
          ? AppointmentStatus.checkedIn
          : AppointmentStatus.booked;
      add(
        doc,
        'u-${name.split(' ').first.toLowerCase()}',
        name,
        start,
        reason,
        status,
      );
    }
    for (final d in days.skip(1)) {
      add('d1', 'u-other', 'Patient', at(d, 9, 0), 'Check-up');
      add('d1', 'u-other', 'Patient', at(d, 11, 30), 'Check-up');
      add('d2', 'u-other', 'Patient', at(d, 10, 0), 'Check-up');
      add('d3', 'u-other', 'Patient', at(d, 14, 0), 'Check-up');
    }
  }
}

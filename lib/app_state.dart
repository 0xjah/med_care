import 'dart:async';

import 'package:flutter/material.dart';

import 'data/backend.dart';
import 'models.dart';

/// App-wide state shared with Provider.
/// Listens to the backend's live streams and keeps the latest values, so every
/// screen updates the moment something is added, changed or cancelled.
class AppState extends ChangeNotifier {
  AppState(this.backend, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _subs.add(backend.user.listen(_onUser));
    _subs.add(
      backend.doctors().listen((d) {
        doctors = d;
        doctorsLoaded = true;
        notifyListeners();
      }),
    );
  }

  final Backend backend;
  final DateTime Function() _clock;
  final _subs = <StreamSubscription<dynamic>>[];
  StreamSubscription<dynamic>? _mineSub, _takenSub;

  DateTime get now => _clock();
  bool get isDemo => backend.isDemo;

  // ---------- theme ----------
  ThemeMode themeMode = ThemeMode.system;
  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    notifyListeners();
  }

  // ---------- auth ----------
  UserProfile? currentUser;

  /// False until the first auth event arrives (used for the splash screen).
  bool authResolved = false;

  void _onUser(UserProfile? u) {
    final changedUser = u?.uid != currentUser?.uid;
    currentUser = u;
    authResolved = true;
    if (changedUser) {
      _mineSub?.cancel();
      _takenSub?.cancel();
      _mine = [];
      _taken = {};
      if (u != null) {
        _mineSub = backend.myAppointments(u.uid).listen((list) {
          _mine = list;
          notifyListeners();
        });
        _takenSub = backend.takenSlots(DateUtils.dateOnly(now)).listen((keys) {
          _taken = keys;
          notifyListeners();
        });
      }
    }
    notifyListeners();
  }

  /// Runs a backend call; returns null on success or a message to show.
  Future<String?> _run(Future<void> Function() call) async {
    try {
      await call();
      return null;
    } on BackendException catch (e) {
      return e.message;
    }
  }

  Future<String?> signIn(String email, String password) =>
      _run(() => backend.signIn(email, password));
  Future<String?> signUp(String name, String email, String password) =>
      _run(() => backend.signUp(name, email, password));
  Future<String?> signInWithGoogle() => _run(backend.signInWithGoogle);
  Future<void> signOut() => backend.signOut();

  /// Waits until the profile for the just-signed-in user has arrived.
  Future<UserProfile> signedInUser() async {
    if (currentUser != null) return currentUser!;
    final c = Completer<UserProfile>();
    void check() {
      if (currentUser != null && !c.isCompleted) c.complete(currentUser!);
    }

    addListener(check);
    try {
      return await c.future.timeout(const Duration(seconds: 15));
    } finally {
      removeListener(check);
    }
  }

  Future<String?> updateProfile({
    required String name,
    required String phone,
    required String dateOfBirth,
    required String bloodType,
  }) {
    final u = currentUser!;
    final updated = UserProfile(
      uid: u.uid,
      name: name.trim(),
      email: u.email,
      phone: phone.trim(),
      dateOfBirth: dateOfBirth.trim(),
      bloodType: bloodType.trim(),
      isStaff: u.isStaff,
    );
    return _run(() => backend.updateProfile(updated));
  }

  // ---------- doctors ----------
  List<Doctor> doctors = [];
  bool doctorsLoaded = false;
  List<String> get specialties =>
      {for (final d in doctors) d.specialty}.toList()..sort();

  Doctor doctorById(String id) => doctors.firstWhere(
    (d) => d.id == id,
    orElse: () => Doctor(
      id: id,
      name: 'Doctor',
      specialty: '',
      clinic: '',
      yearsOfExperience: 0,
      about: '',
    ),
  );

  List<Doctor> searchDoctors(String query, String? specialty) {
    final q = query.trim().toLowerCase();
    return doctors.where((d) {
      final matchesSpecialty = specialty == null || d.specialty == specialty;
      final matchesQuery =
          q.isEmpty ||
          d.name.toLowerCase().contains(q) ||
          d.specialty.toLowerCase().contains(q);
      return matchesSpecialty && matchesQuery;
    }).toList();
  }

  // ---------- slots ----------
  static const _slotTimes = [
    (9, 0),
    (9, 30),
    (10, 0),
    (10, 30),
    (11, 0),
    (11, 30),
    (13, 0),
    (13, 30),
    (14, 0),
    (14, 30),
    (15, 0),
    (15, 30),
    (16, 0),
  ];

  Set<String> _taken = {};

  /// The next 6 working days. Clinics are closed on Fridays.
  List<DateTime> get bookingDays {
    final today = DateUtils.dateOnly(now);
    final days = <DateTime>[];
    for (var i = 0; days.length < 6; i++) {
      final d = today.add(Duration(days: i));
      if (d.weekday != DateTime.friday) days.add(d);
    }
    return days;
  }

  List<DateTime> slotsFor(DateTime day) => [
    for (final (h, m) in _slotTimes)
      DateTime(day.year, day.month, day.day, h, m),
  ];

  /// A slot is free if it is in the future and nobody holds it.
  /// [ignore] lets an appointment being rescheduled keep its own slot selectable.
  bool isSlotFree(String doctorId, DateTime slot, {Appointment? ignore}) {
    if (!slot.isAfter(now)) return false;
    final key = slotKeyOf(doctorId, slot);
    if (ignore != null && ignore.slotKey == key) return true;
    return !_taken.contains(key);
  }

  DateTime? nextFreeSlot(String doctorId) {
    for (final day in bookingDays) {
      for (final s in slotsFor(day)) {
        if (isSlotFree(doctorId, s)) return s;
      }
    }
    return null;
  }

  // ---------- appointments ----------
  List<Appointment> _mine = [];

  List<Appointment> get myUpcoming =>
      _mine.where((a) => a.isActive && a.start.isAfter(now)).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  List<Appointment> get myPast =>
      _mine.where((a) => !a.isActive || !a.start.isAfter(now)).toList()
        ..sort((a, b) => b.start.compareTo(a.start));

  /// Throws [BackendException] (for example [SlotTakenException]).
  Future<Appointment> book(Doctor doctor, DateTime slot, String reason) {
    if (!isSlotFree(doctor.id, slot)) throw const SlotTakenException();
    return backend.book(currentUser!, doctor, slot, reason);
  }

  Future<void> reschedule(Appointment a, DateTime slot, String reason) =>
      backend.reschedule(a, slot, reason);

  Future<String?> cancel(Appointment a) => _run(() => backend.cancel(a));
  Future<String?> restore(Appointment a) => _run(() => backend.restore(a));
  Future<String?> checkIn(Appointment a) => _run(() => backend.checkIn(a));

  /// Staff: live bookings for a day (screens read it with a StreamBuilder).
  Stream<List<Appointment>> appointmentsOn(DateTime day) =>
      backend.appointmentsOn(day);

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _mineSub?.cancel();
    _takenSub?.cancel();
    super.dispose();
  }
}

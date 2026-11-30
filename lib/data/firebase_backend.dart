import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../models.dart';
import 'backend.dart';
import 'demo_backend.dart' show demoDoctors;

/// Firebase Authentication + Cloud Firestore.
///
/// Collections:
///   users/{uid}          profile + role ('patient' | 'staff')
///   doctors/{id}         directory, readable by any signed-in user
///   appointments/{id}    owner or staff can read
///   slots/{doctor_time}  one doc per active booking; no patient data, readable by all
///                        signed-in users so everyone sees which times are taken
class FirebaseBackend implements Backend {
  FirebaseBackend({FirebaseAuth? auth, FirebaseFirestore? db})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = db ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  @override
  bool get isDemo => false;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _doctors =>
      _db.collection('doctors');
  CollectionReference<Map<String, dynamic>> get _appointments =>
      _db.collection('appointments');
  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection('slots');

  // ---------- auth ----------
  @override
  Stream<UserProfile?> get user => _auth.authStateChanges().asyncExpand((u) {
    if (u == null) return Stream<UserProfile?>.value(null);
    return _users.doc(u.uid).snapshots().asyncMap((snap) async {
      if (!snap.exists) {
        // First sign-in (or a profile write that failed): create the patient profile.
        final p = UserProfile(
          uid: u.uid,
          name: u.displayName ?? u.email?.split('@').first ?? 'Patient',
          email: u.email ?? '',
        );
        await _users.doc(u.uid).set(p.toMap());
        return p;
      }
      final p = UserProfile.fromMap(u.uid, snap.data()!);
      if (p.isStaff) await _seedDoctorsIfEmpty();
      return p;
    });
  });

  @override
  Future<void> signIn(String email, String password) => _guard(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  @override
  Future<void> signUp(String name, String email, String password) =>
      _guard(() async {
        final cred = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        await cred.user!.updateDisplayName(name.trim());
        await _users
            .doc(cred.user!.uid)
            .set(
              UserProfile(
                uid: cred.user!.uid,
                name: name.trim(),
                email: email.trim().toLowerCase(),
              ).toMap(),
            );
      });

  @override
  Future<void> signInWithGoogle() => _guard(() async {
    final provider = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account'});
    // Popup on web; system browser sheet on Android and iOS. No extra package needed.
    if (kIsWeb) {
      await _auth.signInWithPopup(provider);
    } else {
      await _auth.signInWithProvider(provider);
    }
  });

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> updateProfile(UserProfile profile) => _guard(() async {
    // Role is never sent from the client; the rules also refuse a changed role.
    final data = profile.toMap()..remove('role');
    await _users.doc(profile.uid).update(data);
    await _auth.currentUser?.updateDisplayName(profile.name);
  });

  // ---------- doctors ----------
  @override
  Stream<List<Doctor>> doctors() => _doctors
      .orderBy(FieldPath.documentId)
      .snapshots()
      .map((q) => [for (final d in q.docs) Doctor.fromMap(d.id, d.data())]);

  Future<void> _seedDoctorsIfEmpty() async {
    final existing = await _doctors.limit(1).get();
    if (existing.docs.isNotEmpty) return;
    final batch = _db.batch();
    for (final d in demoDoctors) {
      batch.set(_doctors.doc(d.id), d.toMap());
    }
    await batch.commit();
  }

  // ---------- appointments ----------
  @override
  Stream<Set<String>> takenSlots(DateTime from) => _slots
      .where('start', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
      .snapshots()
      .map((q) => {for (final d in q.docs) d.id});

  @override
  Stream<List<Appointment>> myAppointments(String uid) => _appointments
      .where('patientUid', isEqualTo: uid)
      .snapshots()
      .map((q) => [for (final d in q.docs) _fromDoc(d)]);

  @override
  Stream<List<Appointment>> appointmentsOn(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    return _appointments
        .where('start', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where(
          'start',
          isLessThan: Timestamp.fromDate(start.add(const Duration(days: 1))),
        )
        .orderBy('start')
        .snapshots()
        .map((q) => [for (final d in q.docs) _fromDoc(d)]);
  }

  @override
  Future<Appointment> book(
    UserProfile patient,
    Doctor doctor,
    DateTime slot,
    String reason,
  ) => _guard(() async {
    final a = Appointment(
      id: _bookingCode(),
      doctorId: doctor.id,
      patientUid: patient.uid,
      patientEmail: patient.email,
      patientName: patient.name,
      start: slot,
      reason: reason.trim(),
    );
    final slotRef = _slots.doc(a.slotKey);
    await _db.runTransaction((tx) async {
      if ((await tx.get(slotRef)).exists) throw const SlotTakenException();
      tx.set(_appointments.doc(a.id), {
        ..._toMap(a),
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(slotRef, _slotMap(a));
    });
    return a;
  });

  @override
  Future<void> reschedule(Appointment a, DateTime slot, String reason) =>
      _guard(() async {
        final newKey = slotKeyOf(a.doctorId, slot);
        await _db.runTransaction((tx) async {
          if (newKey != a.slotKey &&
              (await tx.get(_slots.doc(newKey))).exists) {
            throw const SlotTakenException();
          }
          tx.delete(_slots.doc(a.slotKey));
          tx.update(_appointments.doc(a.id), {
            'start': Timestamp.fromDate(slot),
            'reason': reason.trim(),
          });
          tx.set(_slots.doc(newKey), {
            'doctorId': a.doctorId,
            'start': Timestamp.fromDate(slot),
            'appointmentId': a.id,
          });
        });
      });

  @override
  Future<void> cancel(Appointment a) => _guard(() async {
    final batch = _db.batch()
      ..update(_appointments.doc(a.id), {
        'status': AppointmentStatus.cancelled.name,
      })
      ..delete(_slots.doc(a.slotKey));
    await batch.commit();
  });

  @override
  Future<void> restore(Appointment a) => _guard(() async {
    final slotRef = _slots.doc(a.slotKey);
    await _db.runTransaction((tx) async {
      if ((await tx.get(slotRef)).exists) throw const SlotTakenException();
      tx.update(_appointments.doc(a.id), {
        'status': AppointmentStatus.booked.name,
      });
      tx.set(slotRef, _slotMap(a));
    });
  });

  @override
  Future<void> checkIn(Appointment a) => _guard(
    () => _appointments.doc(a.id).update({
      'status': AppointmentStatus.checkedIn.name,
    }),
  );

  // ---------- mapping ----------
  Map<String, dynamic> _toMap(Appointment a) => {
    'doctorId': a.doctorId,
    'patientUid': a.patientUid,
    'patientEmail': a.patientEmail,
    'patientName': a.patientName,
    'start': Timestamp.fromDate(a.start),
    'reason': a.reason,
    'status': a.status.name,
  };

  Map<String, dynamic> _slotMap(Appointment a) => {
    'doctorId': a.doctorId,
    'start': Timestamp.fromDate(a.start),
    'appointmentId': a.id,
  };

  Appointment _fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return Appointment(
      id: d.id,
      doctorId: m['doctorId'] as String,
      patientUid: m['patientUid'] as String,
      patientEmail: m['patientEmail'] as String? ?? '',
      patientName: m['patientName'] as String? ?? '',
      start: (m['start'] as Timestamp).toDate(),
      reason: m['reason'] as String? ?? '',
      status: Appointment.statusFrom(m['status'] as String?),
    );
  }

  /// Short, readable booking number like MC-7KQ2XA.
  /// shortcut: random, not checked for collisions (1 in ~10^9 per pair); use a counter doc if volume grows.
  String _bookingCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return 'MC-${List.generate(6, (_) => chars[r.nextInt(chars.length)]).join()}';
  }

  /// Turns Firebase errors into short messages a patient understands.
  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on BackendException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw BackendException(switch (e.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' ||
        'invalid-email' => 'Email or password is wrong',
        'email-already-in-use' =>
          'An account with this email already exists. Sign in instead',
        'weak-password' => 'Choose a stronger password, at least 6 characters',
        'too-many-requests' => 'Too many attempts. Wait a minute and try again',
        'network-request-failed' =>
          'No internet connection. Check it and try again',
        'popup-closed-by-user' ||
        'web-context-canceled' ||
        'canceled' => 'Google sign-in was cancelled',
        'operation-not-allowed' => 'This sign-in method is not enabled yet',
        _ => e.message ?? 'Sign-in failed, try again',
      });
    } on FirebaseException catch (e) {
      throw BackendException(switch (e.code) {
        'permission-denied' => 'You do not have permission to do that',
        'unavailable' => 'No internet connection. Check it and try again',
        _ => e.message ?? 'Something went wrong, try again',
      });
    }
  }
}

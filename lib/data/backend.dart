import '../models.dart';

/// Everything the app needs from a server. Two implementations:
/// [FirebaseBackend] (real) and [DemoBackend] (in memory, for tests and offline demos).
abstract class Backend {
  bool get isDemo;

  /// The signed-in user's profile, or null when signed out. Emits on every change.
  Stream<UserProfile?> get user;

  Future<void> signIn(String email, String password);
  Future<void> signUp(String name, String email, String password);
  Future<void> signInWithGoogle();
  Future<void> signOut();
  Future<void> updateProfile(UserProfile profile);

  Stream<List<Doctor>> doctors();

  /// Slot keys ([slotKeyOf]) of every active booking from [from] on.
  /// Holds no patient data, so every signed-in user may read it.
  Stream<Set<String>> takenSlots(DateTime from);

  Stream<List<Appointment>> myAppointments(String uid);

  /// Staff only: every booking on [day].
  Stream<List<Appointment>> appointmentsOn(DateTime day);

  /// Books atomically. Throws [SlotTakenException] if someone got there first.
  Future<Appointment> book(
    UserProfile patient,
    Doctor doctor,
    DateTime slot,
    String reason,
  );
  Future<void> reschedule(Appointment a, DateTime slot, String reason);
  Future<void> cancel(Appointment a);

  /// Undo a cancel. Throws [SlotTakenException] if the slot was taken meanwhile.
  Future<void> restore(Appointment a);
  Future<void> checkIn(Appointment a);
}

/// A user-facing failure; [message] is shown as is.
class BackendException implements Exception {
  const BackendException(this.message);
  final String message;
  @override
  String toString() => message;
}

class SlotTakenException extends BackendException {
  const SlotTakenException() : super('This slot was just taken');
}

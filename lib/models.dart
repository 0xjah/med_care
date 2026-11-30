// Plain data classes, stored 1:1 as Firestore documents
// (users/{uid}, doctors/{id}, appointments/{id}).

class Doctor {
  final String id;
  final String name;
  final String specialty;
  final String clinic;
  final int yearsOfExperience;
  final String about;

  const Doctor({
    required this.id,
    required this.name,
    required this.specialty,
    required this.clinic,
    required this.yearsOfExperience,
    required this.about,
  });

  String get initials =>
      name.replaceFirst('Dr. ', '').split(' ').map((w) => w[0]).take(2).join();
  String get lastName => 'Dr. ${name.split(' ').last}';

  Map<String, dynamic> toMap() => {
    'name': name,
    'specialty': specialty,
    'clinic': clinic,
    'yearsOfExperience': yearsOfExperience,
    'about': about,
  };

  factory Doctor.fromMap(String id, Map<String, dynamic> m) => Doctor(
    id: id,
    name: m['name'] as String? ?? '',
    specialty: m['specialty'] as String? ?? '',
    clinic: m['clinic'] as String? ?? '',
    yearsOfExperience: (m['yearsOfExperience'] as num?)?.toInt() ?? 0,
    about: m['about'] as String? ?? '',
  );
}

enum AppointmentStatus { booked, checkedIn, completed, cancelled }

class Appointment {
  final String id;
  final String doctorId;
  final String patientUid;
  final String patientEmail;
  final String patientName;
  DateTime start;
  String reason;
  AppointmentStatus status;

  Appointment({
    required this.id,
    required this.doctorId,
    required this.patientUid,
    required this.patientEmail,
    required this.patientName,
    required this.start,
    required this.reason,
    this.status = AppointmentStatus.booked,
  });

  bool get isActive =>
      status == AppointmentStatus.booked ||
      status == AppointmentStatus.checkedIn;

  /// One slot = one doctor at one start time. Used as the slots/{id} document id.
  String get slotKey => slotKeyOf(doctorId, start);

  static AppointmentStatus statusFrom(String? s) => AppointmentStatus.values
      .firstWhere((v) => v.name == s, orElse: () => AppointmentStatus.booked);
}

String slotKeyOf(String doctorId, DateTime start) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${doctorId}_${start.year}${two(start.month)}${two(start.day)}${two(start.hour)}${two(start.minute)}';
}

class UserProfile {
  final String uid;
  String name;
  final String email;
  String phone;
  String dateOfBirth;
  String bloodType;
  final bool isStaff;

  UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    this.phone = '',
    this.dateOfBirth = '',
    this.bloodType = '',
    this.isStaff = false,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return parts.isEmpty
        ? '?'
        : parts.map((w) => w[0]).take(2).join().toUpperCase();
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'email': email,
    'phone': phone,
    'dateOfBirth': dateOfBirth,
    'bloodType': bloodType,
    'role': isStaff ? 'staff' : 'patient',
  };

  factory UserProfile.fromMap(String uid, Map<String, dynamic> m) =>
      UserProfile(
        uid: uid,
        name: m['name'] as String? ?? '',
        email: m['email'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        dateOfBirth: m['dateOfBirth'] as String? ?? '',
        bloodType: m['bloodType'] as String? ?? '',
        isStaff: m['role'] == 'staff',
      );
}

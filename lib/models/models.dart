import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/formatters.dart';

typedef Json = Map<String, dynamic>;
typedef Doc = DocumentSnapshot<Json>;

String _s(Json m, String k) => m[k] as String? ?? '';
int _i(Json m, String k, [int fallback = 0]) => (m[k] as num?)?.toInt() ?? fallback;
bool _b(Json m, String k, [bool fallback = false]) => m[k] as bool? ?? fallback;
List<String> _l(Json m, String k) => List<String>.from(m[k] as List? ?? const []);
DateTime _t(Json m, String k) => (m[k] as Timestamp?)?.toDate() ?? DateTime.now();

enum UserRole { superAdmin, hospitalAdmin, doctor, patient }

enum AppointmentStatus {
  pending('Pending'),
  confirmed('Confirmed'),
  rejected('Rejected'),
  cancelled('Cancelled'),
  completed('Completed');

  const AppointmentStatus(this.label);
  final String label;
}

class AppUser {
  AppUser.fromDoc(Doc d) : this._(d.id, d.data()!);
  AppUser._(this.uid, Json m)
      : name = _s(m, 'name'),
        email = _s(m, 'email'),
        phone = _s(m, 'phone'),
        city = _s(m, 'city'),
        role = UserRole.values.asNameMap()[m['role']] ?? UserRole.patient,
        hospitalId = m['hospitalId'] as String?,
        isActive = _b(m, 'isActive');
  final String uid, name, email, phone, city;
  final UserRole role;
  final String? hospitalId;
  final bool isActive;
}

class Hospital {
  Hospital.fromDoc(Doc d) : this._(d.id, d.data()!);
  Hospital._(this.id, Json m)
      : name = _s(m, 'name'),
        description = _s(m, 'description'),
        logoUrl = _s(m, 'logoUrl'),
        email = _s(m, 'email'),
        phone = _s(m, 'phone'),
        address = _s(m, 'address'),
        city = _s(m, 'city'),
        state = _s(m, 'state'),
        country = _s(m, 'country'),
        isActive = _b(m, 'isActive'),
        autoConfirm = _b(m, 'autoConfirm'),
        doctorsCanDecide = _b(m, 'doctorsCanDecide', true),
        doctorsManageSchedule = _b(m, 'doctorsManageSchedule'),
        cancelCutoffHours = _i(m, 'cancelCutoffHours', 2);
  final String id, name, description, logoUrl, email, phone, address, city, state, country;
  final bool isActive, autoConfirm, doctorsCanDecide, doctorsManageSchedule;
  final int cancelCutoffHours;
}

class Branch {
  Branch.fromDoc(Doc d) : this._(d.id, d.data()!);
  Branch._(this.id, Json m)
      : hospitalId = _s(m, 'hospitalId'),
        name = _s(m, 'name'),
        branchCode = _s(m, 'branchCode'),
        address = _s(m, 'address'),
        city = _s(m, 'city'),
        state = _s(m, 'state'),
        country = _s(m, 'country'),
        phone = _s(m, 'phone'),
        email = _s(m, 'email'),
        openingHours = _s(m, 'openingHours'),
        utcOffsetMinutes = _i(m, 'utcOffsetMinutes', 330),
        isActive = _b(m, 'isActive');
  final String id, hospitalId, name, branchCode, address, city, state, country, phone, email, openingHours;
  final int utcOffsetMinutes;
  final bool isActive;
}

class Department {
  Department.fromDoc(Doc d) : this._(d.id, d.data()!);
  Department._(this.id, Json m)
      : hospitalId = _s(m, 'hospitalId'),
        branchId = _s(m, 'branchId'),
        name = _s(m, 'name'),
        description = _s(m, 'description'),
        isActive = _b(m, 'isActive');
  final String id, hospitalId, branchId, name, description;
  final bool isActive;
}

/// Public profile. Contact details stay in the private `users` document.
class Doctor {
  Doctor.fromDoc(Doc d) : this._(d.id, d.data()!);
  Doctor._(this.id, Json m)
      : hospitalId = _s(m, 'hospitalId'),
        name = _s(m, 'name'),
        qualification = _s(m, 'qualification'),
        specialization = _s(m, 'specialization'),
        experience = _i(m, 'experience'),
        consultationFee = _i(m, 'consultationFee'),
        branchIds = _l(m, 'branchIds'),
        departmentIds = _l(m, 'departmentIds'),
        profileImageUrl = _s(m, 'profileImageUrl'),
        isActive = _b(m, 'isActive'),
        isOnDuty = _b(m, 'isOnDuty', true);
  final String id, hospitalId, name, qualification, specialization, profileImageUrl;
  final int experience, consultationFee;
  final List<String> branchIds, departmentIds;
  final bool isActive, isOnDuty;
}

class Schedule {
  Schedule.fromDoc(Doc d) : this.fromMap(d.id, d.data()!);
  Schedule.fromMap(this.id, Json m)
      : hospitalId = _s(m, 'hospitalId'),
        branchId = _s(m, 'branchId'),
        doctorId = _s(m, 'doctorId'),
        dayKey = _i(m, 'dayKey'),
        weekdays = List<int>.from(m['weekdays'] as List? ?? const []),
        startMinute = _i(m, 'startMinute'),
        endMinute = _i(m, 'endMinute'),
        slotDuration = _i(m, 'slotDuration', 15),
        capacity = _i(m, 'maxPatientsPerSlot', 1),
        isActive = _b(m, 'isActive');
  final String id, hospitalId, branchId, doctorId;
  final int dayKey; // 0 = weekly, else one specific yyyymmdd
  final List<int> weekdays; // 1 = Monday
  final int startMinute, endMinute, slotDuration, capacity;
  final bool isActive;

  String get label {
    final days = dayKey != 0 ? formatDayKey(dayKey) : weekdays.map((d) => weekdayNames[d]).join(', ');
    return '$days  ${formatMinute(startMinute)} - ${formatMinute(endMinute)}';
  }
}

class Appointment {
  Appointment.fromDoc(Doc d) : this._(d.id, d.data()!);
  Appointment._(this.id, Json m)
      : patientId = _s(m, 'patientId'),
        patientName = _s(m, 'patientName'),
        hospitalId = _s(m, 'hospitalId'),
        hospitalName = _s(m, 'hospitalName'),
        branchId = _s(m, 'branchId'),
        branchName = _s(m, 'branchName'),
        doctorId = _s(m, 'doctorId'),
        doctorName = _s(m, 'doctorName'),
        departmentId = _s(m, 'departmentId'),
        dayKey = _i(m, 'dayKey'),
        minute = _i(m, 'minute'),
        startAt = _t(m, 'startAt'),
        type = _s(m, 'appointmentType'),
        reason = _s(m, 'reason'),
        slotLockId = _s(m, 'slotLockId'),
        patientLockId = _s(m, 'patientLockId'),
        status = AppointmentStatus.values.asNameMap()[m['status']] ?? AppointmentStatus.pending;
  final String id, patientId, patientName, hospitalId, hospitalName, branchId, branchName;
  final String doctorId, doctorName, departmentId, type, reason, slotLockId, patientLockId;
  final int dayKey, minute;
  final DateTime startAt;
  final AppointmentStatus status;

  bool get isOpen => status == AppointmentStatus.pending || status == AppointmentStatus.confirmed;
  bool get isUpcoming => isOpen && startAt.isAfter(DateTime.now());
  String get whenLabel => '${formatDayKey(dayKey)}, ${formatMinute(minute)}';
}

class Medicine {
  Medicine({required this.name, required this.dosage, required this.instructions});
  Medicine.fromMap(Json m) : this(name: _s(m, 'name'), dosage: _s(m, 'dosage'), instructions: _s(m, 'instructions'));
  final String name, dosage, instructions;
  Json toMap() => {'name': name, 'dosage': dosage, 'instructions': instructions};
}

class Prescription {
  Prescription.fromDoc(Doc d) : this._(d.id, d.data()!);
  Prescription._(this.id, Json m)
      : patientId = _s(m, 'patientId'),
        doctorId = _s(m, 'doctorId'),
        doctorName = _s(m, 'doctorName'),
        hospitalName = _s(m, 'hospitalName'),
        branchName = _s(m, 'branchName'),
        dayKey = _i(m, 'dayKey'),
        diagnosis = _s(m, 'diagnosis'),
        medicines = [for (final x in m['medicines'] as List? ?? const []) Medicine.fromMap(Json.from(x as Map))],
        dosageInstructions = _s(m, 'dosageInstructions'),
        doctorNotes = _s(m, 'doctorNotes'),
        followUpDate = _s(m, 'followUpDate');
  final String id, patientId, doctorId, doctorName, hospitalName, branchName;
  final String diagnosis, dosageInstructions, doctorNotes, followUpDate;
  final int dayKey;
  final List<Medicine> medicines;
}

class AppNotification {
  AppNotification.fromDoc(Doc d) : this._(d.id, d.data()!);
  AppNotification._(this.id, Json m)
      : title = _s(m, 'title'),
        message = _s(m, 'message'),
        referenceId = _s(m, 'referenceId'),
        isRead = _b(m, 'isRead'),
        createdAt = _t(m, 'createdAt');
  final String id, title, message, referenceId;
  final bool isRead;
  final DateTime createdAt;
}

class AuditLog {
  AuditLog.fromDoc(Doc d) : this._(d.data()!);
  AuditLog._(Json m)
      : actorUid = _s(m, 'actorUid'),
        actorRole = _s(m, 'actorRole'),
        hospitalId = _s(m, 'hospitalId'),
        action = _s(m, 'action'),
        entityType = _s(m, 'entityType'),
        entityId = _s(m, 'entityId'),
        timestamp = _t(m, 'timestamp');
  final String actorUid, actorRole, hospitalId, action, entityType, entityId;
  final DateTime timestamp;
}

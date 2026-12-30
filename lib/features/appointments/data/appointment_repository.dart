import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/errors/error_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/models.dart';
import '../../../services/firestore_service.dart';
import '../domain/booking_rules.dart';

class AppointmentRepository {
  AppointmentRepository(this._fs);
  final FirestoreService _fs;

  CollectionReference<Json> get _col => _fs.col('appointments');

  /// Equality filters only, so no composite indexes are needed.
  Stream<List<Appointment>> watch(AppUser user) {
    Query<Json> q = switch (user.role) {
      UserRole.patient => _col.where('patientId', isEqualTo: user.uid),
      UserRole.doctor => _col.where('doctorId', isEqualTo: user.uid).where('hospitalId', isEqualTo: user.hospitalId),
      UserRole.hospitalAdmin => _col.where('hospitalId', isEqualTo: user.hospitalId),
      UserRole.superAdmin => _col,
    };
    return q.snapshots().map((s) => s.docs.map(Appointment.fromDoc).toList()
      ..sort((a, b) => b.startAt.compareTo(a.startAt)));
  }

  Stream<Appointment?> watchOne(String id) =>
      _col.doc(id).snapshots().map((d) => d.exists ? Appointment.fromDoc(d) : null);

  /// minute -> seats taken for a doctor on one day.
  Stream<Map<int, int>> watchTaken(String doctorId, String hospitalId, int dayKey) => _fs
          .col('slotLocks')
          .where('doctorId', isEqualTo: doctorId)
          .where('dayKey', isEqualTo: dayKey)
          .where('hospitalId', isEqualTo: hospitalId)
          .snapshots()
          .map((s) {
        final taken = <int, int>{};
        for (final d in s.docs) {
          final minute = d.data()['minute'] as int;
          taken[minute] = (taken[minute] ?? 0) + 1;
        }
        return taken;
      });

  /// Takes a free seat inside a transaction. The seat lock can only be created
  /// once (rules forbid overwriting), which is what stops double booking.
  Future<String> book({
    required AppUser patient,
    required Hospital hospital,
    required Branch branch,
    required Doctor doctor,
    required Slot slot,
    required int dayKey,
    required String departmentId,
    required String type,
    required String reason,
  }) async {
    final ref = _col.doc();
    final patientLockId = '${patient.uid}_${dayKey}_${slot.minute}';
    final patientLock = _fs.col('patientLocks').doc(patientLockId);
    final status = hospital.autoConfirm ? AppointmentStatus.confirmed : AppointmentStatus.pending;

    await _fs.db.runTransaction((tx) async {
      if ((await tx.get(patientLock)).exists) {
        throw AppException('You already have an appointment at this time.');
      }
      int? seat;
      DocumentReference<Json>? slotLock;
      for (var i = 0; i < slot.schedule.capacity; i++) {
        final candidate = _fs.col('slotLocks').doc('${doctor.id}_${dayKey}_${slot.minute}_$i');
        if (!(await tx.get(candidate)).exists) {
          seat = i;
          slotLock = candidate;
          break;
        }
      }
      if (slotLock == null) throw AppException('That slot is now full. Please pick another.');

      tx.set(ref, {
        'patientId': patient.uid,
        'patientName': patient.name,
        'hospitalId': hospital.id,
        'hospitalName': hospital.name,
        'branchId': branch.id,
        'branchName': branch.name,
        'doctorId': doctor.id,
        'doctorName': doctor.name,
        'departmentId': departmentId,
        'scheduleId': slot.schedule.id,
        'dayKey': dayKey,
        'minute': slot.minute,
        'seat': seat,
        'startAt': Timestamp.fromDate(slot.startAt),
        'appointmentDate': formatDayKey(dayKey),
        'timeSlot': formatMinute(slot.minute),
        'appointmentType': type,
        'reason': reason,
        'status': status.name,
        'slotLockId': slotLock.id,
        'patientLockId': patientLockId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(slotLock, {
        'appointmentId': ref.id,
        'hospitalId': hospital.id,
        'doctorId': doctor.id,
        'dayKey': dayKey,
        'minute': slot.minute,
      });
      tx.set(patientLock, {'appointmentId': ref.id, 'patientId': patient.uid});
    });

    await _notify(ref.id, hospital.id, doctor.id, 'New appointment request',
        '${patient.name} on ${formatDayKey(dayKey)} at ${formatMinute(slot.minute)}');
    return ref.id;
  }

  /// Confirm, reject or cancel. Cancel/reject also frees the seat.
  Future<void> setStatus(AppUser actor, Appointment a, AppointmentStatus status) async {
    final batch = _fs.db.batch();
    batch.update(_col.doc(a.id), {'status': status.name, 'updatedAt': FieldValue.serverTimestamp()});
    if (status == AppointmentStatus.cancelled || status == AppointmentStatus.rejected) {
      batch.delete(_fs.col('slotLocks').doc(a.slotLockId));
      batch.delete(_fs.col('patientLocks').doc(a.patientLockId));
    }
    if (actor.role == UserRole.hospitalAdmin) {
      _fs.audit(batch, actor,
          hospitalId: a.hospitalId, action: 'appointment.${status.name}', type: 'appointment', id: a.id);
    }
    await batch.commit();
    final target = actor.uid == a.patientId ? a.doctorId : a.patientId;
    await _notify(a.id, a.hospitalId, target, 'Appointment ${status.label.toLowerCase()}',
        '${a.patientName} with ${a.doctorName}, ${a.whenLabel}');
  }

  /// Saves the prescription and completes the appointment atomically.
  Future<void> complete(Appointment a,
      {required String diagnosis,
      required List<Medicine> medicines,
      required String dosageInstructions,
      required String notes,
      required String followUpDate}) async {
    final batch = _fs.db.batch();
    batch.set(_fs.col('prescriptions').doc(a.id), {
      'patientId': a.patientId,
      'hospitalId': a.hospitalId,
      'hospitalName': a.hospitalName,
      'branchId': a.branchId,
      'branchName': a.branchName,
      'doctorId': a.doctorId,
      'doctorName': a.doctorName,
      'appointmentId': a.id,
      'dayKey': a.dayKey,
      'diagnosis': diagnosis,
      'medicines': [for (final m in medicines) m.toMap()],
      'dosageInstructions': dosageInstructions,
      'doctorNotes': notes,
      'followUpDate': followUpDate,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_col.doc(a.id),
        {'status': AppointmentStatus.completed.name, 'updatedAt': FieldValue.serverTimestamp()});
    await batch.commit();
    await _notify(a.id, a.hospitalId, a.patientId, 'Prescription ready',
        '${a.doctorName} completed your consultation.');
  }

  Future<void> _notify(String appointmentId, String hospitalId, String userId, String title, String message) async {
    try {
      await _fs.col('notifications').add({
        'userId': userId,
        'hospitalId': hospitalId,
        'title': title,
        'message': message,
        'type': 'appointment',
        'referenceId': appointmentId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Notification not saved: $e'); // the main action already succeeded
    }
  }
}

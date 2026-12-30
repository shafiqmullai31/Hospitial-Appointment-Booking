import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/formatters.dart';
import '../../../models/models.dart';
import '../../../services/auth_service.dart';
import '../../../services/firestore_service.dart';

/// Hospitals, branches, departments, doctors, schedules and admin accounts.
class CatalogRepository {
  CatalogRepository(this._fs, this._auth);
  final FirestoreService _fs;
  final FirebaseAuthRepository _auth;

  Stream<List<T>> _list<T>(Query<Json> q, T Function(Doc) from) =>
      q.snapshots().map((s) => s.docs.map(from).toList());

  Stream<List<Hospital>> hospitals() => _list(_fs.col('hospitals'), Hospital.fromDoc);
  Stream<Hospital?> hospital(String id) =>
      _fs.col('hospitals').doc(id).snapshots().map((d) => d.exists ? Hospital.fromDoc(d) : null);
  Stream<List<Branch>> branches(String? hospitalId) => _list(_scoped('branches', hospitalId), Branch.fromDoc);
  Stream<List<Department>> departments(String? hospitalId) =>
      _list(_scoped('departments', hospitalId), Department.fromDoc);
  Stream<List<Doctor>> doctors(String? hospitalId) => _list(_scoped('doctors', hospitalId), Doctor.fromDoc);
  Stream<Doctor?> doctor(String id) =>
      _fs.col('doctors').doc(id).snapshots().map((d) => d.exists ? Doctor.fromDoc(d) : null);
  Stream<List<Schedule>> schedules(String hospitalId, String doctorId) => _list(
      _fs.col('schedules').where('hospitalId', isEqualTo: hospitalId).where('doctorId', isEqualTo: doctorId),
      Schedule.fromDoc);
  Stream<List<AppUser>> hospitalAdmins() =>
      _list(_fs.col('users').where('role', isEqualTo: 'hospitalAdmin'), AppUser.fromDoc);
  Stream<List<AppUser>> users() => _list(_fs.col('users'), AppUser.fromDoc);
  Stream<AppUser?> user(String uid) =>
      _fs.col('users').doc(uid).snapshots().map((d) => d.exists ? AppUser.fromDoc(d) : null);

  /// null hospitalId = every hospital (patients and super admin only).
  Query<Json> _scoped(String name, String? hospitalId) =>
      hospitalId == null ? _fs.col(name) : _fs.col(name).where('hospitalId', isEqualTo: hospitalId);

  Future<int> count(String collection, {Map<String, Object> where = const {}}) async {
    Query<Json> q = _fs.col(collection);
    where.forEach((k, v) => q = q.where(k, isEqualTo: v));
    return (await q.count().get()).count ?? 0;
  }

  /// Creates or updates a catalog document and writes its audit record.
  Future<String> _save(AppUser actor, String collection, String? id, Json data,
      {required String? hospitalId, Json onCreate = const {}}) async {
    final ref = _fs.col(collection).doc(id);
    final batch = _fs.db.batch();
    final values = {...data, 'updatedAt': FieldValue.serverTimestamp()};
    if (id == null) {
      batch.set(ref, {...values, ...onCreate, 'createdAt': FieldValue.serverTimestamp()});
    } else {
      batch.update(ref, values);
    }
    _fs.audit(batch, actor,
        hospitalId: hospitalId ?? ref.id,
        action: '$collection.${id == null ? 'create' : 'update'}',
        type: collection,
        id: ref.id);
    await batch.commit();
    return ref.id;
  }

  Future<void> saveHospital(AppUser actor, Hospital? existing, Json data) => _save(
        actor,
        'hospitals',
        existing?.id,
        {...data, if (data['name'] != null) 'slug': slugify(data['name'] as String)},
        hospitalId: existing?.id,
        onCreate: {'createdBy': actor.uid},
      );

  Future<void> saveBranch(AppUser actor, String hospitalId, String? id, Json data) =>
      _save(actor, 'branches', id, data, hospitalId: hospitalId, onCreate: {'hospitalId': hospitalId});

  Future<void> saveDepartment(AppUser actor, String hospitalId, String? id, Json data) =>
      _save(actor, 'departments', id, data, hospitalId: hospitalId, onCreate: {'hospitalId': hospitalId});

  Future<void> saveSchedule(AppUser actor, String hospitalId, String? id, Json data) async {
    // Doctors may not write audit logs, so their changes write directly to schedules.
    if (actor.role == UserRole.doctor) {
      final values = {...data, 'updatedAt': FieldValue.serverTimestamp()};
      if (id == null) {
        await _fs.col('schedules').add({...values, 'hospitalId': hospitalId, 'createdAt': FieldValue.serverTimestamp()});
      } else {
        await _fs.col('schedules').doc(id).update(values);
      }
      return;
    }
    await _save(actor, 'schedules', id, data, hospitalId: hospitalId, onCreate: {'hospitalId': hospitalId});
  }

  Future<void> createHospitalAdmin(AppUser actor,
          {required String name,
          required String email,
          required String phone,
          required String password,
          required String hospitalId}) =>
      _auth.provisionAccount(email, password, (uid) async {
        final batch = _fs.db.batch();
        batch.set(_fs.col('users').doc(uid),
            _staffProfile(uid, name, email, phone, 'hospitalAdmin', hospitalId, const []));
        _fs.audit(batch, actor, hospitalId: hospitalId, action: 'hospitalAdmin.create', type: 'users', id: uid);
        await batch.commit();
      });

  Future<void> createDoctor(AppUser actor,
          {required String email,
          required String phone,
          required String password,
          required Json profile}) =>
      _auth.provisionAccount(email, password, (uid) async {
        final hospitalId = actor.hospitalId!;
        final branchIds = List<String>.from(profile['branchIds'] as List);
        final batch = _fs.db.batch();
        batch.set(_fs.col('users').doc(uid),
            _staffProfile(uid, profile['name'] as String, email, phone, 'doctor', hospitalId, branchIds));
        batch.set(_fs.col('doctors').doc(uid), {
          'isOnDuty': true,
          ...profile,
          'uid': uid,
          'hospitalId': hospitalId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _fs.audit(batch, actor, hospitalId: hospitalId, action: 'doctor.create', type: 'doctors', id: uid);
        await batch.commit();
      });

  Json _staffProfile(String uid, String name, String email, String phone, String role, String hospitalId,
          List<String> branchIds) =>
      {
        'uid': uid,
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'phone': phone.trim(),
        'city': '',
        'role': role,
        'hospitalId': hospitalId,
        'assignedBranchIds': branchIds,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  Future<void> updateDoctor(AppUser actor, Doctor doctor, Json profile, {String? phone}) async {
    final batch = _fs.db.batch();
    batch.update(_fs.col('doctors').doc(doctor.id), {...profile, 'updatedAt': FieldValue.serverTimestamp()});
    batch.update(_fs.col('users').doc(doctor.id), {
      'name': profile['name'],
      if (phone != null) 'phone': phone.trim(),
      'assignedBranchIds': profile['branchIds'],
      'isActive': profile['isActive'],
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _fs.audit(batch, actor, hospitalId: doctor.hospitalId, action: 'doctor.update', type: 'doctors', id: doctor.id);
    await batch.commit();
  }

  Future<void> updateOwnDoctorProfile(String uid, Json data) =>
      _fs.col('doctors').doc(uid).update({...data, 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> setDoctorDuty(String uid, bool isOnDuty) =>
      _fs.col('doctors').doc(uid).update({'isOnDuty': isOnDuty, 'updatedAt': FieldValue.serverTimestamp()});

  /// Super admin edits a user; users edit their own name/phone/city.
  Future<void> updateUser(AppUser actor, AppUser target, Json data) async {
    final batch = _fs.db.batch();
    final stamped = {...data, 'updatedAt': FieldValue.serverTimestamp()};
    batch.update(_fs.col('users').doc(target.uid), stamped);
    if (actor.uid != target.uid && target.role == UserRole.doctor) {
      final docUpdates = <String, dynamic>{
        if (data.containsKey('name')) 'name': data['name'],
        if (data.containsKey('isActive')) 'isActive': data['isActive'],
      };
      if (docUpdates.isNotEmpty) {
        batch.update(_fs.col('doctors').doc(target.uid), {...docUpdates, 'updatedAt': FieldValue.serverTimestamp()});
      }
    }
    if (actor.uid != target.uid) {
      _fs.audit(batch, actor, hospitalId: target.hospitalId, action: 'user.update', type: 'users', id: target.uid);
    }
    await batch.commit();
  }

  /// Deletes a user's Firestore profile (and doctor profile if applicable).
  /// Note: on Firebase Spark plan without Admin SDK, deleting the Firebase Auth
  /// login itself still requires Firebase Console > Authentication > Users.
  Future<void> deleteUser(AppUser actor, AppUser target) async {
    if (actor.uid == target.uid || target.role == UserRole.superAdmin) {
      throw StateError('Cannot delete a super admin account.');
    }
    final batch = _fs.db.batch();
    batch.delete(_fs.col('users').doc(target.uid));
    if (target.role == UserRole.doctor) {
      batch.delete(_fs.col('doctors').doc(target.uid));
    }
    _fs.audit(batch, actor, hospitalId: target.hospitalId, action: '${target.role.name}.delete', type: 'users', id: target.uid);
    await batch.commit();
  }

  /// Hospital admin deletes a doctor profile and user record from their hospital.
  Future<void> deleteDoctor(AppUser actor, Doctor doctor) async {
    final batch = _fs.db.batch();
    batch.delete(_fs.col('doctors').doc(doctor.id));
    batch.delete(_fs.col('users').doc(doctor.id));
    _fs.audit(batch, actor, hospitalId: doctor.hospitalId, action: 'doctor.delete', type: 'doctors', id: doctor.id);
    await batch.commit();
  }
}

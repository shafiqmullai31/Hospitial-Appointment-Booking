import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/appointments/data/appointment_repository.dart';
import '../features/hospitals/data/catalog_repository.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

final firestoreProvider = Provider((ref) => FirestoreService());
final authRepoProvider = Provider((ref) => FirebaseAuthRepository(ref.watch(firestoreProvider)));
final catalogProvider =
    Provider((ref) => CatalogRepository(ref.watch(firestoreProvider), ref.watch(authRepoProvider)));
final appointmentRepoProvider = Provider((ref) => AppointmentRepository(ref.watch(firestoreProvider)));

final authUserProvider = StreamProvider<User?>((ref) => ref.watch(authRepoProvider).changes());

/// Signed-in user's profile document; null while signed out or not yet created.
final profileProvider = StreamProvider<AppUser?>((ref) {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return Stream.value(null);
  return ref
      .watch(firestoreProvider)
      .col('users')
      .doc(user.uid)
      .snapshots()
      .map((d) => d.exists ? AppUser.fromDoc(d) : null);
});

/// Only use on screens behind the router's auth guard. Keeps the last user so
/// that pages still animating out during sign-out do not crash.
AppUser? _lastUser;
final meProvider = Provider<AppUser>((ref) => _lastUser = ref.watch(profileProvider).value ?? _lastUser!);

final hospitalsProvider = StreamProvider.autoDispose((ref) => ref.watch(catalogProvider).hospitals());
final hospitalProvider = StreamProvider.autoDispose
    .family<Hospital?, String>((ref, id) => ref.watch(catalogProvider).hospital(id));
final branchesProvider = StreamProvider.autoDispose
    .family<List<Branch>, String?>((ref, hid) => ref.watch(catalogProvider).branches(hid));
final departmentsProvider = StreamProvider.autoDispose
    .family<List<Department>, String?>((ref, hid) => ref.watch(catalogProvider).departments(hid));
final doctorsProvider = StreamProvider.autoDispose
    .family<List<Doctor>, String?>((ref, hid) => ref.watch(catalogProvider).doctors(hid));
final doctorProvider = StreamProvider.autoDispose
    .family<Doctor?, String>((ref, id) => ref.watch(catalogProvider).doctor(id));
final schedulesProvider = StreamProvider.autoDispose.family<List<Schedule>, ({String hospitalId, String doctorId})>(
    (ref, k) => ref.watch(catalogProvider).schedules(k.hospitalId, k.doctorId));
final hospitalAdminsProvider = StreamProvider.autoDispose((ref) => ref.watch(catalogProvider).hospitalAdmins());
final allUsersProvider = StreamProvider.autoDispose((ref) => ref.watch(catalogProvider).users());
final userProvider = StreamProvider.autoDispose
    .family<AppUser?, String>((ref, uid) => ref.watch(catalogProvider).user(uid));

/// Appointments visible to the signed-in user (scoped by role).
final appointmentsProvider = StreamProvider.autoDispose<List<Appointment>>((ref) {
  final me = ref.watch(profileProvider).value;
  return me == null ? Stream.value(const []) : ref.watch(appointmentRepoProvider).watch(me);
});
final appointmentProvider = StreamProvider.autoDispose
    .family<Appointment?, String>((ref, id) => ref.watch(appointmentRepoProvider).watchOne(id));
final takenSeatsProvider = StreamProvider.autoDispose
    .family<Map<int, int>, ({String doctorId, String hospitalId, int dayKey})>(
        (ref, k) => ref.watch(appointmentRepoProvider).watchTaken(k.doctorId, k.hospitalId, k.dayKey));

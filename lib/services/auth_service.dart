import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart' hide FirebaseService;

import 'firebase_service.dart';
import 'firestore_service.dart';

abstract class AuthRepository {
  Stream<User?> changes();
  Future<void> signIn(String email, String password);
  Future<void> registerPatient({required String name, required String email, required String phone, required String city, required String password});
  Future<void> createPatientProfile({required String name, required String phone, required String city});
  Future<void> resetPassword(String email);
  Future<void> changePassword(String current, String next);
  Future<void> signOut();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._fs);
  final FirestoreService _fs;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  Stream<User?> changes() => _auth.authStateChanges();

  @override
  Future<void> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  @override
  Future<void> registerPatient({required String name, required String email, required String phone, required String city, required String password}) async {
    await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    await createPatientProfile(name: name, phone: phone, city: city);
  }

  @override
  Future<void> createPatientProfile({required String name, required String phone, required String city}) {
    final user = _auth.currentUser!;
    return _fs.col('users').doc(user.uid).set({
      'uid': user.uid,
      'name': name.trim(),
      'email': user.email,
      'phone': phone.trim(),
      'city': city.trim(),
      'role': 'patient',
      'hospitalId': null,
      'assignedBranchIds': <String>[],
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> resetPassword(String email) => _auth.sendPasswordResetEmail(email: email.trim());

  @override
  Future<void> changePassword(String current, String next) async {
    final user = _auth.currentUser!;
    await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email!, password: current));
    await user.updatePassword(next);
  }

  @override
  Future<void> signOut() => _auth.signOut();

  /// Spark-compatible staff provisioning: a second FirebaseApp creates the Auth
  /// account with the admin-provided password so the admin stays signed in.
  /// [writeProfile] runs as the admin and is authorised by Security Rules.
  /// The password is never stored in Firestore or audit logs; the user can
  /// change it after signing in from Profile > Change password.
  Future<void> provisionAccount(
      String email, String password, Future<void> Function(String uid) writeProfile) async {
    final app = await Firebase.initializeApp(
        name: 'provision-${DateTime.now().microsecondsSinceEpoch}', options: Firebase.app().options);
    try {
      final secondary = FirebaseAuth.instanceFor(app: app);
      if (FirebaseService.useEmulators) {
        await secondary.useAuthEmulator(FirebaseService.emulatorHost, 9099);
      }
      final credential = await secondary.createUserWithEmailAndPassword(email: email.trim(), password: password);
      try {
        await writeProfile(credential.user!.uid);
      } catch (_) {
        await credential.user!.delete(); // do not leave an orphan account
        rethrow;
      }
      await secondary.signOut();
    } finally {
      await app.delete();
    }
  }
}

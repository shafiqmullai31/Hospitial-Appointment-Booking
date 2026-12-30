import 'package:firebase_core/firebase_core.dart';

class AppException implements Exception {
  AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ActionCancelled implements Exception {
  const ActionCancelled();
}

String errorText(Object error) {
  if (error is AppException) return error.message;
  if (error is FirebaseException) {
    return switch (error.code) {
      'invalid-credential' || 'wrong-password' || 'user-not-found' => 'Invalid e-mail or password.',
      'email-already-in-use' => 'That e-mail already has an account.',
      'weak-password' => 'Choose a stronger password.',
      'user-disabled' => 'This account is disabled.',
      'too-many-requests' => 'Too many attempts. Try again later.',
      'network-request-failed' || 'unavailable' => 'No connection. Check your network.',
      'permission-denied' => 'You do not have permission to do this.',
      _ => error.message ?? error.code,
    };
  }
  return error.toString();
}

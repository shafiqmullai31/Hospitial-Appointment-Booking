import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

class FirebaseService {
  static const useEmulators = bool.fromEnvironment('USE_EMULATORS');
  static const emulatorHost = String.fromEnvironment('EMULATOR_HOST', defaultValue: 'localhost');

  static const _demoOptions = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:1234567890:android:abc123',
    messagingSenderId: '1234567890',
    projectId: 'demo-hospital',
  );

  static Future<void> initialize() async {
    await Firebase.initializeApp(
        options: useEmulators ? _demoOptions : DefaultFirebaseOptions.currentPlatform);
    if (useEmulators) {
      await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
    }
  }
}

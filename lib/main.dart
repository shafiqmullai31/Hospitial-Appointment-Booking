import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'services/firebase_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await FirebaseService.initialize();
  } catch (e) {
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Firebase setup failed:\n$e'))),
      ),
    ));
    return;
  }
  try {
    await NotificationService.instance.init();
  } catch (e) {
    debugPrint('Local reminders unavailable: $e');
  }
  runApp(ProviderScope(retry: (_, _) => null, child: const HospitalApp()));
}

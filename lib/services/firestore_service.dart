import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';

/// Single place for collection names and audit logging.
class FirestoreService {
  FirestoreService([FirebaseFirestore? db]) : db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore db;

  CollectionReference<Map<String, dynamic>> col(String name) => db.collection(name);

  /// Adds an audit record to the same batch as the action it describes.
  void audit(WriteBatch batch, AppUser actor,
      {required String? hospitalId, required String action, required String type, required String id}) {
    batch.set(col('auditLogs').doc(), {
      'actorUid': actor.uid,
      'actorRole': actor.role.name,
      'hospitalId': hospitalId,
      'action': action,
      'entityType': type,
      'entityId': id,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }
}

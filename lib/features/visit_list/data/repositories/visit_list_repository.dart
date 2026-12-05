import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:waylora/features/visit_list/data/models/visit_list_item.dart';

/// Persistence for a user's visit list.
abstract class VisitListRepository {
  /// Live list for [uid]. Emits again on every change, including local
  /// (not yet synced) writes, so the UI updates instantly even offline.
  Stream<List<VisitListItem>> watch(String uid);

  Future<void> save(String uid, VisitListItem item);

  Future<void> remove(String uid, String attractionId);
}

class FirestoreVisitListRepository implements VisitListRepository {
  FirestoreVisitListRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _collection(String uid) {
    return _firestore.collection('users').doc(uid).collection('visit_list');
  }

  @override
  Stream<List<VisitListItem>> watch(String uid) {
    return _collection(uid).snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => VisitListItem.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  @override
  Future<void> save(String uid, VisitListItem item) {
    return _collection(uid).doc(item.id).set(item.toMap());
  }

  @override
  Future<void> remove(String uid, String attractionId) {
    return _collection(uid).doc(attractionId).delete();
  }
}

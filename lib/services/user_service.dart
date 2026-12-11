import 'package:cloud_firestore/cloud_firestore.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> createUserProfile({
    required String uid,
    required String firstName,
    required String lastName,
    required String email,
  }) async {
    await _firestore.collection('users').doc(uid).set({
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> createGoogleUserProfile({
    required String uid,
    required String displayName,
    required String email,
  }) async {
    final userDoc = _firestore.collection('users').doc(uid);
    final doc = await userDoc.get();

    if (!doc.exists) {
      final cleanName = displayName.trim();

      final nameParts = cleanName.isEmpty
          ? <String>[]
          : cleanName.split(RegExp(r'\s+'));

      final firstName = nameParts.isNotEmpty ? nameParts.first : 'User';

      final lastName = nameParts.length > 1 ? nameParts.skip(1).join(' ') : '';

      await createUserProfile(
        uid: uid,
        firstName: firstName,
        lastName: lastName,
        email: email,
      );
    }
  }

  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();

    if(!doc.exists) return null;

    return doc.data();
  }

  Future<void> updateUserProfile({
    required String uid,
    required String firstName,
    required String lastName,
    String? photoUrl,
  }) async {
    final userDoc = _firestore.collection('users').doc(uid);

    final updates = <String, dynamic>{
      'firstName': firstName,
      'lastName': lastName,
    };

    if (photoUrl != null) {
      updates['photoUrl'] = photoUrl;
    }

    await userDoc.set(
      updates,
      SetOptions(merge: true),
    );
  }
}

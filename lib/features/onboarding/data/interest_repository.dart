import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../services/app_prefs.dart';

class InterestsRepository {
  InterestsRepository(this._prefs);

  final AppPrefs _prefs;

  Set<String> load() => _prefs.interests.toSet();

  Future<void> save(Set<String> ids) async {
    await _prefs.setInterests(ids);
    await _prefs.setInterestsDone();
    await syncToCloud();
  }

  Future<void> syncToCloud() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
        {'interests': _prefs.interests},
      );
    } catch (_) {
      // Offline, no profile doc yet, or rules — local copy stays the source.
    }
  }
}

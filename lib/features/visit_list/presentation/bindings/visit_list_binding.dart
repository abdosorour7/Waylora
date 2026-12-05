import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:waylora/features/visit_list/data/repositories/visit_list_repository.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';
import 'package:waylora/features/visit_list/presentation/feedback/app_snackbar.dart';

/// App-level binding: the visit list is needed on several screens (details,
/// My List, and later the map), so the controller lives for the whole session
/// and follows the signed-in user.
class VisitListBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<VisitListRepository>(
      FirestoreVisitListRepository(FirebaseFirestore.instance),
      permanent: true,
    );

    Get.put<VisitListController>(
      VisitListController(
        repository: Get.find<VisitListRepository>(),
        ownerChanges: FirebaseAuth.instance.authStateChanges().map(
          (user) => user == null
              ? null
              : VisitListOwner(uid: user.uid, isGuest: user.isAnonymous),
        ),
        onSyncError: showAppSnackbar,
      ),
      permanent: true,
    );
  }
}

import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/data/datasources/ai_chat_remote_datasource.dart';
import 'package:waylora/features/ai_chat/data/datasources/chat_local_datasource.dart';
import 'package:waylora/features/ai_chat/data/repositories/chat_repository.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';
import 'package:waylora/features/visit_list/presentation/feedback/app_snackbar.dart';

/// App-level binding. Must run after `VisitListBinding`, whose controller the
/// assistant uses to add trip places to My List.
///
/// The controller follows the signed-in user so local chat data is wiped on
/// sign-out even if the chat screen was never opened in this session.
class AiChatBinding extends Bindings {
  @override
  void dependencies() {
    final auth = FirebaseAuth.instance;
    final local = HiveChatLocalDataSource();
    final remote = DioAiChatRemoteDataSource(
      idToken: ({bool forceRefresh = false}) async =>
          auth.currentUser?.getIdToken(forceRefresh),
    );
    final visitList = Get.find<VisitListController>();

    Get.put<AiChatController>(
      AiChatController(
        repository: ChatRepository(remote: remote, local: local),
        trips: TripRepository(local),
        // Guests (anonymous users) are asked to sign in, like signed-out users.
        userChanges: auth.authStateChanges().map(
          (user) => user == null || user.isAnonymous ? null : user.uid,
        ),
        addToVisitList: visitList.add,
        isInVisitList: visitList.isSaved,
        notify: showAppSnackbar,
      ),
      permanent: true,
    );
  }
}

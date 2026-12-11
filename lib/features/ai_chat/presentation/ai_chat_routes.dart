import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';
import 'package:waylora/features/ai_chat/presentation/screens/chat_screen.dart';
import 'package:waylora/features/ai_chat/presentation/screens/saved_trips_screen.dart';
import 'package:waylora/features/ai_chat/presentation/screens/trip_plan_screen.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/screens/auth/login_screen.dart';

/// Route entry points for the trip assistant.
///
/// No per-route binding: [AiChatController] is app-wide and registered by
/// `AiChatBinding` in the app's initial binding.
class AiChatRoutes {
  AiChatRoutes._();

  static const String chat = '/ai-chat';
  static const String trip = '/ai-chat/trip';
  static const String saved = '/ai-chat/saved';

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: chat,
      page: () => ChatScreen(onSignIn: () => Get.offAll(() => LoginScreen())),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: trip,
      page: () => const TripPlanScreen(onOpenPlace: openPlace),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: saved,
      page: () => const SavedTripsScreen(),
      transition: Transition.cupertino,
    ),
  ];

  static void open() => Get.toNamed(chat);

  static void openSaved() => Get.toNamed(saved);

  static void openTrip(
    TripPlan plan, {
    bool isDraft = true,
    List<int> changedDays = const [],
  }) {
    Get.toNamed(
      trip,
      arguments: TripPlanArgs(
        trip: plan,
        isDraft: isDraft,
        changedDays: changedDays,
      ),
      preventDuplicates: false,
    );
  }

  /// Opens attraction details for a place in a trip.
  static void openPlace(String placeId) {
    final place = Get.find<AiChatController>().places.find(placeId);
    if (place != null) AttractionDetailsRoutes.open(place);
  }
}

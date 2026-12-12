import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/presentation/ai_chat_routes.dart';
import 'package:waylora/features/map/presentation/controllers/map_controller.dart';
import 'package:waylora/features/map/presentation/map_routes.dart';
import 'package:waylora/features/profile/profile_routes.dart';
import 'package:waylora/features/visit_list/presentation/visit_list_routes.dart';

abstract class MainTabs {
  static const int home = 0;
  static const int map = 1;
  static const int myList = 2;
  static const int aiChat = 3;
  static const int profile = 4;

  static const String _homeRoute = '/home';

  static bool _isHome(Route<dynamic> route) =>
      route.settings.name == _homeRoute;

  static void go(int index, {required int from}) {
    if (index == from) return;

    if (index == home) {
      Get.until(_isHome);
      return;
    }

    final String route;
    Object? arguments;
    switch (index) {
      case map:
        route = MapRoutes.map;
        arguments = const MapLaunchArgs();
      case myList:
        route = VisitListRoutes.visitList;
      case aiChat:
        route = AiChatRoutes.chat;
      case profile:
        route = ProfileRoutes.profile;
      default:
        return;
    }

    if (from == home) {
      Get.toNamed(route, arguments: arguments);
    } else {
      Get.offNamedUntil(route, _isHome, arguments: arguments);
    }
  }
}

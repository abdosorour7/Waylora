import 'package:get/get.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/data/services/location_service.dart';
import 'package:waylora/features/map/data/services/proximity_notification_service.dart';
import 'package:waylora/features/map/data/services/routing_service.dart';
import 'package:waylora/features/map/presentation/controllers/map_controller.dart';

class MapBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<LocationService>()) {
      Get.put<LocationService>(LocationService(), permanent: true);
    }

    if (!Get.isRegistered<RoutingService>()) {
      Get.put<RoutingService>(
        RoutingService(spatialRepository: Get.find<SpatialRepository>()),
        permanent: true,
      );
    }

    if (!Get.isRegistered<ProximityNotificationService>()) {
      Get.put<ProximityNotificationService>(
        ProximityNotificationService(
          spatialRepository: Get.find<SpatialRepository>(),
          locationService: Get.find<LocationService>(),
        ),
        permanent: true,
      );
    }

    Get.lazyPut<MapController>(
          () => MapController(
        spatialRepository: Get.find<SpatialRepository>(),
        locationService: Get.find<LocationService>(),
        routingService: Get.find<RoutingService>(),
        notificationService: Get.find<ProximityNotificationService>(),
      ),
    );
  }
}
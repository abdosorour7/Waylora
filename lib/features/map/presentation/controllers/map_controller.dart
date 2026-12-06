import 'dart:async';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/data/services/location_service.dart';
import 'package:waylora/features/map/data/services/proximity_notification_service.dart';
import 'package:waylora/features/map/data/services/routing_service.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';
import 'package:waylora/features/visit_list/presentation/feedback/app_snackbar.dart';

class MapLaunchArgs {
  final AttractionModel? attraction;
  final bool autoRoute;

  const MapLaunchArgs({this.attraction, this.autoRoute = false});
}

class MapController extends GetxController {
  MapController({
    required SpatialRepository spatialRepository,
    required LocationService locationService,
    required RoutingService routingService,
    required ProximityNotificationService notificationService,
    VisitListController? visitListController,
  })  : _spatialRepository = spatialRepository,
        _locationService = locationService,
        _routingService = routingService,
        _notificationService = notificationService,
        _visitListController = visitListController ??
            (Get.isRegistered<VisitListController>()
                ? Get.find<VisitListController>()
                : null);

  final SpatialRepository _spatialRepository;
  final LocationService _locationService;
  final RoutingService _routingService;
  final ProximityNotificationService _notificationService;
  final VisitListController? _visitListController;

  final fm.MapController flutterMapController = fm.MapController();

  // Used ONLY for initial camera viewport before the first GPS fix arrives.
  static const LatLng defaultCenter = LatLng(30.0444, 31.2357);

  final RxList<AttractionModel> allAttractions = <AttractionModel>[].obs;
  final RxList<AttractionModel> visibleAttractions = <AttractionModel>[].obs;
  final Rxn<AttractionModel> selectedAttraction = Rxn<AttractionModel>();
  final Rxn<LatLng> userLocation = Rxn<LatLng>();
  final Rx<LocationAccessState> locationAccess =
      LocationAccessState.denied.obs;

  final RxString searchQuery = ''.obs;
  final RxString selectedCategory = 'All'.obs;

  final Rxn<RouteResult> activeRoute = Rxn<RouteResult>();
  final Rx<TravelMode> travelMode = TravelMode.foot.obs;
  final RxBool isRouting = false.obs;
  final RxBool showGeofences = true.obs;

  StreamSubscription<LatLng>? _positionSub;
  StreamSubscription<dynamic>? _hiveSub;

  @override
  void onInit() {
    super.onInit();
    _syncVisitListIntoHive();
    _loadAttractions();

    _hiveSub = _spatialRepository.watchAttractions().listen((_) {
      _loadAttractions();
    });

    _handleLaunchArguments();
    _initLocationAndProximity();
  }

  /// Ensures any items added to My Visit List from Home/Details are also
  /// indexed in Hive so map pins, offline search, and geofences stay in sync.
  void _syncVisitListIntoHive() {
    final visitList = _visitListController;
    if (visitList == null || visitList.toVisit.isEmpty) return;

    final models = visitList.toVisit
        .map(
          (entry) => entry.attraction.copyWith(
        isInVisitList: true,
      ),
    )
        .toList(growable: false);
    unawaited(_spatialRepository.upsertAttractions(models));
  }

  void _loadAttractions() {
    final items = _spatialRepository.getAllAttractions();
    allAttractions.assignAll(items);
    _applyFilters();

    final current = selectedAttraction.value;
    if (current != null) {
      final refreshed = _spatialRepository.getAttractionById(current.id);
      if (refreshed != null) selectedAttraction.value = refreshed;
    }
  }

  void _handleLaunchArguments() {
    final args = Get.arguments;
    if (args is MapLaunchArgs && args.attraction != null) {
      selectedAttraction.value = args.attraction;
      if (args.autoRoute) {
        unawaited(buildRouteTo(args.attraction!));
      }
    } else if (args is AttractionModel) {
      selectedAttraction.value = args;
    }
  }

  Future<void> _initLocationAndProximity() async {
    final access = await _locationService.ensurePermission();
    locationAccess.value = access;

    await _notificationService.ensurePermission();

    if (access != LocationAccessState.granted) return;

    final initial = await _locationService.getCurrentLocation();
    if (initial != null) {
      userLocation.value = initial;
      if (selectedAttraction.value == null) {
        flutterMapController.move(initial, 14.5);
      }
      await _evaluateProximity(initial);
    }

    _positionSub?.cancel();
    _positionSub = _locationService
        .watchPosition(distanceFilterMeters: 5)
        .listen((pos) {
      userLocation.value = pos;
      unawaited(_evaluateProximity(pos));

      // Keep active route polyline synced dynamically as user/emulator moves.
      final dest = selectedAttraction.value;
      if (dest != null && activeRoute.value != null && !isRouting.value) {
        unawaited(buildRouteTo(dest, fitCamera: false));
      }
    });
  }

  Future<void> _evaluateProximity(LatLng pos) async {
    final plannedModels = _visitListController?.toVisit
        .map((entry) => entry.attraction)
        .toList(growable: false) ??
        const <AttractionModel>[];

    final arrived = await _notificationService.checkProximity(
      pos,
      activeDestinationId: selectedAttraction.value?.id,
      plannedVisitItems: plannedModels,
    );

    if (arrived.isNotEmpty && _visitListController != null) {
      for (final site in arrived) {
        final match = _visitListController.toVisit.firstWhereOrNull(
              (entry) =>
          entry.id == site.id ||
              entry.attraction.name.toLowerCase() == site.name.toLowerCase(),
        );
        if (match != null) {
          _visitListController.toggleVisited(match.id);
        }
      }
    }
  }

  void updateSearch(String query) {
    searchQuery.value = query;
    _applyFilters();
  }

  void selectCategory(String category) {
    selectedCategory.value = category;
    _applyFilters();
  }

  void _applyFilters() {
    final filtered = _spatialRepository.searchAttractions(
      searchQuery.value,
      categoryFilter: selectedCategory.value,
    );
    visibleAttractions.assignAll(filtered);
  }

  void selectAttraction(AttractionModel? attraction) {
    if (attraction == null) {
      selectedAttraction.value = null;
      activeRoute.value = null;
      return;
    }

    if (selectedAttraction.value?.id != attraction.id) {
      activeRoute.value = null;
    }
    selectedAttraction.value = attraction;
    flutterMapController.move(attraction.coordinates, 15.5);

    final currentLoc = userLocation.value;
    if (currentLoc != null) {
      unawaited(_evaluateProximity(currentLoc));
    }
  }

  Future<void> setTravelMode(TravelMode mode) async {
    if (travelMode.value == mode) return;
    travelMode.value = mode;
    final dest = selectedAttraction.value;
    if (dest != null) {
      await buildRouteTo(dest, fitCamera: activeRoute.value == null);
    }
  }

  Future<void> buildRouteTo(
      AttractionModel destination, {
        bool fitCamera = true,
      }) async {
    selectedAttraction.value = destination;
    isRouting.value = true;

    try {
      var origin = userLocation.value;
      if (origin == null) {
        origin = await _locationService.getCurrentLocation();
        if (origin != null) userLocation.value = origin;
      }

      if (origin == null) {
        showAppSnackbar('Enable GPS location to calculate a route');
        return;
      }

      unawaited(_evaluateProximity(origin));

      final result = await _routingService.getRoute(
        origin: origin,
        destination: destination,
        mode: travelMode.value,
      );
      activeRoute.value = result;

      if (fitCamera && result.points.length >= 2) {
        final bounds = fm.LatLngBounds.fromPoints(result.points);
        flutterMapController.fitCamera(
          fm.CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.fromLTRB(48, 130, 48, 300),
          ),
        );
      }
    } finally {
      isRouting.value = false;
    }
  }

  bool isSavedInVisitList(String attractionId) {
    return _visitListController?.isSaved(attractionId) ?? false;
  }

  void toggleSaveAttraction(AttractionModel attraction) {
    final visitList = _visitListController;
    if (visitList == null) return;

    if (visitList.isSaved(attraction.id)) {
      visitList.remove(attraction.id);
      _notificationService.resetSessionFor(attraction.id);
      showAppSnackbar('Removed from My Visit List');
    } else if (visitList.add(attraction)) {
      _notificationService.resetSessionFor(attraction.id);
      showAppSnackbar('Saved to My Visit List');
      final currentLoc = userLocation.value;
      if (currentLoc != null) {
        unawaited(_evaluateProximity(currentLoc));
      }
    } else {
      showAppSnackbar('Sign in to save places to your list');
    }
  }

  Future<void> recenterOnUser() async {
    final fresh = await _locationService.getCurrentLocation();
    if (fresh != null) {
      userLocation.value = fresh;
      flutterMapController.move(fresh, 15.5);
      await _evaluateProximity(fresh);
    } else {
      await _initLocationAndProximity();
    }
  }

  double? distanceFromUserMeters(AttractionModel attraction) {
    final loc = userLocation.value;
    if (loc == null) return null;
    return _locationService.distanceBetween(loc, attraction.coordinates);
  }

  @override
  void onClose() {
    _positionSub?.cancel();
    _hiveSub?.cancel();
    flutterMapController.dispose();
    super.onClose();
  }
}
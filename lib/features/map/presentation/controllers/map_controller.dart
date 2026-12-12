import 'dart:async';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/presentation/controllers/attractions_controller.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/data/services/geofence_service.dart';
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
  LatLng? _lastApiSyncLocation;

  @override
  void onInit() {
    super.onInit();
    _loadAttractions();
    unawaited(_syncVisitListIntoHive());
    _bindHiveWatcher();

    _handleLaunchArguments();
    _initLocationAndProximity();
  }

  void _bindHiveWatcher() {
    _hiveSub?.cancel();
    _hiveSub = _spatialRepository.watchAttractions().listen((_) {
      _loadAttractions();
      _syncVisitedFlagsToVisitList();
    });
  }

  void _syncVisitedFlagsToVisitList() {
    final visitList = _visitListController;
    if (visitList == null) return;

    for (final item in visitList.toVisit.toList()) {
      final cached = _spatialRepository.getAttractionById(item.id);
      if (cached != null && cached.isVisited) {
        visitList.toggleVisited(item.id);
      }
    }
  }

  Future<void> _syncVisitListIntoHive() async {
    final visitList = _visitListController;
    if (visitList == null) return;

    await _spatialRepository.syncVisitListItems([
      ...visitList.toVisit,
      ...visitList.visited,
    ]);
    _loadAttractions();
  }

  Future<void> _reconcileUncheckedVisitItems() async {
    final visitList = _visitListController;
    if (visitList == null) return;

    final resetModels = <AttractionModel>[];
    for (final item in visitList.toVisit) {
      final cached = _spatialRepository.getAttractionById(item.id);
      if (cached != null && cached.isVisited) {
        _notificationService.resetSessionFor(item.id);
        resetModels.add(
          cached.copyWith(isVisited: false, isInVisitList: true),
        );
      }
    }

    if (resetModels.isNotEmpty) {
      await _spatialRepository.upsertAttractions(resetModels);
      _refreshGeofencePriority();
    }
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
      unawaited(_spatialRepository.upsertAttractions([args.attraction!]));
      final canonical = _spatialRepository.resolveCanonical(args.attraction!);
      selectedAttraction.value = canonical;
      if (args.autoRoute) {
        unawaited(buildRouteTo(canonical));
      }
    } else if (args is AttractionModel) {
      unawaited(_spatialRepository.upsertAttractions([args]));
      selectedAttraction.value = _spatialRepository.resolveCanonical(args);
    }
  }

  AttractionModel resolveForDetails(AttractionModel site) {
    final canonical = _spatialRepository.resolveCanonical(site);
    final visitList = _visitListController;
    if (visitList == null) return canonical;

    final target = canonical.name.toLowerCase();
    final savedEntry = visitList.toVisit.firstWhereOrNull(
          (e) =>
      e.id == canonical.id ||
          e.attraction.name.toLowerCase() == target,
    ) ??
        visitList.visited.firstWhereOrNull(
              (e) =>
          e.id == canonical.id ||
              e.attraction.name.toLowerCase() == target,
        );

    return savedEntry != null ? savedEntry.attraction : canonical;
  }

  Future<void> _initLocationAndProximity() async {
    final access = await _locationService.ensurePermission();
    locationAccess.value = access;

    if (access != LocationAccessState.granted) return;

    // Start or keep app-wide foreground monitoring active without overlapping
    // runtime permission dialogs.
    unawaited(_notificationService.startForegroundMonitoring());

    final initial = await _locationService.getCurrentLocation();
    if (initial != null) {
      userLocation.value = initial;
      if (selectedAttraction.value == null) {
        flutterMapController.move(initial, 14.5);
      }
      await _evaluateProximity(initial);
      _syncNearbyApiIfMoved(initial);
      if (Get.isRegistered<WayloraGeofenceService>()) {
        unawaited(
          Get.find<WayloraGeofenceService>().syncGeofenceWindow(initial),
        );
      }
    }

    _positionSub?.cancel();
    _positionSub = _locationService
        .watchPosition(distanceFilterMeters: 5)
        .listen((pos) {
      userLocation.value = pos;
      unawaited(_evaluateProximity(pos));
      _syncNearbyApiIfMoved(pos);

      if (Get.isRegistered<WayloraGeofenceService>()) {
        unawaited(
          Get.find<WayloraGeofenceService>().syncGeofenceWindow(pos),
        );
      }

      final dest = selectedAttraction.value;
      if (dest != null && activeRoute.value != null && !isRouting.value) {
        unawaited(
          buildRouteTo(
            dest,
            fitCamera: false,
            notifyOfflineFallback: false,
          ),
        );
      }
    });
  }

  void _syncNearbyApiIfMoved(LatLng pos) {
    final shouldRefresh = _lastApiSyncLocation == null ||
        _locationService.distanceBetween(_lastApiSyncLocation!, pos) > 1000.0;

    if (shouldRefresh && Get.isRegistered<AttractionsController>()) {
      _lastApiSyncLocation = pos;
      unawaited(
        Get.find<AttractionsController>().loadInitialAttractions(
          lat: pos.latitude,
          lng: pos.longitude,
        ),
      );
    }
  }

  Future<void> _evaluateProximity(LatLng pos) async {
    await _reconcileUncheckedVisitItems();

    final plannedModels = _visitListController?.toVisit
        .map((entry) => entry.attraction)
        .toList(growable: false) ??
        const <AttractionModel>[];

    final arrivedSaved = await _notificationService.checkProximity(
      pos,
      activeDestinationId: selectedAttraction.value?.id,
      plannedVisitItems: plannedModels,
    );

    if (arrivedSaved.isNotEmpty && _visitListController != null) {
      for (final site in arrivedSaved) {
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

    final canonical = _spatialRepository.resolveCanonical(attraction);
    if (selectedAttraction.value?.id != canonical.id) {
      activeRoute.value = null;
    }
    selectedAttraction.value = canonical;
    flutterMapController.move(canonical.coordinates, 15.5);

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
        bool notifyOfflineFallback = true,
      }) async {
    final canonical = _spatialRepository.resolveCanonical(destination);
    selectedAttraction.value = canonical;
    isRouting.value = true;

    try {
      var origin = userLocation.value;
      if (origin == null) {
        origin = await _locationService.getCurrentLocation();
        if (origin != null) userLocation.value = origin;
      }

      if (origin == null) {
        showAppSnackbar(
          'Enable GPS location to calculate a route',
          bottomOffset: 235,
        );
        return;
      }

      unawaited(_evaluateProximity(origin));

      final result = await _routingService.getRoute(
        origin: origin,
        destination: canonical,
        mode: travelMode.value,
      );
      activeRoute.value = result;

      if (result.isOfflineFallback && notifyOfflineFallback) {
        final modeLabel =
        travelMode.value == TravelMode.foot ? 'walking' : 'driving';
        showAppSnackbar(
          'Offline: this $modeLabel route was never cached in memory—showing direct path',
          bottomOffset: 235,
          duration: const Duration(seconds: 4),
        );
      }

      if (fitCamera && result.points.length >= 2) {
        final bounds = fm.LatLngBounds.fromPoints(result.points);
        if (bounds.southWest != bounds.northEast) {
          flutterMapController.fitCamera(
            fm.CameraFit.bounds(
              bounds: bounds,
              padding: const EdgeInsets.fromLTRB(48, 130, 48, 300),
            ),
          );
        } else {
          flutterMapController.move(canonical.coordinates, 16.0);
        }
      }
    } finally {
      isRouting.value = false;
    }
  }

  bool isSavedInVisitList(String attractionId) {
    final visitList = _visitListController;
    if (visitList == null) return false;
    if (visitList.isSaved(attractionId)) return true;

    final site = _spatialRepository.getAttractionById(attractionId);
    if (site == null) return false;

    final target = site.name.toLowerCase();
    return visitList.toVisit.any(
          (entry) => entry.attraction.name.toLowerCase() == target,
    ) ||
        visitList.visited.any(
              (entry) => entry.attraction.name.toLowerCase() == target,
        );
  }

  bool isVisitedInVisitList(String attractionId) {
    final visitList = _visitListController;
    if (visitList == null) return false;
    if (visitList.visited.any((e) => e.id == attractionId)) return true;

    final site = _spatialRepository.getAttractionById(attractionId);
    if (site == null) return false;

    final target = site.name.toLowerCase();
    return visitList.visited.any(
          (entry) => entry.attraction.name.toLowerCase() == target,
    );
  }

  void toggleSaveAttraction(AttractionModel attraction) {
    final visitList = _visitListController;
    if (visitList == null) return;

    final canonical = resolveForDetails(attraction);
    final target = canonical.name.toLowerCase();
    final existingSaved = visitList.toVisit.firstWhereOrNull(
          (e) =>
      e.id == canonical.id ||
          e.attraction.name.toLowerCase() == target,
    ) ??
        visitList.visited.firstWhereOrNull(
              (e) =>
          e.id == canonical.id ||
              e.attraction.name.toLowerCase() == target,
        );

    if (existingSaved != null) {
      visitList.remove(existingSaved.id);
      if (existingSaved.id != canonical.id) {
        visitList.remove(canonical.id);
      }
      _refreshGeofencePriority();
      _notificationService.resetSessionFor(canonical.id);
      _notificationService.resetSessionFor(existingSaved.id);
      showAppSnackbar('Removed from My Visit List', bottomOffset: 235);
    } else if (visitList.add(canonical)) {
      _notificationService.resetSessionFor(canonical.id);
      _refreshGeofencePriority();
      showAppSnackbar('Saved to My Visit List', bottomOffset: 235);
      final currentLoc = userLocation.value;
      if (currentLoc != null) {
        unawaited(_evaluateProximity(currentLoc));
      }
    } else {
      showAppSnackbar(
        'Sign in to save places to your list',
        bottomOffset: 235,
      );
    }
  }

  void _refreshGeofencePriority() {
    final loc = userLocation.value;
    if (loc != null && Get.isRegistered<WayloraGeofenceService>()) {
      unawaited(
        Get.find<WayloraGeofenceService>().syncGeofenceWindow(loc, force: true),
      );
    }
  }

  Future<void> recenterOnUser() async {
    final fresh = await _locationService.getCurrentLocation();
    if (fresh != null) {
      userLocation.value = fresh;
      flutterMapController.move(fresh, 15.5);
      await _evaluateProximity(fresh);
      _syncNearbyApiIfMoved(fresh);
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
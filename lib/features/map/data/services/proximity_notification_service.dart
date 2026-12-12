import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/data/services/location_service.dart';
import 'package:waylora/services/app_prefs.dart';

@pragma('vm:entry-point')
Future<void> onWayloraNotificationAction(ReceivedAction receivedAction) async {
  final attractionId = receivedAction.payload?['attractionId'];
  if (attractionId == null || attractionId.isEmpty) return;

  if (Get.isRegistered<SpatialRepository>()) {
    final site = Get.find<SpatialRepository>().getAttractionById(attractionId);
    if (site != null) {
      AttractionDetailsRoutes.open(site);
    }
  }
}

class ProximityNotificationService {
  ProximityNotificationService({
    required SpatialRepository spatialRepository,
    required LocationService locationService,
  })  : _spatialRepository = spatialRepository,
        _locationService = locationService;

  static const String channelKey = 'waylora_proximity_v3';
  static const String channelGroupKey = 'waylora_alerts';

  final SpatialRepository _spatialRepository;
  final LocationService _locationService;

  final Set<String> _notifiedThisSession = <String>{};
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    await AwesomeNotifications().initialize(
      null,
      [
        NotificationChannel(
          channelGroupKey: channelGroupKey,
          channelKey: channelKey,
          channelName: 'Nearby Attractions',
          channelDescription:
          'Persistent alerts when you arrive near a planned or active Waylora attraction.',
          defaultColor: const Color(0xFF147D73),
          ledColor: const Color(0xFF147D73),
          importance: NotificationImportance.Max,
          defaultPrivacy: NotificationPrivacy.Public,
          playSound: true,
          enableVibration: true,
          channelShowBadge: true,
        ),
      ],
      channelGroups: [
        NotificationChannelGroup(
          channelGroupKey: channelGroupKey,
          channelGroupName: 'Waylora Exploration Alerts',
        ),
      ],
      debug: kDebugMode,
    );

    await AwesomeNotifications().setListeners(
      onActionReceivedMethod: onWayloraNotificationAction,
    );

    _initialized = true;
  }

  Future<void> ensurePermission() async {
    await init();
    final isAllowed = await AwesomeNotifications().isNotificationAllowed();
    if (!isAllowed) {
      await AwesomeNotifications().requestPermissionToSendNotifications();
    }
  }

  /// Clears session lock so re-testing or unchecking an item in My Visit List
  /// allows the arrival notification to fire again.
  void resetSessionFor(String attractionId) {
    _notifiedThisSession.remove(attractionId);
  }

  void resetAllSessionAlerts() {
    _notifiedThisSession.clear();
  }

  /// Evaluates both cached Hive sites and active Visit List items so every
  /// planned or selected attraction triggers a persistent lock-screen/shade alert.
  Future<List<AttractionModel>> checkProximity(
      LatLng userLocation, {
        String? activeDestinationId,
        List<AttractionModel> plannedVisitItems = const <AttractionModel>[],
      }) async {
    await init();
    final newlyArrived = <AttractionModel>[];

    // Merge Hive attractions + planned Visit List items by ID.
    final candidatesById = <String, AttractionModel>{
      for (final site in _spatialRepository.getAllAttractions()) site.id: site,
      for (final planned in plannedVisitItems) planned.id: planned,
    };

    final plannedIds = {for (final p in plannedVisitItems) p.id};

    for (final site in candidatesById.values) {
      if (site.isVisited || _notifiedThisSession.contains(site.id)) continue;

      final isTarget = site.id == activeDestinationId;
      final isPlannedStop = plannedIds.contains(site.id);
      if (!isTarget && !isPlannedStop) continue;

      final distance = _locationService.distanceBetween(
        userLocation,
        site.coordinates,
      );

      if (distance <= site.geofenceRadiusMeters) {
        _notifiedThisSession.add(site.id);
        await _spatialRepository.upsertAttractions([
          site.copyWith(isVisited: true, isInVisitList: isPlannedStop),
        ]);
        await _spatialRepository.markAsVisited(site.id);
        newlyArrived.add(site.copyWith(isVisited: true));

        // Arrival is still recorded above; the user's "Nearby attraction
        // alerts" setting only decides whether a notification is shown.
        if (Get.isRegistered<AppPrefs>() &&
            !Get.find<AppPrefs>().nearbyAlertsEnabled) {
          continue;
        }

        final roundedMeters = distance.round();
        final hasNetworkImage = site.imageUrl.startsWith('http');

        await AwesomeNotifications().createNotification(
          content: NotificationContent(
            id: site.id.hashCode & 0x7fffffff,
            channelKey: channelKey,
            title: 'map_notif_title'.tr,
            body: 'map_notif_body'.trParams({
              'm': '$roundedMeters',
              'name': site.name,
            }),
            largeIcon: hasNetworkImage ? site.imageUrl : null,
            roundedLargeIcon: true,
            notificationLayout: NotificationLayout.Default,
            autoDismissible: false,
            locked: false,
            category: NotificationCategory.Navigation,
            payload: {'attractionId': site.id},
          ),
          actionButtons: [
            NotificationActionButton(
              key: 'SEE_DETAILS',
              label: 'map_notif_see_details'.tr,
              actionType: ActionType.Default,
              autoDismissible: false,
            ),
            NotificationActionButton(
              key: 'ASK_GUIDE',
              label: 'map_notif_ask_guide'.tr,
              actionType: ActionType.Default,
              autoDismissible: false,
            ),
          ],
        );
      }
    }

    return newlyArrived;
  }
}
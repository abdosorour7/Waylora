import 'dart:async';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:latlong2/latlong.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/data/services/geofence_service.dart';
import 'package:waylora/features/map/data/services/location_service.dart';

const String wayloraNotifStateBoxName = 'waylora_notif_state';

Future<void> _removeActiveIdFromDisk(int notifId) async {
  try {
    await Hive.initFlutter();
    final box = Hive.isBoxOpen(wayloraNotifStateBoxName)
        ? Hive.box<dynamic>(wayloraNotifStateBoxName)
        : await Hive.openBox<dynamic>(wayloraNotifStateBoxName);
    final active =
        (box.get('active_notif_ids') as List?)?.cast<int>().toList() ?? <int>[];
    if (active.remove(notifId)) {
      await box.put('active_notif_ids', active);
    }
  } catch (e) {
    debugPrint('[WayloraProximity] Active ID disk sync error: $e');
  }
}

@pragma('vm:entry-point')
Future<void> onWayloraNotificationAction(ReceivedAction receivedAction) async {
  final notifId = receivedAction.id;
  if (notifId != null) {
    await _removeActiveIdFromDisk(notifId);
    if (Get.isRegistered<ProximityNotificationService>()) {
      Get.find<ProximityNotificationService>()
          .handleNotificationDismissed(notifId);
    }
  }

  final attractionId = receivedAction.payload?['attractionId'];
  if (attractionId == null || attractionId.isEmpty) return;

  if (Get.isRegistered<SpatialRepository>()) {
    final site = Get.find<SpatialRepository>().getAttractionById(attractionId);
    if (site != null) {
      AttractionDetailsRoutes.open(site);
    }
  }
}

@pragma('vm:entry-point')
Future<void> onWayloraNotificationDismissed(
    ReceivedAction dismissedAction,
    ) async {
  final dismissedId = dismissedAction.id;
  if (dismissedId == null) return;

  await _removeActiveIdFromDisk(dismissedId);

  if (Get.isRegistered<ProximityNotificationService>()) {
    Get.find<ProximityNotificationService>()
        .handleNotificationDismissed(dismissedId);
  }
}

class ProximityNotificationService extends GetxService
    with WidgetsBindingObserver {
  ProximityNotificationService({
    required SpatialRepository spatialRepository,
    required LocationService locationService,
  })  : _spatialRepository = spatialRepository,
        _locationService = locationService;

  static const String channelKey = 'waylora_proximity_v4';
  static const String channelGroupKey = 'waylora_alerts';
  static const String appIconResource = 'resource://mipmap/ic_launcher';
  static const Color brandGreen = Color(0xFF147D73);
  static const int maxActiveNotifications = 3;

  /// Anti-jitter exit margin beyond the 150 m trigger radius (150 + 30 = 180 m).
  static const double exitBufferMeters = 30.0;
  static const Duration _dispatchCooldown = Duration(seconds: 5);

  final SpatialRepository _spatialRepository;
  final LocationService _locationService;

  final Set<String> _notifiedThisSession = <String>{};
  final List<AttractionModel> _notifiedSitesThisSession = <AttractionModel>[];
  final List<int> _activeNotificationIds = <int>[];

  StreamSubscription<LatLng>? _positionSub;
  StreamSubscription<dynamic>? _catalogSub;
  Timer? _cooldownDrainTimer;
  Timer? _catalogSyncTimer;
  Timer? _initialFixRetryTimer;
  LatLng? _lastKnownLocation;
  DateTime? _lastDispatchTime;
  int _lastHeartbeatSavedMs = 0;
  bool _isChecking = false;
  bool _isMonitoring = false;
  bool _isStarting = false;
  bool _observerAttached = false;
  bool _wasPausedInBackground = false;
  static bool _initialized = false;

  @override
  void onClose() {
    if (_observerAttached) {
      WidgetsBinding.instance.removeObserver(this);
      _observerAttached = false;
    }
    _cooldownDrainTimer?.cancel();
    _catalogSyncTimer?.cancel();
    _initialFixRetryTimer?.cancel();
    _positionSub?.cancel();
    _catalogSub?.cancel();
    _positionSub = null;
    _catalogSub = null;
    _isMonitoring = false;
    super.onClose();
  }

  static Future<void> initializeChannels() async {
    if (_initialized) return;

    await AwesomeNotifications().initialize(
      appIconResource,
      [
        NotificationChannel(
          channelGroupKey: channelGroupKey,
          channelKey: channelKey,
          channelName: 'Nearby Attractions',
          channelDescription:
          'Alerts when you arrive near any Waylora attraction.',
          defaultColor: brandGreen,
          ledColor: brandGreen,
          importance: NotificationImportance.Max,
          defaultPrivacy: NotificationPrivacy.Public,
          playSound: true,
          enableVibration: true,
          channelShowBadge: true,
          criticalAlerts: true,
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

    await AwesomeNotifications().removeChannel('waylora_proximity_v3');

    await AwesomeNotifications().setListeners(
      onActionReceivedMethod: onWayloraNotificationAction,
      onDismissActionReceivedMethod: onWayloraNotificationDismissed,
    );

    _initialized = true;
  }

  Future<void> init() => initializeChannels();

  Future<Box<dynamic>> _getNotifStateBox() async {
    if (Hive.isBoxOpen(wayloraNotifStateBoxName)) {
      return Hive.box<dynamic>(wayloraNotifStateBoxName);
    }
    return Hive.openBox<dynamic>(wayloraNotifStateBoxName);
  }

  Future<void> _loadSharedStateFromDisk() async {
    try {
      final box = await _getNotifStateBox();
      final notified =
          (box.get('notified_ids') as List?)?.cast<String>() ?? const <String>[];
      final active =
          (box.get('active_notif_ids') as List?)?.cast<int>() ?? const <int>[];
      final lastMs = box.get('last_dispatch_ms') as int?;

      final isStaleSession = lastMs == null ||
          (DateTime.now().millisecondsSinceEpoch - lastMs) >
              const Duration(minutes: 30).inMilliseconds;

      if (isStaleSession) {
        _notifiedThisSession.clear();
        _notifiedSitesThisSession.clear();
        for (final staleId in active) {
          await AwesomeNotifications().cancel(staleId);
        }
        _activeNotificationIds.clear();
        _lastDispatchTime = null;
        await _saveSharedStateToDisk();
        return;
      }

      _notifiedThisSession
        ..clear()
        ..addAll(notified);
      _notifiedSitesThisSession
        ..clear()
        ..addAll(
          notified
              .map((id) => _spatialRepository.getAttractionById(id))
              .whereType<AttractionModel>(),
        );

      final trimmedActive = <int>[];
      for (final id in active) {
        if (!trimmedActive.contains(id)) {
          trimmedActive.add(id);
        }
      }
      while (trimmedActive.length > maxActiveNotifications) {
        final overflowId = trimmedActive.removeAt(0);
        await AwesomeNotifications().cancel(overflowId);
      }

      _activeNotificationIds
        ..clear()
        ..addAll(trimmedActive);
      _lastDispatchTime = DateTime.fromMillisecondsSinceEpoch(lastMs);
      if (trimmedActive.length != active.length) {
        await _saveSharedStateToDisk();
      }
    } catch (e) {
      debugPrint('[WayloraProximity] Shared state load error: $e');
    }
  }

  Future<void> _saveSharedStateToDisk({bool includeHeartbeat = true}) async {
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final box = await _getNotifStateBox();
      await box.put('notified_ids', _notifiedThisSession.toList());
      await box.put('active_notif_ids', _activeNotificationIds.toList());
      if (_lastDispatchTime != null) {
        await box.put(
          'last_dispatch_ms',
          _lastDispatchTime!.millisecondsSinceEpoch,
        );
      }
      if (includeHeartbeat && !_wasPausedInBackground) {
        await box.put('fg_heartbeat_ms', nowMs);
        _lastHeartbeatSavedMs = nowMs;
      }
    } catch (e) {
      debugPrint('[WayloraProximity] Shared state save error: $e');
    }
  }

  Future<void> _pulseForegroundHeartbeat() async {
    if (_wasPausedInBackground) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if ((nowMs - _lastHeartbeatSavedMs) < 5000) return;
    _lastHeartbeatSavedMs = nowMs;
    try {
      final box = await _getNotifStateBox();
      await box.put('fg_heartbeat_ms', nowMs);
    } catch (_) {}
  }

  /// Enforces the hard tray cap of [maxActiveNotifications] by cancelling any
  /// overflow IDs on the OS shade rather than silently forgetting them.
  Future<void> _enforceActiveSlotCap() async {
    var removedAny = false;
    while (_activeNotificationIds.length > maxActiveNotifications) {
      final oldestId = _activeNotificationIds.removeAt(0);
      await AwesomeNotifications().cancel(oldestId);
      removedAny = true;
    }
    if (removedAny) {
      await _saveSharedStateToDisk();
    }
  }

  void handleNotificationDismissed(int dismissedId) {
    _activeNotificationIds.remove(dismissedId);
    unawaited(_saveSharedStateToDisk());
    if (_activeNotificationIds.length < maxActiveNotifications &&
        !_wasPausedInBackground) {
      _scheduleNextInCluster();
    }
  }

  Future<void> startForegroundMonitoring() async {
    if (_isMonitoring || _isStarting) return;
    _isStarting = true;

    try {
      if (!_observerAttached) {
        WidgetsBinding.instance.addObserver(this);
        _observerAttached = true;
      }

      await init();
      await _loadSharedStateFromDisk();
      await _pulseForegroundHeartbeat();

      await ensurePermission();
      await Future<void>.delayed(const Duration(milliseconds: 350));

      final locationAccess = await _locationService.ensurePermission();
      if (locationAccess != LocationAccessState.granted) {
        _isMonitoring = false;
        return;
      }

      _isMonitoring = true;

      await _catalogSub?.cancel();
      _catalogSub = _spatialRepository.watchAttractions().listen((_) {
        _catalogSyncTimer?.cancel();
        _catalogSyncTimer = Timer(const Duration(milliseconds: 500), () {
          final loc = _lastKnownLocation;
          if (loc != null && !_wasPausedInBackground) {
            unawaited(checkProximity(loc));
          }
        });
      });

      final initialFix = await _locationService.getCurrentLocation();
      if (initialFix != null) {
        _lastKnownLocation = initialFix;
        _syncBackgroundGeofences(initialFix);
        await checkProximity(initialFix);
      } else {
        _retryInitialFixOnColdBoot();
      }

      await _positionSub?.cancel();
      _positionSub = _locationService
          .watchPosition(distanceFilterMeters: 5)
          .listen(
            (pos) {
          _initialFixRetryTimer?.cancel();
          _lastKnownLocation = pos;
          unawaited(checkProximity(pos));
        },
        onError: (Object e) => debugPrint('[WayloraProximity] Stream error: $e'),
      );
    } finally {
      _isStarting = false;
    }
  }

  void _retryInitialFixOnColdBoot([int attempt = 1]) {
    if (attempt > 5 || _lastKnownLocation != null || !_isMonitoring) return;
    _initialFixRetryTimer?.cancel();
    _initialFixRetryTimer = Timer(const Duration(seconds: 2), () async {
      if (_lastKnownLocation != null || !_isMonitoring) return;
      final fix = await _locationService.getCurrentLocation();
      if (fix != null) {
        _lastKnownLocation = fix;
        _syncBackgroundGeofences(fix);
        await checkProximity(fix);
      } else {
        _retryInitialFixOnColdBoot(attempt + 1);
      }
    });
  }

  void _syncBackgroundGeofences(LatLng pos) {
    if (Get.isRegistered<WayloraGeofenceService>()) {
      unawaited(Get.find<WayloraGeofenceService>().syncGeofenceWindow(pos));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _wasPausedInBackground = true;
      _cooldownDrainTimer?.cancel();
      _positionSub?.pause();
      final loc = _lastKnownLocation;
      if (loc != null) {
        _syncBackgroundGeofences(loc);
      }
    } else if (state == AppLifecycleState.resumed) {
      _wasPausedInBackground = false;
      unawaited(_pulseForegroundHeartbeat());

      if (!_isMonitoring) {
        unawaited(startForegroundMonitoring());
        return;
      }
      _positionSub?.resume();
      unawaited(_syncOnResume());
    }
  }

  Future<void> _syncOnResume() async {
    await _loadSharedStateFromDisk();

    final currentFix = await _locationService.getCurrentLocation();
    if (currentFix != null) {
      _lastKnownLocation = currentFix;
      await checkProximity(currentFix);
    }
  }

  Future<bool> ensurePermission() async {
    await init();
    var isAllowed = await AwesomeNotifications().isNotificationAllowed();
    if (!isAllowed) {
      isAllowed =
      await AwesomeNotifications().requestPermissionToSendNotifications();
    }
    return isAllowed;
  }

  void resetSessionFor(String attractionId) {
    final removedSite = _spatialRepository.getAttractionById(attractionId);
    _notifiedThisSession.remove(attractionId);
    _notifiedSitesThisSession.removeWhere((s) {
      if (s.id == attractionId) return true;
      if (removedSite != null && _isSamePhysicalAlertSite(s, removedSite)) {
        _notifiedThisSession.remove(s.id);
        return true;
      }
      return false;
    });
    unawaited(_saveSharedStateToDisk());
  }

  Future<void> resetAllSessionAlerts() async {
    _cooldownDrainTimer?.cancel();
    for (final id in _activeNotificationIds) {
      await AwesomeNotifications().cancel(id);
    }
    _notifiedThisSession.clear();
    _notifiedSitesThisSession.clear();
    _activeNotificationIds.clear();
    _lastDispatchTime = null;
    await _saveSharedStateToDisk();
  }

  void _scheduleNextInCluster() {
    if (_cooldownDrainTimer?.isActive ?? false) return;
    if (_activeNotificationIds.length >= maxActiveNotifications) return;

    final now = DateTime.now();
    final remaining = _lastDispatchTime == null
        ? Duration.zero
        : (_dispatchCooldown - now.difference(_lastDispatchTime!));
    final delay = remaining.isNegative
        ? const Duration(milliseconds: 300)
        : remaining + const Duration(milliseconds: 250);

    _cooldownDrainTimer = Timer(delay, () {
      final loc = _lastKnownLocation;
      if (loc != null && !_wasPausedInBackground) {
        unawaited(checkProximity(loc));
      }
    });
  }

  static String _normalizePlaceName(String raw) => raw
      .toLowerCase()
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
      .replaceAll(RegExp(r'[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'^the '), '');

  bool _isSamePhysicalAlertSite(AttractionModel a, AttractionModel b) {
    if (a.id == b.id) return true;
    final dist = Geolocator.distanceBetween(
      a.latitude,
      a.longitude,
      b.latitude,
      b.longitude,
    );
    if (dist <= 65.0) return true;
    if (dist <= 220.0) {
      final normA = _normalizePlaceName(a.name);
      final normB = _normalizePlaceName(b.name);
      if (normA.isNotEmpty &&
          normB.isNotEmpty &&
          (normA == normB || normA.contains(normB) || normB.contains(normA))) {
        return true;
      }
    }
    return false;
  }

  bool _alreadyNotifiedPhysicalSpot(AttractionModel candidate) {
    if (_notifiedThisSession.contains(candidate.id)) return true;
    return _notifiedSitesThisSession.any(
          (notified) => _isSamePhysicalAlertSite(notified, candidate),
    );
  }

  bool _clearExitLockForSite(AttractionModel site) {
    var removed = _notifiedThisSession.remove(site.id);
    _notifiedSitesThisSession.removeWhere((notified) {
      if (notified.id == site.id || _isSamePhysicalAlertSite(notified, site)) {
        _notifiedThisSession.remove(notified.id);
        removed = true;
        return true;
      }
      return false;
    });
    return removed;
  }

  Future<List<AttractionModel>> checkProximity(
      LatLng userLocation, {
        String? activeDestinationId,
        List<AttractionModel> plannedVisitItems = const <AttractionModel>[],
      }) async {
    _lastKnownLocation = userLocation;
    if (_isChecking) return const <AttractionModel>[];
    _isChecking = true;

    try {
      await init();
      unawaited(_pulseForegroundHeartbeat());
      final newlyArrivedSaved = <AttractionModel>[];

      final candidatesById = <String, AttractionModel>{
        for (final site in _spatialRepository.getAllAttractions()) site.id: site,
        for (final planned in plannedVisitItems) planned.id: planned,
      };

      final plannedIds = <String>{
        for (final p in plannedVisitItems) p.id,
        for (final site in candidatesById.values)
          if (site.isInVisitList) site.id,
      };
      final plannedNames = <String>{
        for (final p in plannedVisitItems) p.name.toLowerCase(),
        for (final site in candidatesById.values)
          if (site.isInVisitList) site.name.toLowerCase(),
      };

      final inRangeUnnotified = <({
      AttractionModel site,
      double distance,
      bool isPlanned,
      })>[];
      var sessionChanged = false;

      for (final site in candidatesById.values) {
        final effectiveRadius = site.geofenceRadiusMeters <
            WayloraGeofenceService.minNativeRadiusMeters
            ? WayloraGeofenceService.minNativeRadiusMeters
            : site.geofenceRadiusMeters;

        final distance = _locationService.distanceBetween(
          userLocation,
          site.coordinates,
        );

        // Re-arm alert once user steps outside effectiveRadius + 30 m buffer (180 m).
        if (distance > effectiveRadius + exitBufferMeters) {
          if (_clearExitLockForSite(site)) {
            sessionChanged = true;
          }
          continue;
        }

        if (distance > effectiveRadius) continue;

        final isPlannedStop = plannedIds.contains(site.id) ||
            plannedNames.contains(site.name.toLowerCase());

        if (isPlannedStop && !site.isVisited) {
          try {
            if (_spatialRepository.getAttractionById(site.id) == null) {
              await _spatialRepository.upsertAttractions([site]);
            }
            await _spatialRepository.upsertAttractions([
              site.copyWith(isVisited: true, isInVisitList: true),
            ]);
            await _spatialRepository.markAsVisited(site.id);
            newlyArrivedSaved.add(site.copyWith(isVisited: true));
          } catch (e) {
            debugPrint(
              '[WayloraProximity] Hive persistence error for ${site.name}: $e',
            );
          }
        }

        if (_alreadyNotifiedPhysicalSpot(site)) {
          if (_notifiedThisSession.add(site.id)) {
            sessionChanged = true;
          }
          continue;
        }

        inRangeUnnotified.add((
        site: site,
        distance: distance,
        isPlanned: isPlannedStop,
        ));
      }

      if (sessionChanged) {
        await _saveSharedStateToDisk();
      }

      if (inRangeUnnotified.isEmpty) return newlyArrivedSaved;

      await _enforceActiveSlotCap();

      if (_activeNotificationIds.length >= maxActiveNotifications) {
        return newlyArrivedSaved;
      }

      final now = DateTime.now();
      if (_lastDispatchTime != null &&
          now.difference(_lastDispatchTime!) < _dispatchCooldown) {
        _scheduleNextInCluster();
        return newlyArrivedSaved;
      }

      final allowed = await AwesomeNotifications().isNotificationAllowed();
      if (!allowed) return newlyArrivedSaved;

      inRangeUnnotified.sort((a, b) {
        if (a.isPlanned != b.isPlanned) {
          return a.isPlanned ? -1 : 1;
        }
        return a.distance.compareTo(b.distance);
      });

      final winner = inRangeUnnotified.first;

      _notifiedThisSession.add(winner.site.id);
      _notifiedSitesThisSession.add(winner.site);
      _lastDispatchTime = now;
      await _saveSharedStateToDisk();

      final sent = await _dispatchArrivalNotification(
        site: winner.site,
        roundedMeters: winner.distance.round(),
      );

      if (sent) {
        await _saveSharedStateToDisk();
        final remainingDistinct = inRangeUnnotified
            .skip(1)
            .where((c) => !_alreadyNotifiedPhysicalSpot(c.site))
            .isNotEmpty;
        if (remainingDistinct &&
            _activeNotificationIds.length < maxActiveNotifications) {
          _scheduleNextInCluster();
        }
      } else {
        _clearExitLockForSite(winner.site);
        await _saveSharedStateToDisk();
      }

      return newlyArrivedSaved;
    } finally {
      _isChecking = false;
    }
  }

  String _resolveCategoryLabel(AttractionModel site) {
    final raw = site.category.trim().isNotEmpty
        ? site.category.trim()
        : site.subtitleCategory.trim();
    if (raw.isEmpty) return 'Attraction';
    return raw[0].toUpperCase() + raw.substring(1);
  }

  Future<bool> _dispatchArrivalNotification({
    required AttractionModel site,
    required int roundedMeters,
  }) async {
    final notifId = site.id.hashCode & 0x7fffffff;

    if (!_activeNotificationIds.contains(notifId) &&
        _activeNotificationIds.length >= maxActiveNotifications) {
      return false;
    }

    final categoryLabel = _resolveCategoryLabel(site);
    final bodyText =
        "You're ${roundedMeters}m from ${site.name} - tap to see details";

    final actions = <NotificationActionButton>[
      NotificationActionButton(
        key: 'SEE_DETAILS',
        label: 'See details',
        color: brandGreen,
        actionType: ActionType.Default,
        autoDismissible: true,
      ),
      NotificationActionButton(
        key: 'ASK_GUIDE',
        label: 'Ask the guide',
        color: brandGreen,
        actionType: ActionType.Default,
        autoDismissible: true,
      ),
    ];

    try {
      await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: notifId,
          channelKey: channelKey,
          icon: appIconResource,
          color: brandGreen,
          summary: categoryLabel,
          title: 'Nearby ${categoryLabel.toLowerCase()} attraction',
          body: bodyText,
          notificationLayout: NotificationLayout.BigText,
          autoDismissible: true,
          locked: false,
          category: NotificationCategory.Navigation,
          payload: {
            'attractionId': site.id,
            'category': categoryLabel,
          },
        ),
        actionButtons: actions,
      );
      _trackActiveNotification(notifId);
      return true;
    } catch (error) {
      debugPrint(
        '[WayloraProximity] Notification dispatch failed: $error',
      );
      return false;
    }
  }

  void _trackActiveNotification(int notifId) {
    _activeNotificationIds.remove(notifId);
    _activeNotificationIds.add(notifId);
  }
}
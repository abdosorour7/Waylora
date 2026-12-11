import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:latlong2/latlong.dart';
import 'package:native_geofence/native_geofence.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/data/services/proximity_notification_service.dart';

const String _geofenceMetaBoxName = 'waylora_geofence_meta';

class _BgCandidate {
  final String id;
  final String name;
  final String category;
  final String imageUrl;
  final double latitude;
  final double longitude;
  final bool isInVisitList;
  final double distanceMeters;
  final int rank;

  const _BgCandidate({
    required this.id,
    required this.name,
    required this.category,
    required this.imageUrl,
    required this.latitude,
    required this.longitude,
    required this.isInVisitList,
    required this.distanceMeters,
    required this.rank,
  });
}

String _normalizeBgName(String raw) => raw
    .toLowerCase()
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
    .replaceAll(RegExp(r'[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]+'), ' ')
    .trim()
    .replaceFirst(RegExp(r'^the '), '');

bool _isSameBgPhysicalSite(
    double latA,
    double lngA,
    String nameA,
    double latB,
    double lngB,
    String nameB,
    ) {
  final dist = Geolocator.distanceBetween(latA, lngA, latB, lngB);
  if (dist <= 65.0) return true;
  if (dist <= 220.0) {
    final normA = _normalizeBgName(nameA);
    final normB = _normalizeBgName(nameB);
    if (normA.isNotEmpty &&
        normB.isNotEmpty &&
        (normA == normB || normA.contains(normB) || normB.contains(normA))) {
      return true;
    }
  }
  return false;
}

Future<Box<dynamic>> _openDynamicBox(String name) async {
  if (Hive.isBoxOpen(name)) {
    return Hive.box<dynamic>(name);
  }
  return Hive.openBox<dynamic>(name);
}

@pragma('vm:entry-point')
Future<void> onWayloraGeofenceTriggered(GeofenceCallbackParams params) async {
  WidgetsFlutterBinding.ensureInitialized();

  await AwesomeNotifications().initialize(
    ProximityNotificationService.appIconResource,
    [
      NotificationChannel(
        channelGroupKey: ProximityNotificationService.channelGroupKey,
        channelKey: ProximityNotificationService.channelKey,
        channelName: 'Nearby Attractions',
        channelDescription:
        'Alerts when you arrive near any Waylora attraction.',
        defaultColor: ProximityNotificationService.brandGreen,
        ledColor: ProximityNotificationService.brandGreen,
        importance: NotificationImportance.Max,
        defaultPrivacy: NotificationPrivacy.Public,
        playSound: true,
        enableVibration: true,
        channelShowBadge: true,
        criticalAlerts: true,
      ),
    ],
  );

  await Hive.initFlutter();

  if (params.event == GeofenceEvent.exit) {
    try {
      final stateBox = await _openDynamicBox(wayloraNotifStateBoxName);
      final notified =
          (stateBox.get('notified_ids') as List?)?.cast<String>().toSet() ??
              <String>{};
      var removedAny = false;
      for (final fence in params.geofences) {
        if (notified.remove(fence.id)) {
          removedAny = true;
        }
      }
      if (removedAny) {
        await stateBox.put('notified_ids', notified.toList());
      }
    } catch (e) {
      debugPrint('[WayloraGeofence] Exit state update error: $e');
    }
    return;
  }

  if (params.event == GeofenceEvent.dwell) {
    try {
      if (!Hive.isAdapterRegistered(AttractionModelAdapter().typeId)) {
        Hive.registerAdapter(AttractionModelAdapter());
      }
      final box = Hive.isBoxOpen(SpatialRepository.attractionsBoxName)
          ? Hive.box<AttractionModel>(SpatialRepository.attractionsBoxName)
          : await Hive.openBox<AttractionModel>(
        SpatialRepository.attractionsBoxName,
      );
      for (final activeFence in params.geofences) {
        final site = box.get(activeFence.id);
        if (site != null && site.isInVisitList && !site.isVisited) {
          await box.put(site.id, site.copyWith(isVisited: true));
        }
      }
    } catch (e) {
      debugPrint('[WayloraGeofence] Dwell Hive update skipped (locked): $e');
    }
    return;
  }

  if (params.event == GeofenceEvent.enter) {
    final allowed = await AwesomeNotifications().isNotificationAllowed();
    if (!allowed) return;

    final stateBox = await _openDynamicBox(wayloraNotifStateBoxName);
    final fgHeartbeatMs = stateBox.get('fg_heartbeat_ms') as int? ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    // Avoid duplicate notifications when foreground ProximityNotificationService
    // is actively monitoring the user.
    if ((nowMs - fgHeartbeatMs) < 15000) {
      return;
    }

    final notifiedIds =
        (stateBox.get('notified_ids') as List?)?.cast<String>().toSet() ??
            <String>{};
    final activeNotifIds =
        (stateBox.get('active_notif_ids') as List?)?.cast<int>().toList() ??
            <int>[];

    final allSites = <String, Map<String, dynamic>>{};
    try {
      final bgBox = await _openDynamicBox(
        SpatialRepository.backgroundCatalogBoxName,
      );
      for (final key in bgBox.keys) {
        final raw = bgBox.get(key);
        if (key is String && raw is Map) {
          allSites[key] = Map<String, dynamic>.from(raw);
        }
      }
    } catch (e) {
      debugPrint('[WayloraGeofence] BG catalog read error: $e');
    }

    if (allSites.isEmpty) {
      try {
        final metaBox = await _openDynamicBox(_geofenceMetaBoxName);
        for (final key in metaBox.keys) {
          final raw = metaBox.get(key);
          if (key is String && raw is Map) {
            allSites[key] = Map<String, dynamic>.from(raw);
          }
        }
      } catch (_) {}
    }

    if (allSites.isEmpty) return;

    double? anchorLat;
    double? anchorLng;
    double anchorRadius = WayloraGeofenceService.minNativeRadiusMeters;
    for (final fence in params.geofences) {
      final raw = allSites[fence.id];
      if (raw != null) {
        anchorLat = (raw['latitude'] as num?)?.toDouble();
        anchorLng = (raw['longitude'] as num?)?.toDouble();
        final r = (raw['radius'] as num?)?.toDouble() ??
            WayloraGeofenceService.minNativeRadiusMeters;
        anchorRadius = r < WayloraGeofenceService.minNativeRadiusMeters
            ? WayloraGeofenceService.minNativeRadiusMeters
            : r;
        if (anchorLat != null && anchorLng != null) break;
      }
    }

    Position? freshPos;
    try {
      final candidatePos = await Geolocator.getLastKnownPosition();
      if (candidatePos != null && anchorLat != null && anchorLng != null) {
        final distToTrigger = Geolocator.distanceBetween(
          candidatePos.latitude,
          candidatePos.longitude,
          anchorLat,
          anchorLng,
        );
        if (distToTrigger <= anchorRadius * 1.5) {
          freshPos = candidatePos;
        }
      }
    } catch (_) {}

    final refLat = freshPos?.latitude ?? anchorLat;
    final refLng = freshPos?.longitude ?? anchorLng;
    final hasFreshUserFix = freshPos != null;

    final triggeredIds = <String>{for (final f in params.geofences) f.id};
    final candidates = <_BgCandidate>[];

    for (final entry in allSites.entries) {
      final id = entry.key;
      if (notifiedIds.contains(id)) continue;

      final raw = entry.value;
      final lat = (raw['latitude'] as num?)?.toDouble();
      final lng = (raw['longitude'] as num?)?.toDouble();
      final rawRadius = (raw['radius'] as num?)?.toDouble() ??
          WayloraGeofenceService.minNativeRadiusMeters;
      final effectiveRadius =
      rawRadius < WayloraGeofenceService.minNativeRadiusMeters
          ? WayloraGeofenceService.minNativeRadiusMeters
          : rawRadius;

      double dist = 0.0;
      var inRange = triggeredIds.contains(id);

      if (refLat != null && refLng != null && lat != null && lng != null) {
        dist = Geolocator.distanceBetween(refLat, refLng, lat, lng);
        final maxAllowed = hasFreshUserFix
            ? effectiveRadius
            : (anchorRadius + effectiveRadius);
        if (dist <= maxAllowed) {
          inRange = true;
        }
      }

      if (!inRange || lat == null || lng == null) continue;

      final candidateName = (raw['name'] as String?) ?? 'Nearby Attraction';
      final alreadyNotifiedSamePlace = notifiedIds.any((prevId) {
        final prev = allSites[prevId];
        if (prev == null) return false;
        final prevLat = (prev['latitude'] as num?)?.toDouble();
        final prevLng = (prev['longitude'] as num?)?.toDouble();
        if (prevLat == null || prevLng == null) return false;
        return _isSameBgPhysicalSite(
          prevLat,
          prevLng,
          (prev['name'] as String?) ?? '',
          lat,
          lng,
          candidateName,
        );
      });
      if (alreadyNotifiedSamePlace) continue;

      candidates.add(
        _BgCandidate(
          id: id,
          name: candidateName,
          category: (raw['category'] as String?) ?? 'Attraction',
          imageUrl: (raw['imageUrl'] as String?) ?? '',
          latitude: lat,
          longitude: lng,
          isInVisitList: (raw['isInVisitList'] as bool?) ?? false,
          distanceMeters: dist,
          rank: (raw['rank'] as num?)?.toInt() ?? 999,
        ),
      );
    }

    if (candidates.isEmpty) return;

    candidates.sort((a, b) {
      if (a.isInVisitList != b.isInVisitList) {
        return a.isInVisitList ? -1 : 1;
      }
      final byDist = a.distanceMeters.compareTo(b.distanceMeters);
      if (byDist != 0) return byDist;
      return a.rank.compareTo(b.rank);
    });

    final distinctWinners = <_BgCandidate>[];
    for (final c in candidates) {
      final overlapsWinner = distinctWinners.any(
            (w) => _isSameBgPhysicalSite(
          w.latitude,
          w.longitude,
          w.name,
          c.latitude,
          c.longitude,
          c.name,
        ),
      );
      if (!overlapsWinner) {
        distinctWinners.add(c);
        if (distinctWinners.length >=
            ProximityNotificationService.maxActiveNotifications) {
          break;
        }
      }
    }

    final actions = <NotificationActionButton>[
      NotificationActionButton(
        key: 'SEE_DETAILS',
        label: 'See details',
        color: ProximityNotificationService.brandGreen,
        actionType: ActionType.Default,
        autoDismissible: true,
      ),
      NotificationActionButton(
        key: 'ASK_GUIDE',
        label: 'Ask the guide',
        color: ProximityNotificationService.brandGreen,
        actionType: ActionType.Default,
        autoDismissible: true,
      ),
    ];

    var postedAny = false;
    for (var i = 0; i < distinctWinners.length; i++) {
      if (i > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }

      final site = distinctWinners[i];
      final hasLocalImage = site.imageUrl.isNotEmpty &&
          !site.imageUrl.startsWith('http://') &&
          !site.imageUrl.startsWith('https://');
      final notifId = site.id.hashCode & 0x7fffffff;
      final categoryLabel = site.category.trim().isNotEmpty
          ? site.category.trim()
          : 'Attraction';
      final bodyText = hasFreshUserFix
          ? "You're ${site.distanceMeters.round()}m from ${site.name} - tap to see details"
          : "You're near ${site.name} - tap to see details";

      if (!activeNotifIds.contains(notifId) &&
          activeNotifIds.length >=
              ProximityNotificationService.maxActiveNotifications) {
        final oldestId = activeNotifIds.removeAt(0);
        await AwesomeNotifications().cancel(oldestId);
      }

      var sent = false;
      try {
        await AwesomeNotifications().createNotification(
          content: NotificationContent(
            id: notifId,
            channelKey: ProximityNotificationService.channelKey,
            icon: ProximityNotificationService.appIconResource,
            color: ProximityNotificationService.brandGreen,
            summary: categoryLabel,
            title: 'Nearby ${categoryLabel.toLowerCase()} attraction',
            body: bodyText,
            largeIcon: hasLocalImage ? site.imageUrl : null,
            roundedLargeIcon: true,
            notificationLayout: NotificationLayout.BigText,
            autoDismissible: true,
            category: NotificationCategory.Navigation,
            payload: {
              'attractionId': site.id,
              'category': categoryLabel,
            },
          ),
          actionButtons: actions,
        );
        sent = true;
      } catch (e) {
        debugPrint('[WayloraGeofence] Background post failed: $e');
      }

      if (sent) {
        postedAny = true;
        notifiedIds.add(site.id);
        activeNotifIds.remove(notifId);
        activeNotifIds.add(notifId);
      }
    }

    if (postedAny) {
      final writeBox = await _openDynamicBox(wayloraNotifStateBoxName);
      await writeBox.put('notified_ids', notifiedIds.toList());
      await writeBox.put('active_notif_ids', activeNotifIds);
      await writeBox.put(
        'last_dispatch_ms',
        DateTime.now().millisecondsSinceEpoch,
      );
    }
  }
}

class WayloraGeofenceService {
  WayloraGeofenceService({required SpatialRepository spatialRepository})
      : _spatialRepository = spatialRepository;

  static const int maxRegisteredRegions = 18;
  static const double windowShiftMeters = 2000.0;
  static const double minNativeRadiusMeters = 150.0;

  final SpatialRepository _spatialRepository;
  LatLng? _lastAnchorCenter;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    await NativeGeofenceManager.instance.initialize();
    _initialized = true;
  }

  Future<bool> ensureBackgroundPermission() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.whileInUse) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.always;
  }

  Future<void> refreshFromRepository() async {
    LatLng? anchor = _lastAnchorCenter;
    if (anchor == null) {
      try {
        final pos = await Geolocator.getLastKnownPosition();
        if (pos != null) {
          anchor = LatLng(pos.latitude, pos.longitude);
        }
      } catch (_) {}
    }
    if (anchor == null) {
      final all = _spatialRepository.getAllAttractions();
      if (all.isNotEmpty) {
        anchor = all.first.coordinates;
      }
    }
    if (anchor != null) {
      await syncGeofenceWindow(anchor, force: true);
    }
  }

  Future<void> syncGeofenceWindow(
      LatLng anchor, {
        bool force = false,
      }) async {
    await init();

    // Passive check only: never launch a background-permission Settings intent
    // automatically during startup or foreground GPS ticks.
    final permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.always) return;

    if (!force && _lastAnchorCenter != null) {
      final moved = Geolocator.distanceBetween(
        _lastAnchorCenter!.latitude,
        _lastAnchorCenter!.longitude,
        anchor.latitude,
        anchor.longitude,
      );
      if (moved < windowShiftMeters) return;
    }

    final all = _spatialRepository.getAllAttractions();
    if (all.isEmpty) return;

    int byDistance(AttractionModel a, AttractionModel b) {
      final da = Geolocator.distanceBetween(
        anchor.latitude,
        anchor.longitude,
        a.latitude,
        a.longitude,
      );
      final db = Geolocator.distanceBetween(
        anchor.latitude,
        anchor.longitude,
        b.latitude,
        b.longitude,
      );
      return da.compareTo(db);
    }

    final planned = all
        .where((a) => a.isInVisitList && !a.isVisited)
        .toList()
      ..sort(byDistance);

    final others = all
        .where((a) => !a.isInVisitList || a.isVisited)
        .toList()
      ..sort(byDistance);

    final selected = <AttractionModel>[
      ...planned,
      ...others,
    ].take(maxRegisteredRegions).toList(growable: false);

    final metaBox = await _openDynamicBox(_geofenceMetaBoxName);
    await metaBox.clear();
    for (var i = 0; i < selected.length; i++) {
      final site = selected[i];
      await metaBox.put(site.id, <String, dynamic>{
        'name': site.name,
        'category': site.category,
        'imageUrl': site.imageUrl,
        'latitude': site.latitude,
        'longitude': site.longitude,
        'radius': site.geofenceRadiusMeters,
        'isInVisitList': site.isInVisitList,
        'rank': i,
      });
    }

    await NativeGeofenceManager.instance.removeAllGeofences();

    var registeredCount = 0;
    for (final site in selected) {
      final effectiveRadius = site.geofenceRadiusMeters < minNativeRadiusMeters
          ? minNativeRadiusMeters
          : site.geofenceRadiusMeters;

      final region = Geofence(
        id: site.id,
        location: Location(
          latitude: site.latitude,
          longitude: site.longitude,
        ),
        radiusMeters: effectiveRadius,
        triggers: const {
          GeofenceEvent.enter,
          GeofenceEvent.dwell,
          GeofenceEvent.exit,
        },
        iosSettings: const IosGeofenceSettings(
          initialTrigger: false,
        ),
        androidSettings: const AndroidGeofenceSettings(
          initialTriggers: <GeofenceEvent>{},
          expiration: Duration(days: 7),
          loiteringDelay: Duration(seconds: 30),
        ),
      );

      try {
        await NativeGeofenceManager.instance.createGeofence(
          region,
          onWayloraGeofenceTriggered,
        );
        registeredCount++;
      } on NativeGeofenceException catch (e) {
        debugPrint('[WayloraGeofence] Failed to register ${site.name}: $e');
      }
    }

    _lastAnchorCenter = anchor;
    debugPrint(
      '[WayloraGeofence] Registered $registeredCount OS geofences around (${anchor.latitude}, ${anchor.longitude})',
    );
  }

  Future<void> clearAll() async {
    await init();
    await NativeGeofenceManager.instance.removeAllGeofences();
    _lastAnchorCenter = null;
  }
}
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:waylora/features/attraction_details/data/datasources/ticket_prices_local_datasource.dart';
import 'package:waylora/features/attraction_details/data/models/opening_hours.dart';
import 'package:waylora/features/attraction_details/data/models/place_details.dart';
import 'package:waylora/features/attraction_details/data/models/ticket_prices.dart';
import 'package:waylora/features/attraction_details/data/repositories/place_details_repository.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/presentation/map_routes.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';
import 'package:waylora/features/visit_list/presentation/feedback/app_snackbar.dart';
import 'package:waylora/features/visit_list/presentation/visit_list_routes.dart';

enum PlaceDetailsStatus { loading, loaded, unavailable, error }

/// State for the Attraction Details screen.
///
/// The basics come from the [AttractionModel] passed as the route argument;
/// opening hours load from [PlaceDetailsRepository]; the saved state comes
/// from the app-wide [VisitListController].
class AttractionDetailsController extends GetxController {
  AttractionDetailsController({
    AttractionModel? attraction,
    VisitListController? visitList,
    PlaceDetailsRepository? placeDetails,
    TicketPricesLocalDataSource? ticketPrices,
    DateTime Function()? clock,
  }) : _initialAttraction = attraction,
        _visitList = visitList ?? Get.find<VisitListController>(),
        _placeDetails = placeDetails ?? Get.find<PlaceDetailsRepository>(),
        _ticketPrices = ticketPrices ?? Get.find<TicketPricesLocalDataSource>(),
        _clock = clock ?? DateTime.now;

  final AttractionModel? _initialAttraction;
  final VisitListController _visitList;
  final PlaceDetailsRepository _placeDetails;
  final TicketPricesLocalDataSource _ticketPrices;
  final DateTime Function() _clock;

  /// The attraction on screen. `null` when the route was opened without a
  /// valid argument (for example after a hot restart on this route).
  AttractionModel? attraction;

  final RxBool isDescriptionExpanded = false.obs;
  final Rx<PlaceDetailsStatus> detailsStatus = PlaceDetailsStatus.loading.obs;
  final Rxn<PlaceDetails> details = Rxn<PlaceDetails>();

  /// Curated prices; `null` when the place is not in the list.
  final Rxn<TicketPrices> ticketPrices = Rxn<TicketPrices>();
  final RxBool isLoadingPrices = true.obs;

  /// Ticks every minute so "Closes in 20 min" stays true while on screen.
  late final Rx<DateTime> now = _clock().obs;
  Timer? _clockTimer;

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    attraction = _initialAttraction ??
        (args is AttractionDetailsArgs
            ? args.attraction
            : args is AttractionModel
            ? args
            : null);
    if (attraction != null) {
      loadDetails();
      _loadTicketPrices();
      _clockTimer = Timer.periodic(
        const Duration(minutes: 1),
            (_) => now.value = _clock(),
      );
    }
  }

  @override
  void onClose() {
    _clockTimer?.cancel();
    super.onClose();
  }

  Future<void> loadDetails() async {
    final place = attraction;
    if (place == null) return;

    detailsStatus.value = PlaceDetailsStatus.loading;
    try {
      final result = await _placeDetails.getDetails(place.id);
      if (isClosed) return;
      details.value = result;
      detailsStatus.value = result != null && result.hasOpeningHours
          ? PlaceDetailsStatus.loaded
          : PlaceDetailsStatus.unavailable;
    } catch (_) {
      if (isClosed) return;
      detailsStatus.value = PlaceDetailsStatus.error;
    }
  }

  Future<void> _loadTicketPrices() async {
    final place = attraction!;
    try {
      final prices = await _ticketPrices.find(id: place.id, name: place.name);
      if (!isClosed) ticketPrices.value = prices;
    } catch (_) {
      // Bundled data; if it fails to load the card shows "not available".
    } finally {
      if (!isClosed) isLoadingPrices.value = false;
    }
  }

  /// OSM's entry-fee flag, used when there are no curated prices.
  bool? get hasEntryFee => details.value?.hasEntryFee;

  Future<void> openPriceSource() async {
    final source = ticketPrices.value?.source;
    final uri = source == null ? null : Uri.tryParse(source);
    if (uri == null) return;
    await _launch(uri, failureMessage: 'Could not open the link'.tr);
  }

  /// Phone from the place details; `null` when not published.
  String? get phone => _nonEmpty(details.value?.phone);

  /// Website from the place details; `null` when not published.
  String? get website => _nonEmpty(details.value?.website);

  Future<void> callPhone() async {
    final number = phone;
    if (number == null) return;
    // Keep digits and a leading +; OSM numbers often contain spaces/dashes.
    final dialable = number.replaceAll(RegExp(r'[^0-9+]'), '');
    await _launch(
      Uri(scheme: 'tel', path: dialable),
      failureMessage: 'Calling is not available on this device'.tr,
    );
  }

  Future<void> openWebsite() async {
    final url = website;
    if (url == null) return;
    final uri = Uri.tryParse(url.contains('://') ? url : 'https://$url');
    if (uri == null) return;
    await _launch(uri, failureMessage: 'Could not open the link'.tr);
  }

  /// Weekly schedule when the hours were published in a format we read.
  OpeningHours? get openingHours => details.value?.openingHours;

  /// Live status from the real hours; `null` when they are unknown.
  OpeningStatus? get openingStatus => openingHours?.statusAt(now.value);

  /// Real hours win over the list endpoint's guess.
  bool get isOpenNow => openingStatus?.isOpen ?? attraction?.isOpenNow ?? false;

  /// Reactive: read it inside `Obx` to rebuild when the list changes.
  bool get isSaved {
    final place = attraction;
    return place != null && _visitList.isSaved(place.id);
  }

  void toggleDescription() => isDescriptionExpanded.toggle();

  void toggleSaved() {
    final place = attraction;
    if (place == null) return;
    HapticFeedback.selectionClick();

    if (_visitList.isSaved(place.id)) {
      final removed = _visitList.remove(place.id);
      if (removed == null) return;
      showAppSnackbar(
        'Removed from My List'.tr,
        actionLabel: 'Undo'.tr,
        onAction: () => _visitList.restore(removed),
      );
      return;
    }

    if (!_visitList.add(place)) {
      showAppSnackbar('Sign in to save places to your list'.tr);
      return;
    }
    showAppSnackbar(
      'Added to My List'.tr,
      actionLabel: 'View'.tr,
      onAction: VisitListRoutes.open,
    );
  }

  Future<void> copyAddress() async {
    final place = attraction;
    if (place == null) return;
    await Clipboard.setData(ClipboardData(text: place.address));
    showAppSnackbar('Address copied'.tr);
  }

  /// Opens the system share sheet with the place name, address and a maps
  /// link that works on any device.
  Future<void> shareAttraction() async {
    final place = attraction;
    if (place == null) return;
    HapticFeedback.selectionClick();
    try {
      await SharePlus.instance.share(
        ShareParams(text: shareText(place), subject: place.name),
      );
    } catch (_) {
      showAppSnackbar('Could not open sharing on this device'.tr);
    }
  }

  /// The message sent by [shareAttraction].
  static String shareText(AttractionModel place) {
    final mapLink = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${place.latitude},${place.longitude}',
    });
    return [
      place.name,
      if (place.address.trim().isNotEmpty) place.address.trim(),
      mapLink.toString(),
    ].join('\n');
  }

  /// Opens the in-app Map screen and calculates the route to [attraction].
  Future<void> openDirections() async {
    final place = attraction;
    if (place == null) return;
    MapRoutes.openWithDestination(place);
  }

  Future<void> _launch(Uri uri, {required String failureMessage}) async {
    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched) showAppSnackbar(failureMessage);
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';

/// State for the Attraction Details screen.
///
/// Phase 1: everything comes from the [AttractionModel] passed as the route
/// argument. Later phases add opening hours, ticket prices and the
/// visit-list toggle.
class AttractionDetailsController extends GetxController {
  AttractionDetailsController({AttractionModel? attraction})
    : _initialAttraction = attraction;

  final AttractionModel? _initialAttraction;

  /// The attraction on screen. `null` when the route was opened without a
  /// valid argument (for example after a hot restart on this route).
  AttractionModel? attraction;

  final RxBool isDescriptionExpanded = false.obs;

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    attraction = _initialAttraction ?? (args is AttractionModel ? args : null);
  }

  void toggleDescription() => isDescriptionExpanded.toggle();

  Future<void> copyAddress() async {
    final place = attraction;
    if (place == null) return;
    await Clipboard.setData(ClipboardData(text: place.address));
    _showMessage('Address copied'.tr);
  }

  /// Opens directions in an external maps app.
  ///
  /// TODO(member5): switch to the in-app Map screen once it exists.
  Future<void> openDirections() async {
    final place = attraction;
    if (place == null) return;

    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${place.latitude},${place.longitude}',
    });

    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched) {
      _showMessage('Could not open maps on this device'.tr);
    }
  }

  void _showMessage(String message) {
    Get.closeCurrentSnackbar();
    Get.rawSnackbar(
      message: message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: AttractionsColors.onSurface,
      // Sit above the sticky action bar instead of covering it.
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      borderRadius: 12,
      duration: const Duration(seconds: 2),
    );
  }
}

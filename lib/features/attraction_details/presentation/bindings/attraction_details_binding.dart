import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/data/datasources/mock_place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/datasources/opentripmap_place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/datasources/ticket_prices_local_datasource.dart';
import 'package:waylora/features/attraction_details/data/repositories/place_details_repository.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/attraction_details/presentation/controllers/attraction_details_controller.dart';
import 'package:waylora/features/attractions/core/constants/places_api_constants.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';

class AttractionDetailsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<PlaceDetailsRepository>()) {
      Get.put(
        PlaceDetailsRepository(
          remote: OpenTripMapPlaceDetailsDataSource(_dio()),
          mock: const MockPlaceDetailsDataSource(),
          hasRemote: PlacesApiConstants.hasApiKey,
        ),
        permanent: true,
      );
    }

    if (!Get.isRegistered<TicketPricesLocalDataSource>()) {
      Get.put(TicketPricesLocalDataSource(), permanent: true);
    }

    final args = Get.arguments;
    if (args is AttractionDetailsArgs) {
      Get.put<AttractionDetailsController>(
        AttractionDetailsController(attraction: args.attraction),
        tag: args.tag,
      );
    } else if (args is AttractionModel) {
      Get.put<AttractionDetailsController>(
        AttractionDetailsController(attraction: args),
      );
    } else {
      Get.lazyPut<AttractionDetailsController>(
            () => AttractionDetailsController(),
      );
    }
  }

  static Dio _dio() => Get.isRegistered<Dio>()
      ? Get.find<Dio>()
      : Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
}
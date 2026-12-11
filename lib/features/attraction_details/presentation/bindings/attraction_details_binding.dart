import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/data/datasources/mock_place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/datasources/opentripmap_place_details_datasource.dart';
import 'package:waylora/features/attraction_details/data/datasources/ticket_prices_local_datasource.dart';
import 'package:waylora/features/attraction_details/data/repositories/place_details_repository.dart';
import 'package:waylora/features/attraction_details/presentation/controllers/attraction_details_controller.dart';
import 'package:waylora/features/attractions/core/constants/places_api_constants.dart';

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

    Get.lazyPut<AttractionDetailsController>(
      () => AttractionDetailsController(),
    );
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
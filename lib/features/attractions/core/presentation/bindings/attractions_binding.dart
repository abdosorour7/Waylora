import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/datascources/mock_attractions_datasource.dart';
import 'package:waylora/features/attractions/core/data/datascources/places_remote_datasource.dart';
import 'package:waylora/features/attractions/core/data/datascources/weather_remote_datasource.dart';
import 'package:waylora/features/attractions/core/data/repositories/attractions_repository.dart';
import '../controllers/attractions_controller.dart';

class AttractionsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<Dio>(
          () => Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
        ),
      ),
      fenix: true,
    );

    Get.lazyPut<PlacesRemoteDataSource>(
          () => PlacesRemoteDataSource(Get.find<Dio>()),
      fenix: true,
    );

    Get.lazyPut<WeatherRemoteDataSource>(
          () => WeatherRemoteDataSource(Get.find<Dio>()),
      fenix: true,
    );

    Get.lazyPut<MockAttractionsDataSource>(
          () => MockAttractionsDataSource(),
      fenix: true,
    );

    Get.lazyPut<AttractionsRepository>(
          () => AttractionsRepository(
        remoteDataSource: Get.find<PlacesRemoteDataSource>(),
        mockDataSource: Get.find<MockAttractionsDataSource>(),
      ),
      fenix: true,
    );

    Get.lazyPut<AttractionsController>(
          () => AttractionsController(
        Get.find<AttractionsRepository>(),
        Get.find<WeatherRemoteDataSource>(),
      ),
    );
  }
}
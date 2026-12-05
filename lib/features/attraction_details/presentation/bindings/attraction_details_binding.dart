import 'package:get/get.dart';
import 'package:waylora/features/attraction_details/presentation/controllers/attraction_details_controller.dart';

class AttractionDetailsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AttractionDetailsController>(
      () => AttractionDetailsController(),
    );
  }
}

import 'package:get/get.dart';
import 'package:sri_murugan_chits/screens/collections/collection_controller.dart';
import 'package:sri_murugan_chits/screens/dashboard.dart/dashboard_controller.dart';
import 'package:sri_murugan_chits/screens/home/home_controller.dart';
import 'package:sri_murugan_chits/screens/emi_collection/emi_collection_controller.dart';
import 'package:sri_murugan_chits/screens/master/diwali_entrollment/diwali_enrollment_binding.dart';
import 'package:sri_murugan_chits/screens/master/emi_entroll/emi_enrollment_controller.dart';
import 'package:sri_murugan_chits/screens/dues/dues_controller.dart';

class DashboardBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DashboardController>(() => DashboardController(), fenix: true);
    Get.lazyPut<HomeController>(() => HomeController(), fenix: true);
    Get.lazyPut<EmiCollectionController>(
      () => EmiCollectionController(),
      fenix: true,
    );
    Get.lazyPut<CollectionController>(
      () => CollectionController(),
      fenix: true,
    );
    Get.lazyPut<EmiEnrollmentController>(
      () => EmiEnrollmentController(),
      fenix: true,
    );
    Get.lazyPut<DuesController>(() => DuesController(), fenix: true);

    // Diwali enrollment controller + its repositories
    DiwaliEnrollmentBinding().dependencies();
  }
}
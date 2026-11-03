
import 'package:get/get.dart';
import 'package:sri_murugan_chits/screens/collections/collection_controller.dart';

import 'package:sri_murugan_chits/screens/dashboard.dart/dashboard_controller.dart';
import 'package:sri_murugan_chits/screens/home/home_controller.dart';
import 'package:sri_murugan_chits/screens/emi_collection/emi_collection_controller.dart';
import 'package:sri_murugan_chits/screens/master/emi_entroll/emi_enrollment_controller.dart';
import 'package:sri_murugan_chits/screens/dues/dues_controller.dart';

class DashboardBinding extends Bindings {
  @override
  void dependencies() {
    // Dashboard Controller
    Get.lazyPut<DashboardController>(
      () => DashboardController(),
      fenix: true,
    );

    // Home Controller
    Get.lazyPut<HomeController>(
      () => HomeController(),
      fenix: true,
    );

    // EMI Collection Controller
    Get.lazyPut<EmiCollectionController>(
      () => EmiCollectionController(),
      fenix: true,
    );

        // EMI Enrollment Controller
    Get.lazyPut<CollectionController>(
      () => CollectionController(),
      fenix: true,
    );

    // EMI Enrollment Controller
    Get.lazyPut<EmiEnrollmentController>(
      () => EmiEnrollmentController(),
      fenix: true,
    );

    // Dues Controller
    Get.lazyPut<DuesController>(
      () => DuesController(),
      fenix: true,
    );
  }
}

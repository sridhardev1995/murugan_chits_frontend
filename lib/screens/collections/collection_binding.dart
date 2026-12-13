
import 'package:get/get.dart';

import 'package:sri_murugan_chits/screens/collections/collection_controller.dart';
import 'package:sri_murugan_chits/screens/master/diwali_entrollment/diwali_enrollment_controller.dart';

import 'package:sri_murugan_chits/services/api/api_servies.dart';
import 'package:sri_murugan_chits/services/repositary/customer/customer_repositary.dart';

import 'package:sri_murugan_chits/services/repositary/diwali_enrollment/diwali_enrollment_repositary.dart';
// import 'package:sri_murugan_chits/services/repositary/customer/customer_repository.dart';
import 'package:sri_murugan_chits/services/repositary/diwali_scheme/diwali_scheme_repo.dart';
// import 'package:sri_murugan_chits/services/repositary/diwali_scheme/diwali_scheme_repository.dart';

class CollectionBinding extends Bindings {
  @override
  void dependencies() {

    // Repositories
    Get.lazyPut<DiwaliEnrollmentRepository>(
      () => DiwaliEnrollmentRepository(
        Get.find<ApiService>(),
      ),
      fenix: true,
    );

    Get.lazyPut<CustomerRepository>(
      () => CustomerRepository(
        Get.find<ApiService>(),
      ),
      fenix: true,
    );

    Get.lazyPut<DiwaliSchemeRepository>(
      () => DiwaliSchemeRepository(
        Get.find<ApiService>(),
      ),
      fenix: true,
    );

    // Collection Controller
    Get.lazyPut<CollectionController>(
      () => CollectionController(),
      fenix: true,
    );

    // Diwali Enrollment Controller
    Get.lazyPut<DiwaliEnrollmentController>(
      () => DiwaliEnrollmentController(
        Get.find<DiwaliEnrollmentRepository>(),
        Get.find<CustomerRepository>(),
        Get.find<DiwaliSchemeRepository>(),
      ),
      fenix: true,
    );
  }
}

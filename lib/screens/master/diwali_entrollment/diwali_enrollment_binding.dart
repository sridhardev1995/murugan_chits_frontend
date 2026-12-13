import 'package:get/get.dart';
import 'package:sri_murugan_chits/services/api/api_servies.dart';
import 'package:sri_murugan_chits/services/repositary/customer/customer_repositary.dart';
import 'package:sri_murugan_chits/services/repositary/diwali_enrollment/diwali_enrollment_repositary.dart';
import 'package:sri_murugan_chits/services/repositary/diwali_scheme/diwali_scheme_repo.dart';

import 'diwali_enrollment_controller.dart';

class DiwaliEnrollmentBinding extends Bindings {
  @override
  void dependencies() {
    // Already registered (e.g. by DashboardBinding)? Do nothing.
    // This stops a second call from overwriting a live controller.
    if (Get.isRegistered<DiwaliEnrollmentController>()) return;

    final api = Get.isRegistered<ApiService>()
        ? Get.find<ApiService>()
        : Get.put(ApiService(), permanent: true);

    final customerRepo = Get.isRegistered<CustomerRepository>()
        ? Get.find<CustomerRepository>()
        : Get.put(CustomerRepository(api), permanent: true);

    final schemeRepo = Get.isRegistered<DiwaliSchemeRepository>()
        ? Get.find<DiwaliSchemeRepository>()
        : Get.put(DiwaliSchemeRepository(api), permanent: true);

    if (!Get.isRegistered<DiwaliEnrollmentRepository>()) {
      Get.lazyPut<DiwaliEnrollmentRepository>(
        () => DiwaliEnrollmentRepository(api),
        fenix: true,
      );
    }

    Get.lazyPut<DiwaliEnrollmentController>(
      () => DiwaliEnrollmentController(
        Get.find<DiwaliEnrollmentRepository>(),
        customerRepo,
        schemeRepo,
      ),
      fenix: true,
    );
  }
}
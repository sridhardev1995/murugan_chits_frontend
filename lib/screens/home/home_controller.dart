import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import 'package:sri_murugan_chits/models/dashboard/dashboard_model.dart';
import 'package:sri_murugan_chits/services/repositary/dashboard/dashboard_repository.dart';
import 'package:sri_murugan_chits/services/api/storage_service.dart';

class HomeController extends GetxController {
  final HomeRepository repository = HomeRepository();

  // ============================================================
  // STATE
  // ============================================================

  final Rxn<DashboardModel> dashboard = Rxn<DashboardModel>();

  final RxBool isLoading = false.obs;

  final RxString errorMessage = ''.obs;

  bool _isFetching = false;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void onInit() {
    super.onInit();

    _initializeDashboard();
  }

  // ============================================================
  // INITIALIZE DASHBOARD
  //
  // Token is checked ONCE here (secure storage reads are slow).
  // ============================================================

  Future<void> _initializeDashboard() async {
    try {
      final token = await StorageService.getToken();

      if (token == null || token.isEmpty) {
        if (kDebugMode) {
          debugPrint('🟡 [Dashboard] No token. Dashboard API skipped.');
        }
        return;
      }

      await fetchDashboard();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 [Dashboard] Initialization error: $e');
      }
    }
  }

  // ============================================================
  // FETCH DASHBOARD
  // ============================================================

  Future<void> fetchDashboard({
    bool showLoader = true,
  }) async {
    // Ignore duplicate calls while one is running.
    if (_isFetching) return;

    _isFetching = true;

    try {
      // Spinner only when there is nothing to show yet.
      if (showLoader && dashboard.value == null) {
        isLoading.value = true;
      }

      errorMessage.value = '';

      final sw = Stopwatch()..start();

      final result = await repository.getDashboardSummary();

      if (kDebugMode) {
        debugPrint('🟢 [Dashboard] api=${sw.elapsedMilliseconds}ms');
      }

      dashboard.value = result;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 [Dashboard] Fetch error: $e');
      }

      errorMessage.value = e.toString().replaceFirst('Exception: ', '');

      // Full error screen is shown when there is no data.
      // If old data is on screen, just show a small snackbar.
      if (dashboard.value != null && errorMessage.value.isNotEmpty) {
        Get.snackbar(
          'Dashboard',
          errorMessage.value,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      isLoading.value = false;
      _isFetching = false;
    }
  }

  // ============================================================
  // REFRESH (pull-to-refresh / tab re-open)
  // ============================================================

  Future<void> refreshDashboard() async {
    await fetchDashboard(showLoader: false);
  }

  // ============================================================
  // GETTERS
  // ============================================================

  DashboardModel? get data => dashboard.value;

  int get totalCustomers => data?.customers.total ?? 0;

  int get totalDiwaliChits => data?.diwali.totalChits ?? 0;

  double get diwaliTotalAmount => data?.diwali.totalAmount ?? 0;

  double get diwaliReceivedAmount => data?.diwali.receivedAmount ?? 0;

  double get diwaliPendingAmount => data?.diwali.pendingAmount ?? 0;

  double get emiTotalAmount => data?.emi.totalAmount ?? 0;

  double get emiCollectedAmount => data?.emi.collectedAmount ?? 0;

  double get emiPendingCollection => data?.emi.pendingCollection ?? 0;

  double get todayDiwaliCollection => data?.today.diwaliCollection ?? 0;

  double get todayEmiCollection => data?.today.emiCollection ?? 0;

  double get todayTotalCollection => data?.today.totalCollection ?? 0;

  double get todayDue => data?.due.todayDue ?? 0;

  double get overdueAmount => data?.due.overdueAmount ?? 0;

  int get pendingCustomers => data?.due.pendingCustomers ?? 0;
}
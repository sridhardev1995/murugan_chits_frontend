import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sri_murugan_chits/models/customers/customer_model.dart';
import 'package:sri_murugan_chits/models/emi_entroll/emi_installment_model.dart';
import 'package:sri_murugan_chits/models/emi_entroll/emi_payment_model.dart';
import 'package:sri_murugan_chits/models/emi_scheme/emi_scheme_model.dart';
import 'package:sri_murugan_chits/models/emi_entroll/emi_enrollment_model.dart';
import 'package:sri_murugan_chits/services/repositary/emi_entroll/emi_enrollment_repository.dart';
import 'package:sri_murugan_chits/utils/global/payment_receipt_widget.dart';

class EmiEnrollmentController extends GetxController {
  final bool autoLoad;
  EmiEnrollmentController({this.autoLoad = true});
  final EnrollmentRepository repository = EnrollmentRepository();

  // ============================================================
  // CREATE ENROLLMENT
  // ============================================================

  final Rxn<CustomerModel> selectedCustomer = Rxn<CustomerModel>();
  final Rxn<EmiSchemeModel> selectedScheme = Rxn<EmiSchemeModel>();

  final amountController = TextEditingController();
  final weeksController = TextEditingController();
  final commissionValueController = TextEditingController();
  final nomineeNameController = TextEditingController();

  final RxBool isNomineeSaving = false.obs;

  final RxString selectedCommissionType = 'percent'.obs;
  final Rx<DateTime> startDate = DateTime.now().obs;
  final RxBool isSaving = false.obs;

  // ============================================================
  // EMI ENROLLMENT LIST
  // ============================================================

  final RxList<EnrollmentModel> enrollments = <EnrollmentModel>[].obs;

  /// Search result list. Rebuilt only when enrollments / search text change,
  /// NOT on every widget build.
  final RxList<EnrollmentModel> filtered = <EnrollmentModel>[].obs;

  final RxBool isLoading = false.obs;
  final RxBool isLoadingMore = false.obs;

  // ============================================================
  // SEARCH
  // ============================================================

  final TextEditingController searchController = TextEditingController();
  final RxString searchText = ''.obs;

  /// true while the full list is being loaded for search
  final RxBool isSearching = false.obs;

  Timer? _debounce;

  /// true when every page of the current status filter is loaded
  bool _allPagesLoaded = false;

  /// While searching we ask the server for everything in ONE request
  /// (instead of page after page). If the server caps the limit,
  /// the page loop below continues automatically.
  static const int _searchLimit = 1000;

  // ============================================================
  // STATUS FILTER
  // ============================================================

  final RxString selectedStatus = 'Active'.obs;

  // ============================================================
  // PAGINATION
  // ============================================================

  int currentPage = 1;
  int totalPages = 1;
  int totalRecords = 0;
  final int pageLimit = 20;

  /// limit used by the current list (20 normally, bigger while searching)
  int _activeLimit = 20;

  /// Incremented on every refresh. Responses from older requests are
  /// ignored, so fast status changes can't show stale data.
  int _loadSeq = 0;

  // ============================================================
  // DETAIL
  // ============================================================

  final Rxn<EnrollmentModel> selectedEnrollment = Rxn<EnrollmentModel>();
  final RxBool isDetailLoading = false.obs;

  // ============================================================
  // EMI SCHEDULE
  // ============================================================

  final RxList<EmiInstallmentModel> installments = <EmiInstallmentModel>[].obs;
  final RxMap<String, dynamic> emiSummary = <String, dynamic>{}.obs;
  final RxMap<String, dynamic> emiPaymentSummary = <String, dynamic>{}.obs;
  final RxBool isScheduleLoading = false.obs;

  // ============================================================
  // PAYMENT
  // ============================================================

  final RxBool isPaymentLoading = false.obs;
  final RxList<EmiPaymentModel> paymentHistory = <EmiPaymentModel>[].obs;
  final RxDouble paymentTotal = 0.0.obs;
  final RxDouble cashTotal = 0.0.obs;
  final RxDouble upiTotal = 0.0.obs;

  final Rxn<EmiInstallmentModel> selectedInstallment =
      Rxn<EmiInstallmentModel>();

  // ============================================================
  // DEBUG LOG
  // ============================================================

  void _log(String msg) {
    if (kDebugMode) {
      debugPrint(msg);
    }
  }

  // ============================================================
  // INIT
  // ============================================================

  @override
  void onInit() {
    super.onInit();

    _activeLimit = pageLimit;

    ever(enrollments, (_) => _applyFilter());
    debounce(
      searchText,
      (_) => _applyFilter(),
      time: const Duration(milliseconds: 200),
    );

    // form-ku API call venaam
    if (autoLoad) {
      loadEnrollments();
    }
  }

  // ============================================================
  // FILTER (runs only when data or search text changes)
  // ============================================================

  void _applyFilter() {
    final query = searchText.value.trim().toLowerCase();

    if (query.isEmpty) {
      filtered.assignAll(enrollments);
      return;
    }

    filtered.assignAll(
      enrollments.where((item) {
        return (item.customerName?.toLowerCase().contains(query) ?? false) ||
            (item.customerPhone?.toLowerCase().contains(query) ?? false) ||
            (item.schemeName?.toLowerCase().contains(query) ?? false) ||
            (item.id?.toString().contains(query) ?? false) ||
            (item.nomineeName?.toLowerCase().contains(query) ?? false);
      }),
    );
  }

  /// Kept for existing screens that read this name.
  List<EnrollmentModel> get filteredEnrollments => filtered;

  // ============================================================
  // PICK CUSTOMER
  // ============================================================

  void pickCustomer(CustomerModel customer) {
    selectedCustomer.value = customer;
  }

  // ============================================================
  // PICK SCHEME
  // ============================================================

  void pickScheme(EmiSchemeModel scheme) {
    selectedScheme.value = scheme;

    weeksController.text = scheme.defaultWeeks.toString();

    commissionValueController.text = scheme.defaultCommissionValue.toString();

    selectedCommissionType.value = scheme.defaultCommissionType ?? 'percent';
  }

  // ============================================================
  // VALIDATION
  // ============================================================

  bool _validate() {
    if (selectedCustomer.value == null) {
      Get.snackbar(
        'Validation',
        'Please select a customer',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    if (selectedScheme.value == null) {
      Get.snackbar(
        'Validation',
        'Please select a scheme',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    final amount = double.tryParse(amountController.text.trim());

    if (amount == null || amount <= 0) {
      Get.snackbar(
        'Validation',
        'Enter a valid requested amount',
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    return true;
  }

  // ============================================================
  // CREATE ENROLLMENT
  // ============================================================

  Future<void> createEnrollment() async {
    if (isSaving.value) return;

    if (!_validate()) {
      return;
    }

    try {
      isSaving.value = true;

      final requestedAmount = double.parse(amountController.text.trim());

      final commissionValue =
          double.tryParse(commissionValueController.text.trim());

      final weeks = int.tryParse(weeksController.text.trim());

      final startDateStr = startDate.value.toIso8601String().split('T').first;

      final result = await repository.createEnrollment(
        customerId: selectedCustomer.value!.id,
        schemeId: selectedScheme.value!.id,
        requestedAmount: requestedAmount,
        nomineeName: nomineeNameController.text.trim(),
        commissionType: selectedCommissionType.value,
        commissionValue: commissionValue,
        weeks: weeks,
        startDate: startDateStr,
      );

      _log('🟢 [EMI createEnrollment] response=$result');

      // Close the form immediately; the list reloads in the background.
      Get.back();

      clearForm();

      Get.snackbar(
        'Success',
        'Customer enrolled successfully',
        snackPosition: SnackPosition.BOTTOM,
      );

      unawaited(_reloadAndSearch());
    } catch (e, st) {
      _log('🔴 [EMI createEnrollment] ERROR: $e\n$st');

      Get.snackbar(
        'Error',
        'Unable to create enrollment',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isSaving.value = false;
    }
  }

  // ============================================================
  // CLEAR FORM
  // ============================================================

  void clearForm() {
    selectedCustomer.value = null;
    selectedScheme.value = null;

    amountController.clear();
    weeksController.clear();
    commissionValueController.clear();

    selectedCommissionType.value = 'percent';
    startDate.value = DateTime.now();
    nomineeNameController.clear();
  }

  // ============================================================
  // LOAD ENROLLMENTS
  //
  // refresh = true  -> page 1 (replaces list)
  // refresh = false -> next page (appends)
  // silent  = true  -> don't show the full-screen loader
  // limit           -> page size for this refresh (search uses a big one)
  //
  // Returns true on success, false on failure / outdated response.
  // ============================================================

  Future<bool> loadEnrollments({
    bool refresh = true,
    bool silent = false,
    int? limit,
  }) async {
    final seq = refresh ? ++_loadSeq : _loadSeq;

    try {
      if (refresh) {
        if (!silent) isLoading.value = true;
        currentPage = 1;
        _allPagesLoaded = false;
        _activeLimit = limit ?? pageLimit;
      } else {
        isLoadingMore.value = true;
      }

      final sw = Stopwatch()..start();

      final result = await repository.getEnrollments(
        page: currentPage,
        limit: _activeLimit,
        customerId: '',
        schemeId: '',
        status: selectedStatus.value,
      );

      _log(
        '🔵 [EMI loadEnrollments] page=$currentPage '
        'limit=$_activeLimit status=${selectedStatus.value} '
        'api=${sw.elapsedMilliseconds}ms',
      );

      // A newer refresh started while we were waiting -> drop this result.
      if (seq != _loadSeq) return false;

      final rawEnrollments = result['enrollments'];

      List<EnrollmentModel> newItems = <EnrollmentModel>[];

      if (rawEnrollments is List<EnrollmentModel>) {
        newItems = rawEnrollments;
      } else if (rawEnrollments is List) {
        newItems = rawEnrollments.whereType<EnrollmentModel>().toList();
      }

      if (refresh) {
        enrollments.assignAll(newItems);
      } else {
        enrollments.addAll(newItems);
      }

      final pagination = result['pagination'];

      if (pagination is Map) {
        totalRecords = _toInt(pagination['total']) ?? enrollments.length;
        totalPages = _toInt(pagination['totalPages']) ?? 1;
        currentPage = _toInt(pagination['page']) ?? currentPage;

        // If the server capped our limit, follow the server's value so the
        // next pages line up correctly.
        final serverLimit = _toInt(pagination['limit']);
        if (serverLimit != null && serverLimit > 0) {
          _activeLimit = serverLimit;
        }
      } else {
        totalRecords = enrollments.length;
        totalPages = 1;
      }

      if (currentPage >= totalPages) {
        _allPagesLoaded = true;
      }

      return true;
    } catch (e, st) {
      _log('🔴 [EMI loadEnrollments] ERROR: $e\n$st');

      if (seq != _loadSeq) return false;

      // failed while loading more -> go back to previous page
      if (!refresh && currentPage > 1) {
        currentPage--;
      }

      if (refresh && !silent) {
        Get.snackbar(
          'Error',
          'Unable to load EMI enrollments',
          snackPosition: SnackPosition.BOTTOM,
        );
      }

      return false;
    } finally {
      if (seq == _loadSeq) {
        isLoading.value = false;
        isLoadingMore.value = false;
      }
    }
  }

  // ============================================================
  // RELOAD (page 1) + keep search working
  // ============================================================

  Future<void> _reloadAndSearch() async {
    if (_hasSearch) {
      await _loadAllForSearch(force: true);
    } else {
      await loadEnrollments(refresh: true);
    }
  }

  // ============================================================
  // LOAD MORE
  // ============================================================

  Future<void> loadMore() async {
    if (isLoading.value || isLoadingMore.value || isSearching.value) {
      return;
    }

    if (currentPage >= totalPages) {
      return;
    }

    currentPage++;

    await loadEnrollments(refresh: false);
  }

  // ============================================================
  // SEARCH
  // ============================================================

  bool get _hasSearch => searchText.value.trim().isNotEmpty;

  void onSearchChanged(String value) {
    searchText.value = value;

    _debounce?.cancel();

    if (value.trim().isEmpty) {
      return;
    }

    // Wait until the user stops typing, then make sure every record
    // of the current status is loaded so search covers all of them.
    _debounce = Timer(
      const Duration(milliseconds: 350),
      _loadAllForSearch,
    );
  }

  /// Loads every record for the current status (one request when the
  /// server allows it, otherwise page by page).
  Future<void> _loadAllForSearch({bool force = false}) async {
    if (isSearching.value) return;
    if (!force && _allPagesLoaded) return;

    // Wait for an in-progress load to finish
    while (isLoading.value || isLoadingMore.value) {
      await Future.delayed(const Duration(milliseconds: 100));
    }

    if (!force && _allPagesLoaded) return;

    try {
      isSearching.value = true;

      var ok = await loadEnrollments(
        refresh: true,
        silent: true,
        limit: _searchLimit,
      );

      // Only runs when the server capped the limit.
      while (ok && currentPage < totalPages) {
        currentPage++;
        ok = await loadEnrollments(refresh: false);
      }
    } finally {
      isSearching.value = false;
    }
  }

  // ============================================================
  // CLEAR SEARCH
  // ============================================================

  void clearSearch() {
    _debounce?.cancel();

    searchController.clear();

    searchText.value = '';

    _applyFilter();
  }

  // ============================================================
  // STATUS FILTER
  // ============================================================

  Future<void> changeStatus(String? status) async {
    final newStatus = status ?? '';

    if (newStatus == selectedStatus.value) return;

    selectedStatus.value = newStatus;

    // Remove the old status' rows so they are not shown under the new filter.
    enrollments.clear();

    await _reloadAndSearch();
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> refreshEnrollments() async {
    await _reloadAndSearch();
  }

  // ============================================================
  // LOAD SINGLE ENROLLMENT
  // ============================================================

  Future<EnrollmentModel?> loadEnrollmentDetail(
    int enrollmentId,
  ) async {
    try {
      isDetailLoading.value = true;

      final enrollment = await repository.getEnrollmentById(enrollmentId);

      selectedEnrollment.value = enrollment;

      return enrollment;
    } catch (e, st) {
      _log('🔴 [EMI detail] ERROR: $e\n$st');

      Get.snackbar(
        'Error',
        'Unable to load enrollment details',
        snackPosition: SnackPosition.BOTTOM,
      );

      return null;
    } finally {
      isDetailLoading.value = false;
    }
  }

  // ============================================================
  // CHANGE ENROLLMENT STATUS
  // ============================================================

  Future<bool> changeEnrollmentStatus({
    required int enrollmentId,
    required String status,
  }) async {
    try {
      await repository.changeStatus(
        id: enrollmentId,
        status: status,
      );

      // List reload and detail reload run together.
      await Future.wait([
        _reloadAndSearch(),
        if (selectedEnrollment.value?.id == enrollmentId)
          loadEnrollmentDetail(enrollmentId),
      ]);

      Get.snackbar(
        'Success',
        'Enrollment marked as $status',
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (e, st) {
      _log('🔴 [EMI status] ERROR: $e\n$st');

      Get.snackbar(
        'Error',
        'Unable to update enrollment status',
        snackPosition: SnackPosition.BOTTOM,
      );

      return false;
    }
  }

  // ============================================================
  // UPDATE NOMINEE
  // ============================================================

  Future<bool> updateNominee({
    required int enrollmentId,
    required String nomineeName,
  }) async {
    try {
      isNomineeSaving.value = true;

      await repository.updateNominee(
        id: enrollmentId,
        nomineeName: nomineeName,
      );

      // detail refresh
      final updated = await repository.getEnrollmentById(enrollmentId);
      selectedEnrollment.value = updated;

      // update the item in the list too
      final index = enrollments.indexWhere((e) => e.id == enrollmentId);
      if (index != -1) {
        enrollments[index] = updated;
        enrollments.refresh();
      }

      Get.snackbar(
        'Success',
        'Nominee name updated',
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (e, st) {
      _log('🔴 [EMI nominee] ERROR: $e\n$st');

      Get.snackbar(
        'Error',
        'Unable to update nominee name',
        snackPosition: SnackPosition.BOTTOM,
      );

      return false;
    } finally {
      isNomineeSaving.value = false;
    }
  }

  // ============================================================
  // LOAD EMI SCHEDULE
  // ============================================================

  Future<void> loadEnrollmentSchedule(
    int enrollmentId,
  ) async {
    try {
      isScheduleLoading.value = true;

      final result = await repository.getEnrollmentSchedule(enrollmentId);

      final schedule = result['schedule'];

      if (schedule is List<EmiInstallmentModel>) {
        installments.assignAll(schedule);
      } else if (schedule is List) {
        installments.assignAll(
          schedule.whereType<EmiInstallmentModel>().toList(),
        );
      } else {
        installments.clear();
      }

      final summary = result['summary'];

      if (summary is Map) {
        emiSummary.assignAll(Map<String, dynamic>.from(summary));
      } else {
        emiSummary.clear();
      }

      final paymentSummary = result['paymentSummary'];

      if (paymentSummary is Map) {
        emiPaymentSummary.assignAll(
          Map<String, dynamic>.from(paymentSummary),
        );
      } else {
        emiPaymentSummary.clear();
      }
    } catch (e, st) {
      _log('🔴 [EMI schedule] ERROR: $e\n$st');

      Get.snackbar(
        'Error',
        'Unable to load EMI schedule',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isScheduleLoading.value = false;
    }
  }

  // ============================================================
  // SELECT INSTALLMENT
  // ============================================================

  void selectInstallment(EmiInstallmentModel installment) {
    selectedInstallment.value = installment;
  }

  // ============================================================
  // REFRESH EVERYTHING AFTER A PAYMENT (parallel)
  // ============================================================

  Future<void> _reloadAfterPayment(EmiInstallmentModel installment) async {
    final enrollmentId = installment.enrollmentId;

    await Future.wait([
      loadPaymentHistory(installment.id!),
      if (enrollmentId != null) loadEnrollmentSchedule(enrollmentId),
      if (enrollmentId != null) loadEnrollmentDetail(enrollmentId),
    ]);
  }

  // ============================================================
  // COLLECT SINGLE EMI PAYMENT
  // ============================================================

  Future<bool> collectInstallment({
    required EmiInstallmentModel installment,
    required double amount,
    required String status,
    required String paymentMode,
    String? paidDate,
  }) async {
    try {
      if (installment.id == null) {
        throw Exception('Invalid EMI installment');
      }

      if (amount <= 0) {
        throw Exception('Enter a valid payment amount');
      }

      if (!['Cash', 'UPI'].contains(paymentMode)) {
        throw Exception('Payment mode must be Cash or UPI');
      }

      isPaymentLoading.value = true;

      // REAL payment moment (used on the receipt)
      final paymentMoment = DateTime.now();

      final actualPaymentDate =
          paidDate ?? paymentMoment.toIso8601String().split('T').first;

      final sw = Stopwatch()..start();

      final result = await repository.collectInstallment(
        installmentId: installment.id!,
        status: status,
        amount: amount,
        paymentMode: paymentMode,
        paidDate: actualPaymentDate,
      );

      _log('🟢 [EMI collect] pay api=${sw.elapsedMilliseconds}ms');

      final updated = result['installment'];

      if (updated is EmiInstallmentModel) {
        _updateInstallment(updated);
      }

      final receiptNumber = result['receiptNumber']?.toString() ??
          result['receipt_number']?.toString();

      final paidAmount =
          _toDouble(result['paidAmount'] ?? result['paid_amount']) ?? amount;

      // history + schedule + detail in parallel (was one after another)
      await _reloadAfterPayment(installment);

      _log('🟢 [EMI collect] reload done=${sw.elapsedMilliseconds}ms');

      final remainingBalance = _extractEnrollmentBalance();

      _showPaymentReceipt(
        receiptNumber: receiptNumber,
        customerName: _customerName(),
        customerCode: _customerCode(),
        schemeType: 'EMI',
        installmentLabel: 'Week ${installment.weekNo ?? '-'}',
        paidAmount: _formatAmount(paidAmount),
        paymentMode: paymentMode,
        paymentDate: _formatPaymentDate(actualPaymentDate),
        paymentDateTime: paymentMoment,
        remainingBalance: _formatAmount(remainingBalance),
        coveredWeeks: ['Week ${installment.weekNo ?? '-'}'],
      );

      return true;
    } catch (e, st) {
      _log('🔴 [EMI collect] ERROR: $e\n$st');

      _showPaymentError(e);

      return false;
    } finally {
      isPaymentLoading.value = false;
    }
  }

  // ============================================================
  // COLLECT SPLIT PAYMENT
  // ============================================================

  Future<bool> collectSplitPayment({
    required EmiInstallmentModel installment,
    required List<Map<String, dynamic>> payments,
    required String status,
    String? paidDate,
  }) async {
    try {
      if (installment.id == null) {
        throw Exception('Invalid EMI installment');
      }

      if (payments.isEmpty) {
        throw Exception('At least one payment is required');
      }

      for (final payment in payments) {
        final amount =
            double.tryParse(payment['amount']?.toString() ?? '0') ?? 0;

        final mode = payment['paymentMode']?.toString();

        if (amount <= 0) {
          throw Exception('Payment amount must be greater than zero');
        }

        if (!['Cash', 'UPI'].contains(mode)) {
          throw Exception('Payment mode must be Cash or UPI');
        }
      }

      isPaymentLoading.value = true;

      // REAL payment moment (used on the receipt)
      final paymentMoment = DateTime.now();

      final actualPaymentDate =
          paidDate ?? paymentMoment.toIso8601String().split('T').first;

      final result = await repository.collectSplitPayment(
        installmentId: installment.id!,
        status: status,
        payments: payments,
        paidDate: actualPaymentDate,
      );

      final updated = result['installment'];

      if (updated is EmiInstallmentModel) {
        _updateInstallment(updated);
      }

      final receiptNumber = result['receiptNumber']?.toString() ??
          result['receipt_number']?.toString();

      // Receipt must show what was collected NOW (not the installment's
      // total paid so far), so use the split total.
      final paidAmount = _calculatePaymentTotal(payments);

      final displayPaymentMode = _extractPaymentMode(payments);

      await _reloadAfterPayment(installment);

      final remainingBalance = _extractEnrollmentBalance();

      _showPaymentReceipt(
        receiptNumber: receiptNumber,
        customerName: _customerName(),
        customerCode: _customerCode(),
        schemeType: 'EMI',
        installmentLabel: 'Week ${installment.weekNo ?? '-'}',
        paidAmount: _formatAmount(paidAmount),
        paymentMode: displayPaymentMode,
        paymentBreakdown: _buildPaymentBreakdown(payments),
        paymentDate: _formatPaymentDate(actualPaymentDate),
        paymentDateTime: paymentMoment,
        remainingBalance: _formatAmount(remainingBalance),
        coveredWeeks: ['Week ${installment.weekNo ?? '-'}'],
      );

      return true;
    } catch (e, st) {
      _log('🔴 [EMI split payment] ERROR: $e\n$st');

      _showPaymentError(e);

      return false;
    } finally {
      isPaymentLoading.value = false;
    }
  }

  // ============================================================
  // BULK COLLECT MULTIPLE EMI INSTALLMENTS
  //
  // Multiple weeks
  // Same enrollment
  // One receipt number
  // ============================================================

  Future<bool> bulkCollectEmis({
    required int enrollmentId,
    required List<EmiInstallmentModel> selectedInstallments,
    required String paymentMode,
    String? paidDate,
  }) async {
    try {
      if (isPaymentLoading.value) return false;

      if (selectedInstallments.isEmpty) {
        throw Exception('Please select at least one EMI');
      }

      if (!['Cash', 'UPI'].contains(paymentMode)) {
        throw Exception('Payment mode must be Cash or UPI');
      }

      // Validate selected installments
      final installmentIds = <int>[];

      for (final item in selectedInstallments) {
        if (item.id == null) {
          throw Exception('Invalid installment selected');
        }

        if (item.enrollmentId != null && item.enrollmentId != enrollmentId) {
          throw Exception(
            'All selected installments must belong to the same enrollment',
          );
        }

        if (installmentIds.contains(item.id)) {
          throw Exception('Duplicate installment selected');
        }

        if (item.balance <= 0) {
          throw Exception(
            'Week ${item.weekNo ?? '-'} has no pending balance',
          );
        }

        installmentIds.add(item.id!);
      }

      isPaymentLoading.value = true;

      // REAL payment moment (used on the receipt)
      final paymentMoment = DateTime.now();

      final actualPaymentDate =
          paidDate ?? paymentMoment.toIso8601String().split('T').first;

      _log(
        '🔵 [EMI BULK] enrollmentId=$enrollmentId '
        'installmentIds=$installmentIds '
        'paymentMode=$paymentMode',
      );

      final sw = Stopwatch()..start();

      final result = await repository.bulkCollectEmis(
        enrollmentId: enrollmentId,
        installmentIds: installmentIds,
        paymentMode: paymentMode,
        paidDate: actualPaymentDate,
      );

      _log('🟢 [EMI BULK] API response=$result');

      final receiptNumber = result['receiptNumber']?.toString() ??
          result['receipt_number']?.toString();

      final expectedTotal = selectedInstallments.fold<double>(
        0,
        (sum, item) => sum + item.balance,
      );

      final paidAmount = _toDouble(
            result['paidAmount'] ??
                result['paid_amount'] ??
                result['totalAmount'] ??
                result['total_amount'],
          ) ??
          expectedTotal;

      // sorted by week number
      final sortedInstallments = [...selectedInstallments]
        ..sort((a, b) => (a.weekNo ?? 0).compareTo(b.weekNo ?? 0));

      final coveredWeeks = sortedInstallments
          .map((item) => 'Week ${item.weekNo ?? '-'}')
          .toList();

      final displayPaymentDate = _formatPaymentDate(actualPaymentDate);

      // Refresh schedule and enrollment detail.
      await Future.wait([
        loadEnrollmentSchedule(enrollmentId),
        loadEnrollmentDetail(enrollmentId),
      ]);

      // Refresh history for the first selected installment.
      // All bulk transactions share the same receipt number.
      if (installmentIds.isNotEmpty) {
        await loadPaymentHistory(installmentIds.first);
      }

      _log(
        '🟢 [EMI BULK] Refresh completed '
        'in ${sw.elapsedMilliseconds}ms',
      );

      final remainingBalance = _extractEnrollmentBalance();

      _showPaymentReceipt(
        receiptNumber: receiptNumber,
        customerName: _customerName(),
        customerCode: _customerCode(),
        schemeType: 'EMI',
        installmentLabel: coveredWeeks.join(', '),
        paidAmount: _formatAmount(paidAmount),
        paymentMode: paymentMode,
        paymentDate: displayPaymentDate,
        paymentDateTime: paymentMoment,
        remainingBalance: _formatAmount(remainingBalance),
        coveredWeeks: coveredWeeks,
      );

      return true;
    } catch (e, st) {
      _log('🔴 [EMI BULK] ERROR: $e\n$st');

      _showPaymentError(e);

      return false;
    } finally {
      isPaymentLoading.value = false;
    }
  }

  // ============================================================
  // UPDATE INSTALLMENT LOCALLY
  // ============================================================

  void _updateInstallment(EmiInstallmentModel updated) {
    final index = installments.indexWhere((item) => item.id == updated.id);

    if (index != -1) {
      installments[index] = updated;

      installments.refresh();
    }
  }

  // ============================================================
  // LOAD PAYMENT HISTORY
  // ============================================================

  Future<void> loadPaymentHistory(
    int installmentId,
  ) async {
    try {
      isPaymentLoading.value = true;

      final result = await repository.getPaymentHistory(installmentId);

      final history = result['history'];

      if (history is List) {
        paymentHistory.assignAll(
          history
              .map(
                (item) => EmiPaymentModel.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList(),
        );
      } else {
        paymentHistory.clear();
      }

      final summary = result['summary'];

      if (summary is Map) {
        paymentTotal.value = _toDouble(summary['totalPaid']) ?? 0;
        cashTotal.value = _toDouble(summary['cashTotal']) ?? 0;
        upiTotal.value = _toDouble(summary['upiTotal']) ?? 0;
      } else {
        paymentTotal.value = 0;
        cashTotal.value = 0;
        upiTotal.value = 0;
      }
    } catch (e, st) {
      _log('🔴 [EMI payment history] ERROR: $e\n$st');

      Get.snackbar(
        'Error',
        'Unable to load payment history',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isPaymentLoading.value = false;
    }
  }

  // ============================================================
  // REVERSE PAYMENT
  //
  // IMPORTANT:
  // paymentId = emi_payment_transactions.id
  // NOT installmentId.
  // ============================================================

  Future<bool> reversePayment({
    required int paymentId,
    required int installmentId,
    String? reason,
  }) async {
    try {
      isPaymentLoading.value = true;

      await repository.reversePayment(
        paymentId: paymentId,
        reason: reason ?? 'Payment reversed by admin',
      );

      EmiInstallmentModel? installment;

      for (final item in installments) {
        if (item.id == installmentId) {
          installment = item;
          break;
        }
      }

      final enrollmentId = installment?.enrollmentId;

      // history + schedule in parallel
      await Future.wait([
        loadPaymentHistory(installmentId),
        if (enrollmentId != null) loadEnrollmentSchedule(enrollmentId),
      ]);

      Get.snackbar(
        'Success',
        'Payment reversed successfully',
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (e, st) {
      _log('🔴 [EMI reverse payment] ERROR: $e\n$st');

      Get.snackbar(
        'Reverse Failed',
        e.toString(),
        snackPosition: SnackPosition.BOTTOM,
      );

      return false;
    } finally {
      isPaymentLoading.value = false;
    }
  }

  // ============================================================
  // PAYMENT RECEIPT
  //
  // schemeType       -> 'EMI' / 'Diwali' (real scheme name is NOT printed)
  // paymentDateTime  -> REAL date + time of the payment
  // paymentBreakdown -> per-mode amounts for split payments
  // ============================================================

  void _showPaymentReceipt({
    String? receiptNumber,
    String? customerName,
    String? customerCode,
    String? schemeType,
    String? installmentLabel,
    String? paidAmount,
    String? paymentMode,
    String? paymentDate,
    DateTime? paymentDateTime,
    String? remainingBalance,
    List<String>? coveredWeeks,
    Map<String, String>? paymentBreakdown,
  }) {
    // Close payment confirmation dialog
    if (Get.isDialogOpen ?? false) {
      Get.back();
    }

    Future.delayed(
      const Duration(milliseconds: 100),
      () {
        Get.dialog(
          Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            child: Stack(
              children: [
                SingleChildScrollView(
                  child: PaymentReceiptWidget(
                    receiptNumber: receiptNumber,
                    customerName: customerName,
                    customerCode: customerCode,
                    schemeType: schemeType ?? 'EMI',
                    installmentLabel: installmentLabel,
                    paidAmount: paidAmount,
                    paymentMode: paymentMode,
                    paymentBreakdown: paymentBreakdown,
                    paymentDate: paymentDate,
                    paymentDateTime: paymentDateTime,
                    remainingBalance: remainingBalance,
                    coveredWeeks: coveredWeeks,
                    phoneNumber: _customerPhone(),
                    companyName: 'Sri Murugan Chit',
                    logoAssetPath: 'assets/images/logo.png',
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: Material(
                    color: Colors.black,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        if (Get.isDialogOpen ?? false) {
                          Get.back();
                        }
                      },
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          Icons.close,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          barrierDismissible: false,
        );
      },
    );
  }

  // ============================================================
  // PAYMENT TOTAL
  // ============================================================

  double _calculatePaymentTotal(
    List<Map<String, dynamic>> payments,
  ) {
    double total = 0;

    for (final payment in payments) {
      total += _toDouble(
            payment['amount'] ??
                payment['amountPaid'] ??
                payment['amount_paid'],
          ) ??
          0;
    }

    return total;
  }

  // ============================================================
  // PAYMENT MODE
  // ============================================================

  String? _extractPaymentMode(
    List<Map<String, dynamic>> payments,
  ) {
    if (payments.isEmpty) {
      return null;
    }

    final modes = <String>{};

    for (final payment in payments) {
      final mode = payment['paymentMode'] ?? payment['payment_mode'];

      if (mode != null && mode.toString().trim().isNotEmpty) {
        modes.add(mode.toString());
      }
    }

    if (modes.isEmpty) {
      return null;
    }

    if (modes.length == 1) {
      return modes.first;
    }

    return modes.join(' + ');
  }

  // ============================================================
  // PAYMENT BREAKDOWN  ->  {"Cash": "₹400.00", "UPI": "₹600.00"}
  // ============================================================

  Map<String, String> _buildPaymentBreakdown(
    List<Map<String, dynamic>> payments,
  ) {
    final totals = <String, double>{};

    for (final payment in payments) {
      final mode =
          (payment['paymentMode'] ?? payment['payment_mode'])?.toString();

      if (mode == null || mode.trim().isEmpty) continue;

      totals[mode] = (totals[mode] ?? 0) +
          (_toDouble(
                payment['amount'] ??
                    payment['amountPaid'] ??
                    payment['amount_paid'],
              ) ??
              0);
    }

    return {
      for (final entry in totals.entries) entry.key: _formatAmount(entry.value),
    };
  }

  // ============================================================
  // CUSTOMER NAME / CODE / PHONE
  // ============================================================

  String? _customerName() {
    return selectedEnrollment.value?.customerName;
  }

  // EMI enrollment model currently exposes customerId.
  // We use that as the receipt customer reference.
  String? _customerCode() {
    final customerId = selectedEnrollment.value?.customerId;

    if (customerId == null) {
      return null;
    }

    return customerId.toString();
  }

  /// Customer phone in international format (91XXXXXXXXXX) so the receipt
  /// opens the customer's WhatsApp chat directly. Null when not available.
  String? _customerPhone() {
    final raw = selectedEnrollment.value?.customerPhone;

    if (raw == null) return null;

    final value = raw.trim().replaceAll(RegExp(r'[^0-9+]'), '');

    if (value.isEmpty) return null;

    if (value.startsWith('+91')) return value.substring(1);
    if (value.startsWith('91') && value.length == 12) return value;
    if (value.length == 10) return '91$value';

    return value.replaceFirst('+', '');
  }

  // ============================================================
  // REMAINING ENROLLMENT BALANCE
  // ============================================================

  double _extractEnrollmentBalance() {
    final directBalance = _toDouble(emiSummary['balance']);
    if (directBalance != null) {
      return directBalance;
    }

    final remainingBalance = _toDouble(emiSummary['remainingBalance']);
    if (remainingBalance != null) {
      return remainingBalance;
    }

    final remainingBalanceSnake = _toDouble(emiSummary['remaining_balance']);
    if (remainingBalanceSnake != null) {
      return remainingBalanceSnake;
    }

    final pendingAmount = _toDouble(emiSummary['pendingAmount']);
    if (pendingAmount != null) {
      return pendingAmount;
    }

    final pendingAmountSnake = _toDouble(emiSummary['pending_amount']);
    if (pendingAmountSnake != null) {
      return pendingAmountSnake;
    }

    // Fallback: sum remaining balance of schedule
    if (installments.isNotEmpty) {
      return installments.fold<double>(
        0,
        (sum, item) => sum + item.balance,
      );
    }

    return 0;
  }

  // ============================================================
  // FORMAT HELPERS
  // ============================================================

  String _formatAmount(double amount) {
    return '₹${amount.toStringAsFixed(2)}';
  }

  String _formatPaymentDate(String date) {
    try {
      final parsed = DateTime.parse(date);

      final day = parsed.day.toString().padLeft(2, '0');
      final month = parsed.month.toString().padLeft(2, '0');

      return '$day-$month-${parsed.year}';
    } catch (_) {
      return date;
    }
  }

  // ============================================================
  // PAYMENT ERROR
  // ============================================================

  void _showPaymentError(dynamic error) {
    String message = error.toString();

    if (message.startsWith('Exception: ')) {
      message = message.substring('Exception: '.length);
    }

    Get.snackbar(
      'Payment Failed',
      message,
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  // ============================================================
  // CLEAR PAYMENT DATA
  // ============================================================

  void clearPaymentData() {
    paymentHistory.clear();

    paymentTotal.value = 0;
    cashTotal.value = 0;
    upiTotal.value = 0;

    selectedInstallment.value = null;
  }

  // ============================================================
  // NUMBER HELPERS
  // ============================================================

  int? _toInt(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value.toString());
  }

  double? _toDouble(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is double) {
      return value;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString());
  }

  // ============================================================
  // CLOSE
  // ============================================================

  @override
  void onClose() {
    _debounce?.cancel();

    amountController.dispose();
    weeksController.dispose();
    commissionValueController.dispose();
    searchController.dispose();
    nomineeNameController.dispose();
    super.onClose();
  }
}
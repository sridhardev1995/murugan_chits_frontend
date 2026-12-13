import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:sri_murugan_chits/models/customers/customer_model.dart';
import 'package:sri_murugan_chits/models/diwali_enrollment/diwali_enrollment_model.dart';
import 'package:sri_murugan_chits/models/diwali_scheme.dart/diwali_scheme_model.dart';

import 'package:sri_murugan_chits/services/repositary/customer/customer_repositary.dart';
import 'package:sri_murugan_chits/services/repositary/diwali_enrollment/diwali_enrollment_repositary.dart';
import 'package:sri_murugan_chits/services/repositary/diwali_scheme/diwali_scheme_repo.dart';
import 'package:sri_murugan_chits/utils/global/payment_receipt_widget.dart';

class DiwaliEnrollmentController extends GetxController {
  final DiwaliEnrollmentRepository _repository;
  final CustomerRepository _customerRepository;
  final DiwaliSchemeRepository _schemeRepository;

  DiwaliEnrollmentController(
    this._repository,
    this._customerRepository,
    this._schemeRepository,
  );

  // ============================================================
  // DEBUG LOG HELPER
  // ============================================================

  void _log(String msg) {
    if (kDebugMode) {
      debugPrint(msg);
    }
  }

  // ============================================================
  // LIST STATE
  // ============================================================

  final enrollments = <DiwaliEnrollmentModel>[].obs;

  final isLoading = false.obs;
  final isDeletingEnrollment = false.obs;

  // Kept for compatibility. The list now loads every page at once.
  final page = 1.obs;
  final totalPages = 1.obs;

  /// Backend allows a maximum of 100 per page.
  static const int _limit = 100;

  final scrollController = ScrollController();

  final isUpdatingEnrollmentChits = false.obs;

  /// Incremented for every list request. Responses of older requests
  /// are ignored so a slow old search can never overwrite a newer one.
  int _requestId = 0;

  // ============================================================
  // SEARCH
  // ============================================================

  final searchController = TextEditingController();
  final hasSearchText = false.obs;

  /// The search text used by the last list request (for empty state UI)
  final activeSearch = ''.obs;

  String _lastSearchText = '';

  Timer? _debounce;

  // ============================================================
  // FILTER
  // ============================================================

  final selectedStatus = ''.obs;

  // ============================================================
  // CREATE ENROLLMENT
  // ============================================================

  final isSaving = false.obs;

  final selectedCustomer = Rxn<CustomerModel>();
  final selectedScheme = Rxn<DiwaliSchemeModel>();

  // ============================================================
  // DETAIL
  // ============================================================

  final isDetailLoading = false.obs;

  final currentEnrollment = Rxn<DiwaliEnrollmentModel>();

  final weeks = <DiwaliEnrollmentWeekModel>[].obs;

  final summary = Rxn<EnrollmentSummary>();

  // ============================================================
  // PAYMENT
  // ============================================================

  final isPaying = false.obs;
  final isBulkPaying = false.obs;

  // ============================================================
  // MODIFY CHITS
  // ============================================================

  final isModifyingChits = false.obs;

  // ============================================================
  // PAYMENT HISTORY
  // ============================================================

  final paymentHistory = <Map<String, dynamic>>[].obs;

  final isPaymentHistoryLoading = false.obs;

  // ============================================================
  // REVERT PAYMENT
  // ============================================================

  final isRevertingPayment = false.obs;
  final isRevertingPaymentGroup = false.obs;

  // ============================================================
  // ADJUSTMENT LOGS
  // ============================================================

  final adjustmentLogs = <AdjustmentLogModel>[].obs;

  final isAdjustmentLogsLoading = false.obs;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void onInit() {
    super.onInit();

    _log('⚪ [onInit] controller initialised');

    fetchEnrollments(reset: true);

    searchController.addListener(_onSearchChanged);
  }

  // ============================================================
  // CLOSE
  // ============================================================

  @override
  void onClose() {
    _log('⚪ [onClose] controller disposed');

    _debounce?.cancel();

    scrollController.dispose();

    searchController.removeListener(_onSearchChanged);
    searchController.dispose();

    super.onClose();
  }

  // ============================================================
  // SEARCH
  // ============================================================

  void _onSearchChanged() {
    final text = searchController.text.trim();

    hasSearchText.value = text.isNotEmpty;

    // TextEditingController notifies on cursor / selection changes too.
    // Ignore those - only react when the text really changed.
    if (text == _lastSearchText) {
      return;
    }

    _log('⌨️ [search] text="$text"');

    _debounce?.cancel();

    _debounce = Timer(
      const Duration(milliseconds: 400),
      _runSearch,
    );
  }

  void _runSearch() {
    final text = searchController.text.trim();

    if (text == _lastSearchText) {
      return;
    }

    _lastSearchText = text;

    fetchEnrollments(reset: true);
  }

  /// Search immediately (keyboard "search" button)
  void searchNow() {
    _debounce?.cancel();

    _runSearch();
  }

  void clearSearch() {
    _log('⌨️ [clearSearch]');

    _debounce?.cancel();

    searchController.clear();

    hasSearchText.value = false;

    _runSearch();
  }

  // ============================================================
  // STATUS FILTER
  // ============================================================

  void changeStatus(String status) {
    _log('🎛️ [changeStatus] "$status"');

    if (selectedStatus.value == status) {
      return;
    }

    selectedStatus.value = status;

    _debounce?.cancel();
    _lastSearchText = searchController.text.trim();

    fetchEnrollments(reset: true);
  }

  // ============================================================
  // SORT
  //
  // 1. Highest chits first, lowest last
  // 2. Same chits -> customer name A-Z
  // 3. Same name  -> newest enrollment first
  // ============================================================

  int _compareEnrollments(
    DiwaliEnrollmentModel a,
    DiwaliEnrollmentModel b,
  ) {
    final byChits = b.currentChits.compareTo(a.currentChits);

    if (byChits != 0) {
      return byChits;
    }

    final byName = a.customerName.toLowerCase().compareTo(
          b.customerName.toLowerCase(),
        );

    if (byName != 0) {
      return byName;
    }

    return b.id.compareTo(a.id);
  }

  // ============================================================
  // FETCH ENROLLMENTS
  //
  // Loads ALL pages, removes duplicates, then sorts the complete
  // list so the order is always correct on the frontend.
  // ============================================================

  Future<void> fetchEnrollments({
    bool reset = true,
  }) async {
    final requestId = ++_requestId;

    final search = searchController.text.trim();
    final status = selectedStatus.value;

    _log(
      '🔵 [fetchEnrollments] '
      'id=$requestId '
      'search="$search" '
      'status="$status"',
    );

    isLoading.value = true;

    try {
      final byId = <int, DiwaliEnrollmentModel>{};

      int currentPage = 1;
      int pages = 1;

      do {
        final result = await _repository.getEnrollments(
          page: currentPage,
          limit: _limit,
          search: search,
          status: status,
        );

        // A newer request was started - ignore this old response
        if (requestId != _requestId) {
          _log('⚪ [fetchEnrollments] id=$requestId ignored (stale)');
          return;
        }

        final fetched = result['enrollments'] as List<DiwaliEnrollmentModel>;

        final pagination =
            result['pagination'] as Map<String, dynamic>? ?? {};

        pages = _toInt(pagination['totalPages'], fallback: 1);

        for (final item in fetched) {
          byId[item.id] = item;
        }

        _log(
          '🟢 [fetchEnrollments] '
          'page=$currentPage/$pages '
          'fetched=${fetched.length}',
        );

        currentPage++;
      } while (currentPage <= pages);

      final sorted = byId.values.toList()..sort(_compareEnrollments);

      page.value = 1;
      totalPages.value = 1;

      enrollments.assignAll(sorted);

      activeSearch.value = search;

      _log('🟢 [fetchEnrollments] list total=${enrollments.length}');
    } catch (e, st) {
      _log('🔴 [fetchEnrollments] ERROR: $e\n$st');

      if (requestId == _requestId) {
        _showError(e);
      }
    } finally {
      // Only the latest request controls the loading flag
      if (requestId == _requestId) {
        isLoading.value = false;
      }
    }
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> refreshEnrollments() async {
    _log('🔵 [refreshEnrollments]');

    _debounce?.cancel();
    _lastSearchText = searchController.text.trim();

    await fetchEnrollments(reset: true);
  }

  // ============================================================
  // CUSTOMER SEARCH
  // ============================================================

  Future<List<CustomerModel>> searchCustomers(
    String query,
  ) async {
    _log('🔵 [searchCustomers] query="$query"');

    try {
      final result = await _customerRepository.getCustomers(
        page: 1,
        limit: 20,
        search: query.trim(),
        status: 'Active',
      );

      final list = result['customers'] as List<CustomerModel>;

      _log('🟢 [searchCustomers] count=${list.length}');

      return list;
    } catch (e, st) {
      _log('🔴 [searchCustomers] ERROR: $e\n$st');

      _showError(e);

      return [];
    }
  }

  // ============================================================
  // SCHEME SEARCH
  // ============================================================

  Future<List<DiwaliSchemeModel>> searchActiveSchemes() async {
    _log('🔵 [searchActiveSchemes]');

    try {
      final result = await _schemeRepository.getSchemes(
        page: 1,
        limit: 50,
        status: 'Active',
      );

      final list = result['schemes'] as List<DiwaliSchemeModel>;

      _log('🟢 [searchActiveSchemes] count=${list.length}');

      return list;
    } catch (e, st) {
      _log('🔴 [searchActiveSchemes] ERROR: $e\n$st');

      _showError(e);

      return [];
    }
  }

  // ============================================================
  // PICK CUSTOMER
  // ============================================================

  void pickCustomer(CustomerModel customer) {
    _log('⚪ [pickCustomer] id=${customer.id}');

    selectedCustomer.value = customer;
  }

  // ============================================================
  // PICK SCHEME
  // ============================================================

  void pickScheme(DiwaliSchemeModel scheme) {
    _log('⚪ [pickScheme] id=${scheme.id}');

    selectedScheme.value = scheme;
  }

  // ============================================================
  // CLEAR FORM
  // ============================================================

  void clearFormSelections() {
    _log('⚪ [clearFormSelections]');

    selectedCustomer.value = null;
    selectedScheme.value = null;
  }

  // ============================================================
  // CREATE ENROLLMENT
  // ============================================================

  Future<Map<String, dynamic>?> createEnrollment(
    int chits,
  ) async {
    final customer = selectedCustomer.value;

    final scheme = selectedScheme.value;

    _log(
      '🔵 [createEnrollment] '
      'customer=${customer?.id} '
      'scheme=${scheme?.id} '
      'chits=$chits',
    );

    if (customer == null) {
      _showError(Exception('Please select a customer'));

      return null;
    }

    if (scheme == null) {
      _showError(Exception('Please select a scheme'));

      return null;
    }

    if (chits <= 0) {
      _showError(Exception('Enter a valid number of chits'));

      return null;
    }

    isSaving.value = true;

    try {
      final result = await _repository.createEnrollment(
        customerId: customer.id,
        schemeId: scheme.id,
        chits: chits,
      );

      _log('🟢 [createEnrollment] result=$result');

      clearFormSelections();

      await fetchEnrollments(reset: true);

      return result;
    } catch (e, st) {
      _log('🔴 [createEnrollment] ERROR: $e\n$st');

      _showError(e);

      return null;
    } finally {
      isSaving.value = false;
    }
  }

  // ============================================================
  // LOAD DETAIL
  // ============================================================

  Future<void> loadEnrollmentDetail(
    int id,
  ) async {
    _log('🔵 [loadEnrollmentDetail] id=$id');

    isDetailLoading.value = true;

    try {
      final result = await _repository.getEnrollmentDetail(id);

      _log('🟢 [loadEnrollmentDetail] keys=${result.keys}');

      currentEnrollment.value = result['enrollment'] as DiwaliEnrollmentModel;

      weeks.assignAll(
        result['weeks'] as List<DiwaliEnrollmentWeekModel>,
      );

      summary.value = result['summary'] as EnrollmentSummary;

      _log(
        '🟢 [loadEnrollmentDetail] '
        'weeks=${weeks.length} '
        'totalPaid=${summary.value?.totalPaid} '
        'totalDue=${summary.value?.totalDue} '
        'balance=${summary.value?.balance}',
      );

      await loadPaymentHistory(id);

      await loadAdjustmentLogs(id);
    } catch (e, st) {
      _log('🔴 [loadEnrollmentDetail] ERROR: $e\n$st');

      _showError(e);
    } finally {
      isDetailLoading.value = false;
    }
  }

  // ============================================================
  // SINGLE WEEK PAYMENT
  // ============================================================

  Future<bool> payWeek({
    required int enrollmentId,
    required int weekNumber,
    required List<Map<String, dynamic>> payments,
    String? paymentDate,
  }) async {
    _log(
      '🔵 [payWeek] '
      'enrollmentId=$enrollmentId '
      'week=$weekNumber '
      'payments=$payments '
      'date=$paymentDate',
    );

    if (payments.isEmpty) {
      _showError(
        Exception('Please enter at least one payment amount'),
      );

      return false;
    }

    isPaying.value = true;

    try {
      // REAL payment moment (used on the receipt)
      final paymentMoment = DateTime.now();

      // 1. SAVE PAYMENT
      final result = await _repository.payWeek(
        enrollmentId: enrollmentId,
        weekNumber: weekNumber,
        payments: payments,
        paymentDate: paymentDate,
      );

      _log('🟢 [payWeek] result=$result');

      final updatedWeek = result['week'] as DiwaliEnrollmentWeekModel;

      final index = weeks.indexWhere(
        (w) => w.weekNumber == weekNumber,
      );

      if (index != -1) {
        weeks[index] = updatedWeek;
      }

      // 2. CAPTURE RECEIPT DETAILS
      final receiptNumber = result['receiptNumber']?.toString() ??
          result['receipt_number']?.toString();

      // Receipt shows what was collected NOW
      final paidAmount = _calculatePaymentTotal(payments);

      final paymentMode = _extractPaymentMode(payments);

      final paymentBreakdown = _buildPaymentBreakdown(payments);

      _log(
        '🧾 [payWeek] '
        'receipt=$receiptNumber '
        'paid=$paidAmount '
        'mode=$paymentMode',
      );

      // 3. REFRESH ENROLLMENT
      await loadEnrollmentDetail(enrollmentId);

      // 4. GET ACTUAL REMAINING BALANCE
      final latestSummary = summary.value;

      final remainingBalance = latestSummary?.balance ?? 0;

      _log(
        '💰 [payWeek] '
        'latestTotalPaid=${latestSummary?.totalPaid} '
        'latestTotalDue=${latestSummary?.totalDue} '
        'remainingBalance=$remainingBalance',
      );

      // 5. STOP PAYMENT LOADING
      isPaying.value = false;

      // 6. SHOW RECEIPT
      _showPaymentReceipt(
        receiptNumber: receiptNumber,
        customerName: _customerName(),
        customerCode: _customerCode(),
        installmentLabel: 'Week $weekNumber',
        paidAmount: _formatAmount(paidAmount),
        paymentMode: paymentMode,
        paymentBreakdown: paymentBreakdown,
        paymentDate: paymentDate ?? _formatDate(paymentMoment),
        paymentDateTime: paymentMoment,
        remainingBalance: _formatAmount(remainingBalance),
        coveredWeeks: ['Week $weekNumber'],
      );

      return true;
    } catch (e, st) {
      _log('🔴 [payWeek] ERROR: $e\n$st');

      _showError(e);

      return false;
    } finally {
      isPaying.value = false;
    }
  }

  // ============================================================
  // DELETE ENROLLMENT
  // ============================================================

  Future<bool> deleteEnrollment(int enrollmentId) async {
    isDeletingEnrollment.value = true;

    try {
      final message = await _repository.deleteEnrollment(enrollmentId);

      _log('🟢 [deleteEnrollment] $message');

      // Clear detail state so stale data is never shown
      currentEnrollment.value = null;
      summary.value = null;
      weeks.clear();
      paymentHistory.clear();
      adjustmentLogs.clear();

      enrollments.removeWhere((e) => e.id == enrollmentId);

      await fetchEnrollments(reset: true);

      Get.snackbar(
        'Deleted',
        message,
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (e, st) {
      _log('🔴 [deleteEnrollment] ERROR: $e\n$st');

      _showError(e);

      return false;
    } finally {
      isDeletingEnrollment.value = false;
    }
  }

  // ============================================================
  // BULK PAYMENT
  // ============================================================

  Future<bool> bulkPayEnrollment({
    required int enrollmentId,
    required double totalAmount,
    String? paymentMode,
    String? paymentDate,
  }) async {
    _log(
      '🔵 [bulkPay] '
      'enrollmentId=$enrollmentId '
      'amount=$totalAmount '
      'mode=$paymentMode '
      'date=$paymentDate',
    );

    if (totalAmount <= 0) {
      _showError(Exception('Enter a valid payment amount'));

      return false;
    }

    isBulkPaying.value = true;

    try {
      // REAL payment moment (used on the receipt)
      final paymentMoment = DateTime.now();

      // 1. SAVE BULK PAYMENT
      final result = await _repository.bulkPay(
        enrollmentId: enrollmentId,
        totalAmount: totalAmount,
        paymentMode: paymentMode,
        paymentDate: paymentDate,
      );

      _log('🟢 [bulkPay] result=$result');

      // 2. CAPTURE RECEIPT DATA
      final receiptNumber = result['receiptNumber']?.toString() ??
          result['receipt_number']?.toString();

      final applied = _toDouble(
        result['appliedAmount'] ?? result['applied_amount'] ?? 0,
      );

      _log('🧾 [bulkPay] receipt=$receiptNumber applied=$applied');

      // 3. REFRESH ENROLLMENT
      await loadEnrollmentDetail(enrollmentId);

      // 4. GET LATEST BALANCE
      final latestSummary = summary.value;

      final remainingBalance = latestSummary?.balance ?? 0;

      _log(
        '💰 [bulkPay] '
        'latestTotalPaid=${latestSummary?.totalPaid} '
        'latestTotalDue=${latestSummary?.totalDue} '
        'remainingBalance=$remainingBalance',
      );

      // 5. FIND COVERED WEEKS
      final coveredWeeks = _extractCoveredWeeksFromHistory(receiptNumber);

      _log('📅 [bulkPay] coveredWeeks=$coveredWeeks');

      final paidTotal = applied > 0 ? applied : totalAmount;

      // 6. STOP LOADING
      isBulkPaying.value = false;

      // 7. SHOW RECEIPT
      _showPaymentReceipt(
        receiptNumber: receiptNumber,
        customerName: _customerName(),
        customerCode: _customerCode(),
        installmentLabel: coveredWeeks.length == 1
            ? coveredWeeks.first
            : 'Advance / Bulk Payment',
        paidAmount: _formatAmount(paidTotal),
        paymentMode: paymentMode,
        paymentDate: paymentDate ?? _formatDate(paymentMoment),
        paymentDateTime: paymentMoment,
        remainingBalance: _formatAmount(remainingBalance),
        coveredWeeks: coveredWeeks.isEmpty ? null : coveredWeeks,
      );

      return true;
    } catch (e, st) {
      _log('🔴 [bulkPay] ERROR: $e\n$st');

      _showError(e);

      return false;
    } finally {
      isBulkPaying.value = false;
    }
  }

  // ============================================================
  // PAYMENT RECEIPT
  //
  // The receipt always shows "Diwali" as the scheme (the real
  // scheme name is never printed).
  //
  // closePaymentDialog = true  -> a payment entry dialog is open,
  //                               close it first (after payment).
  // closePaymentDialog = false -> just open the receipt
  //                               (used for old receipts).
  // ============================================================

  void _showPaymentReceipt({
    String? receiptNumber,
    String? customerName,
    String? customerCode,
    String? installmentLabel,
    String? paidAmount,
    String? paymentMode,
    Map<String, String>? paymentBreakdown,
    String? paymentDate,
    DateTime? paymentDateTime,
    String? remainingBalance,
    List<String>? coveredWeeks,
    bool closePaymentDialog = true,
  }) {
    _log(
      '🧾 [receipt] '
      'receiptNumber=$receiptNumber '
      'paidAmount=$paidAmount '
      'remainingBalance=$remainingBalance '
      'coveredWeeks=$coveredWeeks',
    );

    void openReceipt() {
      if (isClosed) return;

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
                  schemeType: 'Diwali',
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
                      // Close only the receipt dialog.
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
    }

    // Old receipt: no payment dialog to close.
    if (!closePaymentDialog) {
      openReceipt();
      return;
    }

    // Payment entry dialog is opened using showDialog().
    // Close that route before opening the receipt.
    final navigator = Get.key.currentState;

    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    } else {
      _log('⚠️ No payment dialog route found to close');
      return;
    }

    // Wait until the payment dialog is fully dismissed.
    Future.delayed(const Duration(milliseconds: 250), openReceipt);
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
        payment['amount'] ?? payment['amountPaid'] ?? payment['amount_paid'],
      );
    }

    return total;
  }

  // ============================================================
  // PAYMENT MODE
  //
  // The Diwali pay dialog sends {'amount': .., 'mode': 'Cash'},
  // so 'mode' must be read too (this was why the mode was
  // missing on the receipt).
  // ============================================================

  String? _modeOf(Map<String, dynamic> payment) {
    final mode =
        payment['mode'] ?? payment['paymentMode'] ?? payment['payment_mode'];

    final text = mode?.toString().trim();

    if (text == null || text.isEmpty || text == 'null') {
      return null;
    }

    return text;
  }

  String? _extractPaymentMode(
    List<Map<String, dynamic>> payments,
  ) {
    if (payments.isEmpty) {
      return null;
    }

    final modes = <String>[];

    for (final payment in payments) {
      final mode = _modeOf(payment);

      if (mode != null && !modes.contains(mode)) {
        modes.add(mode);
      }
    }

    if (modes.isEmpty) {
      return null;
    }

    return modes.join(' + ');
  }

  // ============================================================
  // PAYMENT BREAKDOWN -> {"Cash": "₹400.00", "UPI": "₹600.00"}
  // ============================================================

  Map<String, String> _buildPaymentBreakdown(
    List<Map<String, dynamic>> payments,
  ) {
    final totals = <String, double>{};

    for (final payment in payments) {
      final mode = _modeOf(payment);

      if (mode == null) continue;

      totals[mode] = (totals[mode] ?? 0) +
          _toDouble(
            payment['amount'] ??
                payment['amountPaid'] ??
                payment['amount_paid'],
          );
    }

    return {
      for (final entry in totals.entries) entry.key: _formatAmount(entry.value),
    };
  }

  // ============================================================
  // REMAINING BALANCE
  // (kept for compatibility - overall balance comes from summary)
  // ============================================================

  double _extractRemainingBalance(
    Map<String, dynamic> result,
    DiwaliEnrollmentWeekModel updatedWeek,
  ) {
    final direct = result['remainingBalance'] ?? result['remaining_balance'];

    if (direct != null) {
      return _toDouble(direct);
    }

    final weekBalance = _readDynamicProperty(
      updatedWeek,
      const [
        'remainingBalance',
        'remaining_balance',
      ],
    );

    if (weekBalance != null) {
      return _toDouble(weekBalance);
    }

    return 0;
  }

  // ============================================================
  // COVERED WEEKS FROM RESULT
  // ============================================================

  List<String> _extractCoveredWeeks(
    Map<String, dynamic> result,
  ) {
    final dynamic raw = result['coveredWeeks'] ??
        result['covered_weeks'] ??
        result['weeksCovered'] ??
        result['weeks_covered'];

    if (raw is! List) {
      return [];
    }

    return raw.map<String>((item) {
      if (item is Map) {
        final week = item['weekNumber'] ?? item['week_number'] ?? item['week'];

        if (week != null) {
          return 'Week $week';
        }

        return item.toString();
      }

      final value = item.toString();

      return value.startsWith('Week') ? value : 'Week $value';
    }).toList();
  }

  // ============================================================
  // COVERED WEEKS FROM PAYMENT HISTORY (Active rows only)
  // ============================================================

  List<String> _extractCoveredWeeksFromHistory(
    String? receiptNumber,
  ) {
    if (receiptNumber == null || receiptNumber.trim().isEmpty) {
      return [];
    }

    final weekNumbers = <int>{};

    for (final payment in paymentHistory) {
      final paymentReceipt =
          payment['receipt_number'] ?? payment['receiptNumber'];

      if (paymentReceipt?.toString() != receiptNumber) {
        continue;
      }

      final status = payment['status']?.toString() ?? 'Active';

      if (status != 'Active') {
        continue;
      }

      final rawWeek =
          payment['week_number'] ?? payment['weekNumber'] ?? payment['week'];

      final week = _toInt(rawWeek);

      if (week > 0) {
        weekNumbers.add(week);
      }
    }

    final sortedWeeks = weekNumbers.toList()..sort();

    return sortedWeeks.map((week) => 'Week $week').toList();
  }

  // ============================================================
  // CUSTOMER NAME
  // ============================================================

  String? _customerName() {
    final enrollment = currentEnrollment.value;

    if (enrollment == null) {
      return null;
    }

    final dynamic value = _readDynamicProperty(
      enrollment,
      const [
        'customerName',
        'customer_name',
        'name',
      ],
    );

    return value?.toString();
  }

  // ============================================================
  // CUSTOMER CODE
  // ============================================================

  String? _customerCode() {
    final enrollment = currentEnrollment.value;

    if (enrollment == null) {
      return null;
    }

    final dynamic value = _readDynamicProperty(
      enrollment,
      const [
        'customerCode',
        'customer_code',
        'code',
      ],
    );

    return value?.toString();
  }

  // ============================================================
  // CUSTOMER PHONE
  //
  // International format (91XXXXXXXXXX) so the receipt's
  // "Send on WhatsApp" opens the customer's chat directly.
  // ============================================================

  String? _customerPhone() {
    final raw = currentEnrollment.value?.customerPhone;

    if (raw == null) {
      return null;
    }

    final value = raw.trim().replaceAll(RegExp(r'[^0-9+]'), '');

    if (value.isEmpty) {
      return null;
    }

    if (value.startsWith('+91')) return value.substring(1);
    if (value.startsWith('91') && value.length == 12) return value;
    if (value.length == 10) return '91$value';

    return value.replaceFirst('+', '');
  }

  // ============================================================
  // SCHEME NAME
  // (kept for compatibility - NOT printed on the receipt)
  // ============================================================

  String? _schemeName() {
    final enrollment = currentEnrollment.value;

    if (enrollment == null) {
      return null;
    }

    final dynamic value = _readDynamicProperty(
      enrollment,
      const [
        'schemeName',
        'scheme_name',
      ],
    );

    return value?.toString();
  }

  // ============================================================
  // SAFE DYNAMIC PROPERTY
  // ============================================================

  dynamic _readDynamicProperty(
    dynamic object,
    List<String> names,
  ) {
    if (object == null) {
      return null;
    }

    for (final name in names) {
      try {
        if (object is Map) {
          if (object.containsKey(name)) {
            return object[name];
          }
        }

        if (name == 'customerName') {
          try {
            return object.customerName;
          } catch (_) {}
        }

        if (name == 'customer_name') {
          try {
            return object.customer_name;
          } catch (_) {}
        }

        if (name == 'customerCode') {
          try {
            return object.customerCode;
          } catch (_) {}
        }

        if (name == 'customer_code') {
          try {
            return object.customer_code;
          } catch (_) {}
        }

        if (name == 'schemeName') {
          try {
            return object.schemeName;
          } catch (_) {}
        }

        if (name == 'scheme_name') {
          try {
            return object.scheme_name;
          } catch (_) {}
        }

        if (name == 'remainingBalance') {
          try {
            return object.remainingBalance;
          } catch (_) {}
        }

        if (name == 'remaining_balance') {
          try {
            return object.remaining_balance;
          } catch (_) {}
        }

        if (name == 'balance') {
          try {
            return object.balance;
          } catch (_) {}
        }

        if (name == 'totalDue') {
          try {
            return object.totalDue;
          } catch (_) {}
        }

        if (name == 'total_due') {
          try {
            return object.total_due;
          } catch (_) {}
        }

        if (name == 'dueAmount') {
          try {
            return object.dueAmount;
          } catch (_) {}
        }

        if (name == 'due_amount') {
          try {
            return object.due_amount;
          } catch (_) {}
        }
      } catch (_) {
        // Ignore unavailable optional property.
      }
    }

    return null;
  }

  // ============================================================
  // FORMAT AMOUNT
  // ============================================================

  String _formatAmount(double amount) {
    return '₹${amount.toStringAsFixed(2)}';
  }

  // ============================================================
  // FORMAT DATE
  // ============================================================

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');

    final month = date.month.toString().padLeft(2, '0');

    return '$day-$month-${date.year}';
  }

  // ============================================================
  // PAYMENT HISTORY
  // ============================================================

  Future<void> loadPaymentHistory(
    int enrollmentId,
  ) async {
    _log('🔵 [paymentHistory] enrollmentId=$enrollmentId');

    isPaymentHistoryLoading.value = true;

    try {
      final result = await _repository.getPaymentHistory(enrollmentId);

      _log('🟢 [paymentHistory] count=${result.length}');

      paymentHistory.assignAll(result);
    } catch (e, st) {
      _log('🔴 [paymentHistory] ERROR: $e\n$st');

      _showError(e);
    } finally {
      isPaymentHistoryLoading.value = false;
    }
  }

  // ============================================================
  // VIEW OLD PAYMENT RECEIPT
  //
  // Combines ALL Active rows of the same receipt number:
  // all weeks, total amount, Cash / UPI breakdown, real time.
  // ============================================================

  void viewPaymentReceipt(Map<String, dynamic> payment) {
    final receiptNumber =
        (payment['receipt_number'] ?? payment['receiptNumber'])?.toString();

    if (receiptNumber == null ||
        receiptNumber.trim().isEmpty ||
        receiptNumber == 'null') {
      Get.snackbar(
        'Receipt Not Available',
        'Receipt number is not available for this payment.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final matchingPayments = paymentHistory.where((item) {
      final itemReceipt =
          (item['receipt_number'] ?? item['receiptNumber'])?.toString();

      final active = (item['status']?.toString() ?? 'Active') == 'Active';

      return itemReceipt == receiptNumber && active;
    }).toList();

    final rows = matchingPayments.isEmpty
        ? <Map<String, dynamic>>[payment]
        : matchingPayments;

    final totalAmount = rows.fold<double>(
      0,
      (sum, item) => sum + _toDouble(item['amount']),
    );

    // Modes + breakdown
    final modeTotals = <String, double>{};

    for (final item in rows) {
      final rawMode = item['payment_mode'] ?? item['paymentMode'];
      final mode = rawMode?.toString().trim();

      if (mode != null && mode.isNotEmpty && mode != 'null') {
        modeTotals[mode] =
            (modeTotals[mode] ?? 0) + _toDouble(item['amount']);
      }
    }

    final paymentMode = modeTotals.isEmpty ? '-' : modeTotals.keys.join(' + ');

    final coveredWeeks = _extractCoveredWeeksFromHistory(receiptNumber);

    final rawWeek =
        payment['week_number'] ?? payment['weekNumber'] ?? payment['week'];

    final installmentLabel = coveredWeeks.length > 1
        ? 'Advance / Bulk Payment'
        : coveredWeeks.length == 1
            ? coveredWeeks.first
            : rawWeek != null
                ? 'Week $rawWeek'
                : 'Payment';

    // REAL time: created_at first, then payment_date
    final rawTime = (rows.first['created_at'] ??
            rows.first['createdAt'] ??
            rows.first['payment_date'] ??
            rows.first['paymentDate'])
        ?.toString();

    final hasTime = rawTime != null && rawTime.isNotEmpty && rawTime != 'null';

    final historicalBalance =
        payment['remaining_balance'] ?? payment['remainingBalance'];

    _showPaymentReceipt(
      receiptNumber: receiptNumber,
      customerName: _customerName(),
      customerCode: _customerCode(),
      installmentLabel: installmentLabel,
      paidAmount: _formatAmount(totalAmount),
      paymentMode: paymentMode,
      paymentBreakdown: {
        for (final e in modeTotals.entries) e.key: _formatAmount(e.value),
      },
      paymentDate: hasTime ? rawTime : '-',
      paymentDateTime: hasTime ? DateTime.tryParse(rawTime) : null,
      remainingBalance: historicalBalance == null
          ? '-'
          : _formatAmount(_toDouble(historicalBalance)),
      coveredWeeks: coveredWeeks.length > 1 ? coveredWeeks : null,
      closePaymentDialog: false,
    );
  }

  // ============================================================
  // REVERT SINGLE PAYMENT
  // ============================================================

  Future<bool> revertPayment({
    required int enrollmentId,
    required int transactionId,
    String? reason,
  }) async {
    _log(
      '🔵 [revertPayment] '
      'enrollmentId=$enrollmentId '
      'txnId=$transactionId '
      'reason=$reason',
    );

    isRevertingPayment.value = true;

    try {
      final result = await _repository.revertPayment(
        transactionId: transactionId,
        reason: reason,
      );

      _log('🟢 [revertPayment] result=$result');

      await loadEnrollmentDetail(enrollmentId);

      final amount = _toDouble(
        result['reversedAmount'] ?? result['reversed_amount'],
      );

      Get.snackbar(
        'Payment Reverted',
        '₹${amount.toStringAsFixed(0)} payment reverted',
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (e, st) {
      _log('🔴 [revertPayment] ERROR: $e\n$st');

      _showError(e);

      return false;
    } finally {
      isRevertingPayment.value = false;
    }
  }

  // ============================================================
  // REVERT PAYMENT GROUP
  // ============================================================

  Future<bool> revertPaymentGroup({
    required int enrollmentId,
    required String paymentGroupId,
    String? reason,
  }) async {
    _log(
      '🔵 [revertGroup] '
      'enrollmentId=$enrollmentId '
      'groupId=$paymentGroupId '
      'reason=$reason',
    );

    isRevertingPaymentGroup.value = true;

    try {
      final result = await _repository.revertPaymentGroup(
        paymentGroupId: paymentGroupId,
        reason: reason,
      );

      _log('🟢 [revertGroup] result=$result');

      await loadEnrollmentDetail(enrollmentId);

      final amount = _toDouble(
        result['totalReversed'] ?? result['total_reversed'],
      );

      final count = _toInt(
        result['transactionCount'] ?? result['transaction_count'],
      );

      Get.snackbar(
        'Payment Group Reverted',
        '$count payment(s) reverted • ₹${amount.toStringAsFixed(0)}',
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (e, st) {
      _log('🔴 [revertGroup] ERROR: $e\n$st');

      _showError(e);

      return false;
    } finally {
      isRevertingPaymentGroup.value = false;
    }
  }

  // ============================================================
  // UPDATE ENROLLMENT CHITS
  // ============================================================

  Future<bool> updateEnrollmentChits({
    required int enrollmentId,
    required int chits,
  }) async {
    if (chits <= 0) {
      _showError(Exception('Enter a valid chit count'));
      return false;
    }

    isUpdatingEnrollmentChits.value = true;

    try {
      final result = await _repository.updateEnrollmentChits(
        enrollmentId: enrollmentId,
        chits: chits,
      );

      _log('Enrollment chits updated: $result');

      // Refresh enrollment details, weekly schedule and summary.
      await loadEnrollmentDetail(enrollmentId);

      // Refresh the enrollment list (re-sorted by chits).
      await fetchEnrollments(reset: true);

      Get.snackbar(
        'Success',
        'Enrollment chits updated to $chits',
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (e, st) {
      _log('Update enrollment chits error: $e\n$st');
      _showError(e);
      return false;
    } finally {
      isUpdatingEnrollmentChits.value = false;
    }
  }

  // ============================================================
  // MODIFY CHITS
  // ============================================================

  Future<bool> modifyChits({
    required int enrollmentId,
    required int fromWeekNumber,
    required int newChits,
  }) async {
    _log(
      '🔵 [modifyChits] '
      'enrollmentId=$enrollmentId '
      'fromWeek=$fromWeekNumber '
      'newChits=$newChits',
    );

    if (fromWeekNumber <= 0) {
      _showError(Exception('Enter a valid week number'));

      return false;
    }

    if (newChits <= 0) {
      _showError(Exception('Enter a valid chit count'));

      return false;
    }

    isModifyingChits.value = true;

    try {
      final result = await _repository.modifyChits(
        enrollmentId: enrollmentId,
        fromWeekNumber: fromWeekNumber,
        newChits: newChits,
      );

      _log('🟢 [modifyChits] result=$result');

      final updatedWeeks =
          result['weeks'] as List<DiwaliEnrollmentWeekModel>?;

      if (updatedWeeks != null) {
        weeks.assignAll(updatedWeeks);
      }

      await loadEnrollmentDetail(enrollmentId);

      // current_chits changed, so refresh the sorted list too.
      await fetchEnrollments(reset: true);

      return true;
    } catch (e, st) {
      _log('🔴 [modifyChits] ERROR: $e\n$st');

      _showError(e);

      return false;
    } finally {
      isModifyingChits.value = false;
    }
  }

  // ============================================================
  // ADJUSTMENT LOGS
  // ============================================================

  Future<void> loadAdjustmentLogs(
    int enrollmentId,
  ) async {
    _log('🔵 [adjustmentLogs] enrollmentId=$enrollmentId');

    isAdjustmentLogsLoading.value = true;

    try {
      final result = await _repository.getAdjustmentLogs(enrollmentId);

      _log('🟢 [adjustmentLogs] count=${result.length}');

      adjustmentLogs.assignAll(result);
    } catch (e, st) {
      _log('🔴 [adjustmentLogs] ERROR: $e\n$st');

      _showError(e);
    } finally {
      isAdjustmentLogsLoading.value = false;
    }
  }

  // ============================================================
  // ERROR
  // ============================================================

  void _showError(Object error) {
    _log('🔴 [_showError] $error');

    final message = error.toString().replaceFirst('Exception: ', '');

    Get.snackbar(
      'Error',
      message,
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 3),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  int _toInt(
    dynamic value, {
    int fallback = 0,
  }) {
    if (value == null) {
      return fallback;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value.toString()) ?? fallback;
  }

  double _toDouble(
    dynamic value, {
    double fallback = 0,
  }) {
    if (value == null) {
      return fallback;
    }

    if (value is double) {
      return value;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString()) ?? fallback;
  }
}
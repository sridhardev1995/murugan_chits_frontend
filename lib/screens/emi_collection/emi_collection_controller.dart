import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:sri_murugan_chits/models/emi_entroll/emi_installment_model.dart';
import 'package:sri_murugan_chits/screens/master/emi_entroll/emi_enrollment_controller.dart';
import 'package:sri_murugan_chits/services/repositary/emi_collections/emi_collection_repository.dart';

/// One customer / enrollment with all its pending weeks.
/// Totals and search text are computed once when the group is created
/// (not on every build / every keystroke).
class   EmiGroup {
  final String key;
  final List<EmiInstallmentModel> items;
  final List<EmiInstallmentModel> pendingItems;
  final double totalBalance;

  /// Lower-cased "name scheme phone" used for text search.
  final String searchableText;

  /// Phone number with digits only (no spaces, +, -) for number search.
  final String phoneDigits;

  EmiGroup({
    required this.key,
    required this.items,
  })  : pendingItems = items.where((e) => e.balance > 0).toList(),
        totalBalance = items
            .where((e) => e.balance > 0)
            .fold<double>(0, (sum, e) => sum + e.balance),
        searchableText = _buildSearchText(items.first),
        phoneDigits = _digitsOnly(items.first.customerPhone);

  EmiInstallmentModel get first => items.first;

  static String _digitsOnly(String? value) =>
      (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');

  static String _buildSearchText(EmiInstallmentModel item) {
    return [
      item.customerName ?? '',
      item.schemeName ?? '',
      item.customerPhone ?? '',
    ].join(' ').toLowerCase();
  }

  static final RegExp _numberLike = RegExp(r'^[0-9+\-]+$');

  /// Every token must match (name / scheme / phone).
  /// "sri 9876" -> name contains "sri" AND phone contains "9876".
  bool matches(List<String> tokens) {
    for (final token in tokens) {
      if (searchableText.contains(token)) continue;

      if (_numberLike.hasMatch(token)) {
        final digits = _digitsOnly(token);
        if (digits.isNotEmpty && phoneDigits.contains(digits)) continue;
      }

      return false;
    }
    return true;
  }
}

class EmiCollectionController extends GetxController {
  final EmiCollectionRepository _repository = EmiCollectionRepository();

  // ============================================================
  // LISTS
  // ============================================================

  final RxList<EmiInstallmentModel> todayDueList = <EmiInstallmentModel>[].obs;
  final RxList<EmiInstallmentModel> overdueList = <EmiInstallmentModel>[].obs;

  // Cached groups (built once per fetch)
  final RxList<EmiGroup> todayGroups = <EmiGroup>[].obs;
  final RxList<EmiGroup> overdueGroups = <EmiGroup>[].obs;

  // Groups whose "show all weeks" is expanded
  final RxSet<String> expandedKeys = <String>{}.obs;

  // ============================================================
  // SEARCH
  // ============================================================

  /// Text field controller (lives here so the text survives rebuilds).
  final TextEditingController searchController = TextEditingController();

  /// Updates instantly on every keystroke (drives the clear "X" icon).
  final RxString searchInput = ''.obs;

  /// Debounced + trimmed + lower-cased query (drives the filtering).
  final RxString searchQuery = ''.obs;

  // ============================================================
  // STATE
  // ============================================================

  final RxBool isLoading = false.obs;
  final RxBool isTodayDueLoading = false.obs;
  final RxBool isOverdueLoading = false.obs;
  final RxBool isPaymentDialogLoading = false.obs;

  final RxInt selectedTab = 0.obs;
  final RxString errorMessage = ''.obs;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void onInit() {
    super.onInit();

    // Wait 250ms after the user stops typing, then filter.
    // (Workers created in a controller are disposed automatically.)
    debounce<String>(
      searchInput,
      (value) => searchQuery.value = value.trim().toLowerCase(),
      time: const Duration(milliseconds: 250),
    );

    loadCollections();
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  // ============================================================
  // SEARCH ACTIONS
  // ============================================================

  void onSearchChanged(String value) {
    searchInput.value = value;
  }

  void clearSearch() {
    searchController.clear();
    searchInput.value = '';
    searchQuery.value = ''; // apply immediately, no debounce wait
  }

  bool get isSearching => searchQuery.value.isNotEmpty;

  /// Groups of the current tab after applying the search query.
  /// Read this inside an Obx - it observes tab, groups and query.

/// Groups of the current tab after applying search.
/// Highest pending balance first, lowest pending balance last.
List<EmiGroup> get filteredGroups {
  final groups = currentGroups.toList();
  final query = searchQuery.value;

  List<EmiGroup> result;

  if (query.isEmpty) {
    result = groups;
  } else {
    final tokens =
        query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

    result = groups.where((g) => g.matches(tokens)).toList();
  }

  // Sort by total pending balance: highest to lowest.
  result.sort(
    (a, b) => b.totalBalance.compareTo(a.totalBalance),
  );

  return result;
}


  // ============================================================
  // LOAD BOTH LISTS IN PARALLEL
  // ============================================================

  Future<void> loadCollections() async {
    if (isLoading.value) return;

    isLoading.value = true;
    errorMessage.value = '';

    try {
      // Both fetch methods catch their own errors, so Future.wait is safe.
      await Future.wait([
        fetchTodayDue(),
        fetchOverdue(),
      ]);
    } finally {
      isLoading.value = false;
    }
  }

  // ============================================================
  // TODAY DUE
  // ============================================================

  Future<void> fetchTodayDue() async {
    try {
      isTodayDueLoading.value = true;

      final result = await _repository.getTodayDue();

      todayDueList.assignAll(result);
      todayGroups.assignAll(_group(result));
    } catch (e, st) {
      debugPrint('[EMI Today Due] ERROR: $e\n$st');
      errorMessage.value = 'Unable to load EMI today due';
    } finally {
      isTodayDueLoading.value = false;
    }
  }

  // ============================================================
  // OVERDUE
  // ============================================================

  Future<void> fetchOverdue() async {
    try {
      isOverdueLoading.value = true;

      final result = await _repository.getOverdue();

      overdueList.assignAll(result);
      overdueGroups.assignAll(_group(result));
    } catch (e, st) {
      debugPrint('[EMI Overdue] ERROR: $e\n$st');
      errorMessage.value = 'Unable to load EMI overdue';
    } finally {
      isOverdueLoading.value = false;
    }
  }

  // ============================================================
  // GROUPING (same enrollment, or same name + phone -> one group)
  // ============================================================

  List<EmiGroup> _group(List<EmiInstallmentModel> list) {
    final map = <String, List<EmiInstallmentModel>>{};

    for (final item in list) {
      final key = item.enrollmentId != null
          ? 'e${item.enrollmentId}'
          : 'c${(item.customerName ?? '').trim()}|'
              '${(item.customerPhone ?? '').trim()}';

      map.putIfAbsent(key, () => <EmiInstallmentModel>[]).add(item);
    }

    return map.entries.map((entry) {
      final items = entry.value
        ..sort((a, b) => (a.weekNo ?? 0).compareTo(b.weekNo ?? 0));
      return EmiGroup(key: entry.key, items: items);
    }).toList();
  }

  void toggleGroup(String key) {
    if (expandedKeys.contains(key)) {
      expandedKeys.remove(key);
    } else {
      expandedKeys.add(key);
    }
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> refreshCollections() async {
    await loadCollections();
  }

  // ============================================================
  // TAB
  // ============================================================

  void changeTab(int index) {
    if (index != 0 && index != 1) return;
    selectedTab.value = index;
  }

  // ============================================================
  // CURRENT LIST / GROUPS
  // ============================================================

  List<EmiInstallmentModel> get currentList {
    return selectedTab.value == 0 ? todayDueList : overdueList;
  }

  List<EmiGroup> get currentGroups {
    return selectedTab.value == 0 ? todayGroups : overdueGroups;
  }

  // ============================================================
  // SUMMARY (always the full totals, not affected by search)
  // ============================================================

  double get todayDueAmount {
    return todayDueList.fold<double>(0, (sum, item) => sum + item.balance);
  }

  double get overdueAmount {
    return overdueList.fold<double>(0, (sum, item) => sum + item.balance);
  }

  int get todayDueCount => todayDueList.length;

  int get overdueCount => overdueList.length;

  double get totalPendingAmount {
    return currentList.fold<double>(0, (sum, item) => sum + item.balance);
  }

  bool get isCurrentTabLoading {
    return selectedTab.value == 0
        ? isTodayDueLoading.value
        : isOverdueLoading.value;
  }

  // ============================================================
  // ENROLLMENT CONTROLLER
  // ============================================================

  EmiEnrollmentController _enrollmentController() {
    if (Get.isRegistered<EmiEnrollmentController>()) {
      return Get.find<EmiEnrollmentController>();
    }

    return Get.put(EmiEnrollmentController());
  }

  // ============================================================
  // COLLECT PAYMENT
  // ============================================================

  Future<void> collectPayment(
    EmiInstallmentModel installment,
  ) async {
    if (isPaymentDialogLoading.value) return;

    if (installment.id == null) {
      _showError('Invalid Installment', 'EMI installment ID is missing.');
      return;
    }

    if (installment.balance <= 0) {
      _showError('No Pending Balance', 'This installment is already paid.');
      return;
    }

    final enrollmentController = _enrollmentController();

    final amountController = TextEditingController(
      text: installment.balance.toStringAsFixed(2),
    );

    String paymentMode = 'Cash';

    try {
      isPaymentDialogLoading.value = true;

      final confirmed = await Get.dialog<bool>(
        StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('Collect Week ${installment.weekNo ?? '-'}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Customer: ${_customerName(installment)}'),
                    const SizedBox(height: 16),
                    _paymentInfo(
                      'EMI Amount',
                      (installment.amount ?? 0).toDouble(),
                    ),
                    _paymentInfo(
                      'Already Paid',
                      (installment.paidAmount ?? 0).toDouble(),
                    ),
                    _paymentInfo('Pending Balance', installment.balance),
                    const SizedBox(height: 18),
                    const Text(
                      'Collection Amount',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: amountController,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        prefixText: '₹ ',
                        hintText: 'Enter amount',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Payment Mode',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Cash'),
                      value: 'Cash',
                      groupValue: paymentMode,
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => paymentMode = value);
                      },
                    ),
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('UPI'),
                      value: 'UPI',
                      groupValue: paymentMode,
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => paymentMode = value);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Get.back(result: false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final amount = double.tryParse(
                      amountController.text.trim(),
                    );

                    if (amount == null || !amount.isFinite || amount <= 0) {
                      _showError(
                        'Invalid Amount',
                        'Enter a valid payment amount.',
                      );
                      return;
                    }

                    if (amount > installment.balance + 0.001) {
                      _showError(
                        'Invalid Amount',
                        'Payment cannot exceed the pending balance.',
                      );
                      return;
                    }

                    Get.back(result: true);
                  },
                  child: const Text('Confirm Payment'),
                ),
              ],
            );
          },
        ),
        barrierDismissible: false,
      );

      if (confirmed != true) return;

      final amount = double.tryParse(amountController.text.trim());

      if (amount == null ||
          !amount.isFinite ||
          amount <= 0 ||
          amount > installment.balance + 0.001) {
        _showError(
          'Invalid Amount',
          'Please enter a valid amount within the pending balance.',
        );
        return;
      }

      final status = amount >= installment.balance - 0.001 ? 'Paid' : 'Partial';

      final success = await enrollmentController.collectInstallment(
        installment: installment,
        amount: amount,
        status: status,
        paymentMode: paymentMode,
      );

      if (success) {
        // Screen keeps showing the old list while this runs in background.
        // The search text stays as-is and the filter re-applies automatically.
        await refreshCollections();
      }
    } catch (e, st) {
      debugPrint('[EMI Collection] ERROR: $e\n$st');

      _showError(
        'Payment Failed',
        'Unable to process payment. Please check the logs.',
      );
    } finally {
      isPaymentDialogLoading.value = false;

      Future.delayed(const Duration(milliseconds: 400), () {
        amountController.dispose();
      });
    }
  }

  // ============================================================
  // PAYMENT INFO
  // ============================================================

  Widget _paymentInfo(String label, double amount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Text(
            '₹${amount.toStringAsFixed(2)}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CUSTOMER NAME
  // ============================================================

  String _customerName(EmiInstallmentModel installment) {
    final name = installment.customerName?.trim();
    if (name == null || name.isEmpty) return 'Customer';
    return name;
  }

  // ============================================================
  // ERROR MESSAGE
  // ============================================================

  void _showError(String title, String message) {
    Get.snackbar(
      title,
      message,
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 3),
    );
  }
}
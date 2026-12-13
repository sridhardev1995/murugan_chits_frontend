import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:sri_murugan_chits/models/collections/diwali_collection_model.dart';
import 'package:sri_murugan_chits/screens/master/diwali_entrollment/diwali_enrollment_controller.dart';
import 'package:sri_murugan_chits/services/repositary/collections/collection_repository.dart';

/// One customer / enrollment with all its weeks.
/// Totals and search text are computed once when the group is created
/// (not on every build / every keystroke).
class CollectionGroup {
  final int enrollmentId;
  final List<DiwaliCollectionModel> items;
  final List<DiwaliCollectionModel> pending;
  final double totalBalance;

  /// Lower-cased "name phone" used for text search.
  final String searchableText;

  /// Phone number with digits only (no spaces, +, -) for number search.
  final String phoneDigits;

  CollectionGroup({
    required this.enrollmentId,
    required this.items,
  })  : pending = items.where((e) => e.balanceDue > 0).toList(),
        totalBalance = items
            .where((e) => e.balanceDue > 0)
            .fold<double>(0, (sum, e) => sum + e.balanceDue),
        searchableText =
            '${items.first.customerName} ${items.first.customerPhone}'
                .toLowerCase(),
        phoneDigits = items.first.customerPhone
            .toString()
            .replaceAll(RegExp(r'[^0-9]'), '');

  DiwaliCollectionModel get first => items.first;

  static final RegExp _numberLike = RegExp(r'^[0-9+\-]+$');

  /// Every token must match (name / phone).
  /// "kumar 9876" -> name contains "kumar" AND phone contains "9876".
  bool matches(List<String> tokens) {
    for (final token in tokens) {
      if (searchableText.contains(token)) continue;

      if (_numberLike.hasMatch(token)) {
        final digits = token.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.isNotEmpty && phoneDigits.contains(digits)) continue;
      }

      return false;
    }
    return true;
  }
}

class CollectionController extends GetxController {
  final CollectionRepository repository = CollectionRepository();

  // ============================================================
  // LIST
  // ============================================================

  final RxList<DiwaliCollectionModel> todayDueList =
      <DiwaliCollectionModel>[].obs;

  final RxList<DiwaliCollectionModel> overdueList =
      <DiwaliCollectionModel>[].obs;

  // Cached groups (built once per fetch)
  final RxList<CollectionGroup> todayGroups = <CollectionGroup>[].obs;
  final RxList<CollectionGroup> overdueGroups = <CollectionGroup>[].obs;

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
  // SUMMARY
  // ============================================================

  final RxDouble todayCollection = 0.0.obs;
  final RxDouble cashCollection = 0.0.obs;
  final RxDouble upiCollection = 0.0.obs;

  // ============================================================
  // STATE
  // ============================================================

  final RxBool isLoading = false.obs;
  final RxBool isSummaryLoading = false.obs;
  final RxBool isCollecting = false.obs;
  final RxString errorMessage = ''.obs;

  // ============================================================
  // FILTER
  // ============================================================

  // 0 = Today Due
  // 1 = Overdue
  final RxInt selectedTab = 0.obs;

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


List<CollectionGroup> _applySearch(List<CollectionGroup> groups) {
  final query = searchQuery.value;

  List<CollectionGroup> result;

  if (query.isEmpty) {
    result = groups.toList();
  } else {
    final tokens =
        query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

    result = groups.where((g) => g.matches(tokens)).toList();
  }

  // Highest total pending balance first.
  result.sort(
    (a, b) => b.totalBalance.compareTo(a.totalBalance),
  );

  return result;
}

  /// Today-due groups after search (used for the tab count).
  List<CollectionGroup> get visibleTodayGroups => _applySearch(todayGroups);

  /// Overdue groups after search (used for the tab count).
  List<CollectionGroup> get visibleOverdueGroups =>
      _applySearch(overdueGroups);

  /// Groups of the current tab after applying the search query.
  /// Read this inside an Obx - it observes tab, groups and query.

/// Groups of the current tab after applying search and sorting.
List<CollectionGroup> get filteredGroups {
  return selectedTab.value == 0
      ? visibleTodayGroups
      : visibleOverdueGroups;
}


  /// Groups of the current tab before search.
  List<CollectionGroup> get currentGroups {
    return selectedTab.value == 0 ? todayGroups : overdueGroups;
  }

  // ============================================================
  // LOAD ALL
  // ============================================================

  Future<void> loadCollections() async {
    await Future.wait([
      fetchTodayDue(),
      fetchOverdue(),
      fetchTodaySummary(),
    ]);
  }

  // ============================================================
  // GROUPING (same enrollment -> one group, weeks sorted)
  // ============================================================

  List<CollectionGroup> _group(List<DiwaliCollectionModel> list) {
    final map = <int, List<DiwaliCollectionModel>>{};

    for (final item in list) {
      map
          .putIfAbsent(item.enrollmentId, () => <DiwaliCollectionModel>[])
          .add(item);
    }

    return map.entries.map((entry) {
      final items = entry.value
        ..sort((a, b) => a.weekNumber.compareTo(b.weekNumber));
      return CollectionGroup(enrollmentId: entry.key, items: items);
    }).toList();
  }

  // ============================================================
  // TODAY DUE
  // ============================================================

  Future<void> fetchTodayDue({
    bool showLoader = true,
  }) async {
    try {
      if (showLoader) {
        isLoading.value = true;
      }

      errorMessage.value = '';

      debugPrint('🔵 [Collection] Fetch today due');

      final result = await repository.getTodayDue();

      todayDueList.assignAll(result);
      todayGroups.assignAll(_group(result));

      debugPrint('🟢 Today due: ${result.length}');
    } catch (e) {
      debugPrint('🔴 Today due error: $e');

      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading.value = false;
    }
  }

  // ============================================================
  // OVERDUE
  // ============================================================

  Future<void> fetchOverdue({
    bool showLoader = false,
  }) async {
    try {
      final result = await repository.getOverdue();

      overdueList.assignAll(result);
      overdueGroups.assignAll(_group(result));

      debugPrint('🟢 Overdue: ${result.length}');
    } catch (e) {
      debugPrint('🔴 Overdue error: $e');
    }
  }

  // ============================================================
  // TODAY SUMMARY
  // ============================================================

  Future<void> fetchTodaySummary() async {
    try {
      isSummaryLoading.value = true;

      final result = await repository.getTodaySummary();

      final totalAmount = _toDouble(result['totalAmount']);

      todayCollection.value = totalAmount;

      final byPaymentMode = result['byPaymentMode'];

      cashCollection.value = 0;
      upiCollection.value = 0;

      if (byPaymentMode is List) {
        for (final item in byPaymentMode) {
          if (item is! Map) {
            continue;
          }

          final mode = item['payment_mode']?.toString().toLowerCase();

          final amount = _toDouble(item['total_amount']);

          if (mode == 'cash') {
            cashCollection.value += amount;
          }

          if (mode == 'upi') {
            upiCollection.value += amount;
          }
        }
      }

      debugPrint('🟢 Today collection: ${todayCollection.value}');
    } catch (e) {
      debugPrint('🔴 Summary error: $e');
    } finally {
      isSummaryLoading.value = false;
    }
  }

  // ============================================================
  // COLLECT PAYMENT
  // ============================================================

  Future<bool> collectPayment({
    required DiwaliCollectionModel item,
    required double amount,
    required String paymentMode,
  }) async {
    if (isCollecting.value) {
      return false;
    }

    if (amount <= 0) {
      Get.snackbar(
        'Invalid Amount',
        'Please enter a valid collection amount.',
        snackPosition: SnackPosition.BOTTOM,
      );

      return false;
    }

    if (amount > item.balanceDue) {
      Get.snackbar(
        'Invalid Amount',
        'Collection cannot exceed the balance due.',
        snackPosition: SnackPosition.BOTTOM,
      );

      return false;
    }

    try {
      isCollecting.value = true;

      debugPrint('🔵 [Collection] Starting payment');
      debugPrint('   enrollmentId=${item.enrollmentId}');
      debugPrint('   weekNumber=${item.weekNumber}');
      debugPrint('   amount=$amount');
      debugPrint('   paymentMode=$paymentMode');

      // ----------------------------------------------------------
      // Get existing Diwali payment controller
      // ----------------------------------------------------------

      if (!Get.isRegistered<DiwaliEnrollmentController>()) {
        throw Exception('DiwaliEnrollmentController is not registered.');
      }

      final diwaliController = Get.find<DiwaliEnrollmentController>();

      // ----------------------------------------------------------
      // Use existing tested payment flow
      // ----------------------------------------------------------

      final success = await diwaliController.payWeek(
        enrollmentId: item.enrollmentId,
        weekNumber: item.weekNumber,
        payments: [
          {
            'amount': amount,
            'mode': paymentMode,
          },
        ],
      );

      if (!success) {
        debugPrint('🔴 [Collection] Payment failed');

        return false;
      }

      debugPrint('🟢 [Collection] Payment successful');

      // ----------------------------------------------------------
      // Refresh collection screen
      //
      // payWeek() already handles:
      // - backend payment
      // - receipt number
      // - receipt popup
      // - enrollment refresh
      //
      // Here we only refresh collection lists.
      // The search text stays as-is and the filter re-applies
      // automatically on the new data.
      // ----------------------------------------------------------

      await refreshCollections();

      debugPrint('🟢 [Collection] Collection refreshed');

      return true;
    } catch (e, st) {
      debugPrint('🔴 [Collection] Payment error: $e');
      debugPrint('$st');

      Get.snackbar(
        'Payment Failed',
        e.toString().replaceFirst('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );

      return false;
    } finally {
      isCollecting.value = false;
    }
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> refreshCollections() async {
    await loadCollections();
  }

  // ============================================================
  // SELECT TAB
  // ============================================================

  void changeTab(int index) {
    selectedTab.value = index;
  }

  // ============================================================
  // CURRENT LIST
  // ============================================================

  List<DiwaliCollectionModel> get currentList {
    if (selectedTab.value == 0) {
      return todayDueList;
    }

    return overdueList;
  }

  // ============================================================
  // TOTAL DUE (always full totals, not affected by search)
  // ============================================================

  double get todayDueAmount {
    return todayDueList.fold(0, (sum, item) => sum + item.balanceDue);
  }

  // ============================================================
  // OVERDUE AMOUNT
  // ============================================================

  double get overdueAmount {
    return overdueList.fold(0, (sum, item) => sum + item.balanceDue);
  }

  // ============================================================
  // PARSE
  // ============================================================

  double _toDouble(dynamic value) {
    if (value == null) {
      return 0;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString()) ?? 0;
  }
}
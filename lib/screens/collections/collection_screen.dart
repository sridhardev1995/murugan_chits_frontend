import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:sri_murugan_chits/screens/master/diwali_entrollment/diwali_enrollment_binding.dart';
import 'package:sri_murugan_chits/screens/master/diwali_entrollment/diwali_enrollment_controller.dart';
import 'package:sri_murugan_chits/screens/master/diwali_entrollment/diwali_enrollment_detail_view.dart';
import 'package:sri_murugan_chits/services/repositary/customer/customer_repositary.dart';
import 'package:sri_murugan_chits/services/repositary/diwali_enrollment/diwali_enrollment_repositary.dart';
import 'package:sri_murugan_chits/services/repositary/diwali_scheme/diwali_scheme_repo.dart';
import 'package:url_launcher/url_launcher.dart';

import 'collection_controller.dart';
import 'package:sri_murugan_chits/models/collections/diwali_collection_model.dart';
import 'package:sri_murugan_chits/utils/colors/app_colors.dart';
import 'package:sri_murugan_chits/utils/global/app_text_style.dart';

class DiwaliCollecion extends GetView<CollectionController> {
  const DiwaliCollecion({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      // appBar: AppBar(
      //   elevation: 0,
      //   backgroundColor: AppColors.primary,
      //   foregroundColor: AppColors.black,
      //   title: Text('Collections', style: AppTextStyle.heading),
      //   centerTitle: true,
      //   actions: [
      //     Obx(
      //       () => IconButton(
      //         onPressed: controller.isLoading.value
      //             ? null
      //             : controller.refreshCollections,
      //         icon: controller.isLoading.value
      //             ? const SizedBox(
      //                 height: 20,
      //                 width: 20,
      //                 child: CircularProgressIndicator(
      //                   color: AppColors.black,
      //                   strokeWidth: 2,
      //                 ),
      //               )
      //             : const Icon(Icons.refresh_rounded, color: AppColors.black),
      //       ),
      //     ),
      //   ],
      // ),
      // Tap on empty area -> close keyboard.
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _hideKeyboard,
        child: Obx(() {
          if (controller.isLoading.value &&
              controller.todayDueList.isEmpty &&
              controller.overdueList.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          return RefreshIndicator(
            color: AppColors.black,
            backgroundColor: AppColors.primary,
            onRefresh: controller.refreshCollections,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              // Scrolling the list closes the keyboard.
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(16),
              children: [
                _buildSummary(),
                const SizedBox(height: 18),
                _buildSearchBox(),
                const SizedBox(height: 14),
                _buildTabs(),
                const SizedBox(height: 16),
                _buildCollectionList(),
              ],
            ),
          );
        }),
      ),
    );
  }

  void _hideKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  // ============================================================
  // SUMMARY
  // ============================================================

  Widget _buildSummary() {
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            title: 'Today Due',
            value: _money(controller.todayDueAmount),
            icon: Icons.event_available_outlined,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _summaryCard(
            title: 'Overdue',
            value: _money(controller.overdueAmount),
            icon: Icons.warning_amber_rounded,
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 40,
                width: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.black, size: 21),
              ),
              const Spacer(),
              Text(title, style: AppTextStyle.regularSmall),
            ],
          ),
          const SizedBox(height: 12),
          Text(value, style: AppTextStyle.semiBoldLarge),
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH
  // ============================================================

  Widget _buildSearchBox() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppColors.black.withOpacity(0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            controller: controller.searchController,
            onChanged: controller.onSearchChanged,
            onSubmitted: (_) => _hideKeyboard(),
            textInputAction: TextInputAction.search,
            style: AppTextStyle.regular,
            cursorColor: AppColors.black,
            decoration: InputDecoration(
              hintText: 'Search name or phone',
              hintStyle: AppTextStyle.regularSmall.copyWith(
                color: AppColors.black.withOpacity(0.45),
              ),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: AppColors.black.withOpacity(0.55),
              ),
              // Clear (X) button only while there is text.
              suffixIcon: Obx(() {
                if (controller.searchInput.value.isEmpty) {
                  return const SizedBox.shrink();
                }
                return IconButton(
                  onPressed: controller.clearSearch,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppColors.black.withOpacity(0.55),
                  ),
                );
              }),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),

        // "3 customers found" - only while searching
        Obx(() {
          if (!controller.isSearching) return const SizedBox.shrink();

          final count = controller.filteredGroups.length;

          return Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(
              count == 0
                  ? 'No customers found'
                  : '$count customer${count > 1 ? 's' : ''} found',
              style: AppTextStyle.regularSmall.copyWith(
                color: AppColors.black.withOpacity(0.55),
              ),
            ),
          );
        }),
      ],
    );
  }

  // ============================================================
  // TABS
  // (counts follow the search, so you can see which tab has matches)
  // ============================================================

  Widget _buildTabs() {
    return Obx(() {
      final selected = controller.selectedTab.value;

      return Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: _tabButton(
                title: 'Today Due',
                count: controller.visibleTodayGroups.length,
                selected: selected == 0,
                onTap: () => controller.changeTab(0),
              ),
            ),
            Expanded(
              child: _tabButton(
                title: 'Overdue',
                count: controller.visibleOverdueGroups.length,
                selected: selected == 1,
                onTap: () => controller.changeTab(1),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _tabButton({
    required String title,
    required int count,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: selected
                  ? AppTextStyle.semiBoldSmall
                  : AppTextStyle.semiBoldSmall.copyWith(
                      color: AppColors.black.withOpacity(0.55),
                    ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.white.withOpacity(0.20)
                    : AppColors.primary.withOpacity(0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('$count', style: AppTextStyle.semiBoldSmall),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // COLLECTION LIST (groups are pre-built in the controller)
  // ============================================================

  Widget _buildCollectionList() {
    // Observes tab + groups + search query.
    final groups = controller.filteredGroups;
    final hasData = controller.currentGroups.isNotEmpty;

    // Tab has no data at all.
    if (!hasData) {
      return _emptyState();
    }

    // Data exists but nothing matches the search.
    if (groups.isEmpty && controller.isSearching) {
      return _noResultsState();
    }

    return Column(children: groups.map(_buildGroupCard).toList());
  }

  // ============================================================
  // GROUP CARD
  // ============================================================

  Widget _buildGroupCard(CollectionGroup group) {
    final items = group.items;
    final first = group.first;
    final pending = group.pending;
    final totalBalance = group.totalBalance;

    final phone = first.customerPhone.trim();

    return GestureDetector(
   onTap: () async {
  await Get.to(
    () => DiwaliEnrollmentDetailView(
      enrollmentId: first.enrollmentId,
    ),
    binding: DiwaliEnrollmentBinding(),
  );
},
      child: Container(
        key: ValueKey(group.enrollmentId),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==================================================
              // CUSTOMER
              // ==================================================
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 46,
                    width: 46,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.person_outline,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          first.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.semiBoldLarge,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.phone_outlined,
                              size: 14,
                              color: AppColors.black.withOpacity(0.55),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
                              onTap: () => _callCustomer(phone),
                              borderRadius: BorderRadius.circular(4),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Text(
                                  phone.isEmpty
                                      ? 'Mobile number unavailable'
                                      : phone,
                                  style: AppTextStyle.regularSmall.copyWith(
                                    color: Colors.blue.shade700,
                                    decoration: phone.isEmpty
                                        ? TextDecoration.none
                                        : TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _statusBadge(
                    items.length > 1
                        ? '${items.length} weeks'
                        : _statusText(first),
                  ),
                ],
              ),
      
              const SizedBox(height: 14),
      
              // ==================================================
              // TOTAL BALANCE (more than one week)
              // ==================================================
              if (items.length > 1) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Total Balance (${pending.length} weeks)',
                          style: AppTextStyle.semiBold,
                        ),
                      ),
                      Text(
                        _money(totalBalance),
                        style: AppTextStyle.semiBoldLarge,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
      
              // ==================================================
              // WEEK ROWS
              // ==================================================
              ...items.map(_weekRow),
      
              // ==================================================
              // CALL + ONE WHATSAPP REMINDER FOR ALL PENDING WEEKS
              // ==================================================
              if (pending.isNotEmpty) ...[
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            phone.isEmpty ? null : () => _callCustomer(phone),
                        icon: const Icon(Icons.call_outlined, size: 18),
                        label: const Text('Call'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.blue.shade700,
                          side: BorderSide(color: Colors.blue.shade200),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        onPressed: phone.isEmpty
                            ? null
                            : () => _showWhatsAppReminder(pending),
                        icon: const Icon(Icons.chat_outlined, size: 18),
                        label: Text(
                          pending.length > 1
                              ? 'WhatsApp (${pending.length} weeks)'
                              : 'WhatsApp Reminder',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF168A48),
                          side: const BorderSide(color: Color(0xFF168A48)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // WEEK ROW (inside group card)
  // ============================================================

  Widget _weekRow(DiwaliCollectionModel item) {
    final days = _daysFromDue(item.dueDate);
    final isPaid = item.balanceDue <= 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.scaffold,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Week ${item.weekNumber}',
                  style: AppTextStyle.semiBoldSmall,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Due ${_formatDate(item.dueDate)} · ${item.chits} chits',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.regularSmall,
                ),
              ),
              if (days > 0)
                Text(
                  '$days day${days > 1 ? 's' : ''} overdue',
                  style: AppTextStyle.semiBoldSmall.copyWith(
                    color: Colors.red.shade700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _amountItem(title: 'Due', value: item.amountDue)),
              Expanded(
                child: _amountItem(title: 'Paid', value: item.amountPaid),
              ),
              Expanded(
                child: _amountItem(title: 'Balance', value: item.balanceDue),
              ),
            ],
          ),
          if (!isPaid) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showCollectDialog(item),
                icon: const Icon(
                  Icons.payments_outlined,
                  size: 18,
                  color: AppColors.black,
                ),
                label: Text(
                  'Collect Week ${item.weekNumber}',
                  style: AppTextStyle.button.copyWith(color: AppColors.black),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.black,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // AMOUNT ITEM
  // ============================================================

  Widget _amountItem({required String title, required double value}) {
    return Column(
      children: [
        Text(
          title,
          style: AppTextStyle.regularSmall.copyWith(
            fontSize: 10,
            color: AppColors.black.withOpacity(0.45),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _money(value),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.semiBold,
        ),
      ],
    );
  }

  // ============================================================
  // STATUS
  // ============================================================

  String _statusText(DiwaliCollectionModel item) {
    final normalized = item.status.toLowerCase();

    if (item.balanceDue <= 0 || normalized == 'paid') return 'Paid';
    if (normalized == 'partial') return 'Partial';
    return 'Pending';
  }

  Widget _statusBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: AppTextStyle.semiBoldSmall),
    );
  }

  // ============================================================
  // EMPTY STATES
  // ============================================================

  Widget _emptyState() {
    final isToday = controller.selectedTab.value == 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 68,
            width: 68,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              isToday
                  ? Icons.event_available_outlined
                  : Icons.check_circle_outline,
              size: 34,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 15),
          Text(
            isToday ? 'No collections due today' : 'No overdue collections',
            style: AppTextStyle.semiBoldLarge,
          ),
          const SizedBox(height: 6),
          Text(
            isToday
                ? 'All today collections are clear.'
                : 'There are no pending overdue payments.',
            textAlign: TextAlign.center,
            style: AppTextStyle.regularSmall,
          ),
        ],
      ),
    );
  }

  /// Shown when a search is active but nothing matches in this tab.
  Widget _noResultsState() {
    final isToday = controller.selectedTab.value == 0;
    final tabName = isToday ? 'Today Due' : 'Overdue';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 68,
            width: 68,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.search_off_rounded,
              size: 34,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 15),
          const Text('No results found', style: AppTextStyle.semiBoldLarge),
          const SizedBox(height: 6),
          Text(
            'No customer in "$tabName" matches '
            '"${controller.searchInput.value.trim()}".\n'
            'Try another name or phone number, or check the other tab.',
            textAlign: TextAlign.center,
            style: AppTextStyle.regularSmall,
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: controller.clearSearch,
            icon: const Icon(Icons.close_rounded, size: 18),
            label: Text(
              'Clear search',
              style: AppTextStyle.semiBoldSmall.copyWith(
                color: Colors.blue.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // COLLECT DIALOG (unchanged logic)
  // ============================================================

  void _showCollectDialog(DiwaliCollectionModel item) {
    final amountController = TextEditingController(
      text: item.balanceDue.toStringAsFixed(0),
    );

    final selectedMode = 'Cash'.obs;

    Get.dialog(
      Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(22),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.payments_outlined,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Collect Week ${item.weekNumber}',
                            style: AppTextStyle.semiBoldLarge,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.customerName,
                            style: AppTextStyle.regularSmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Get.back(),
                      icon: const Icon(Icons.close, color: AppColors.black),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('Balance Due', style: AppTextStyle.semiBold),
                      ),
                      Text(
                        _money(item.balanceDue),
                        style: AppTextStyle.semiBoldLarge,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Collection Amount', style: AppTextStyle.semiBold),
                const SizedBox(height: 8),
                TextField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: AppTextStyle.regularLarge,
                  decoration: InputDecoration(
                    prefixText: '₹ ',
                    prefixStyle: AppTextStyle.semiBold,
                    hintText: 'Enter amount',
                    hintStyle: AppTextStyle.regular,
                    filled: true,
                    fillColor: AppColors.scaffold,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.black.withOpacity(0.08),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Payment Mode', style: AppTextStyle.semiBold),
                const SizedBox(height: 10),
                Obx(
                  () => Row(
                    children: [
                      Expanded(
                        child: _paymentMode(
                          title: 'Cash',
                          icon: Icons.money,
                          selected: selectedMode.value == 'Cash',
                          onTap: () => selectedMode.value = 'Cash',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _paymentMode(
                          title: 'UPI',
                          icon: Icons.qr_code_2,
                          selected: selectedMode.value == 'UPI',
                          onTap: () => selectedMode.value = 'UPI',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: Obx(() {
                    final isCollecting = controller.isCollecting.value;

                    return ElevatedButton(
                      onPressed: isCollecting
                          ? null
                          : () async {
                              final amount = double.tryParse(
                                amountController.text.trim(),
                              );

                              if (amount == null || amount <= 0) {
                                Get.snackbar(
                                  'Invalid Amount',
                                  'Please enter a valid collection amount.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }

                              if (amount > item.balanceDue) {
                                Get.snackbar(
                                  'Invalid Amount',
                                  'Collection cannot exceed the balance due.',
                                  snackPosition: SnackPosition.BOTTOM,
                                );
                                return;
                              }

                              // DiwaliEnrollmentController.payWeek()
                              // closes this dialog and opens the receipt.
                              // Do NOT call Get.back() here.
                              final success = await controller.collectPayment(
                                item: item,
                                amount: amount,
                                paymentMode: selectedMode.value,
                              );

                              if (!success) return;

                              debugPrint('🟢 Collection payment completed');
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.black,
                        disabledBackgroundColor: AppColors.scaffold,
                        disabledForegroundColor:
                            AppColors.black.withOpacity(0.35),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isCollecting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: AppColors.black,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              'Save Collection',
                              style: AppTextStyle.button.copyWith(
                                color: AppColors.black,
                              ),
                            ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _paymentMode({
    required String title,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withOpacity(0.15)
              : AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? AppColors.primary
                : AppColors.black.withOpacity(0.10),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: AppColors.black),
            const SizedBox(width: 7),
            Text(title, style: AppTextStyle.semiBoldSmall),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // CALL CUSTOMER
  // ============================================================

  Future<void> _callCustomer(String phone) async {
    final cleanedPhone = _cleanPhoneNumber(phone);

    if (cleanedPhone.isEmpty) {
      Get.snackbar(
        'Call',
        'Customer mobile number not available.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: cleanedPhone);

    try {
      final launched = await launchUrl(uri);

      if (!launched) {
        Get.snackbar(
          'Call',
          'Unable to open phone dialer.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'Call',
        'Unable to open phone dialer.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  // ============================================================
  // WHATSAPP REMINDER (ONE MESSAGE FOR ALL PENDING WEEKS)
  // ============================================================

  void _showWhatsAppReminder(List<DiwaliCollectionModel> pending) {
    if (pending.isEmpty) return;

    final first = pending.first;
    final phone = _cleanPhoneNumber(first.customerPhone);

    if (phone.isEmpty) {
      Get.snackbar(
        'WhatsApp',
        'Customer mobile number not available.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final totalBalance = pending.fold<double>(0, (s, e) => s + e.balanceDue);

    final hasOverdue = pending.any((e) => _daysFromDue(e.dueDate) > 0);

    final intro = pending.length > 1
        ? 'This is a friendly reminder regarding your pending Diwali Chit payments.'
        : hasOverdue
            ? 'This is a friendly reminder regarding your pending Diwali Chit payment.'
            : 'This is a friendly reminder that your Diwali Chit payment is due today.';

    final closing = hasOverdue
        ? 'Kindly make the pending payment at your earliest convenience.'
        : 'Kindly make the payment today.';

    final weekLines = pending.map((e) {
      final days = _daysFromDue(e.dueDate);

      final status = days > 0
          ? '⏰ Overdue $days day${days > 1 ? 's' : ''}'
          : '📅 Due today';

      return '▫️ Week ${e.weekNumber}\n'
          '   Due Date: ${_formatDate(e.dueDate)}\n'
          '   Due: ${_money(e.amountDue)} | Paid: ${_money(e.amountPaid)}\n'
          '   Balance: ${_money(e.balanceDue)}\n'
          '   $status';
    }).join('\n\n');

    final message = '''🙏 Sri Murugan Chit

Dear ${first.customerName},

$intro

📌 Scheme: Diwali Chit

$weekLines

💰 Total Balance Due: ${_money(totalBalance)}

$closing

Thank you for your cooperation.

Regards,
Sri Murugan Chit''';

    Get.dialog(
      AlertDialog(
        backgroundColor: AppColors.white,
        title: const Text(
          'WhatsApp Reminder',
          style: AppTextStyle.semiBoldLarge,
        ),
        content: SingleChildScrollView(
          child: Text(message, style: AppTextStyle.regular),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Get.back();
              await _openWhatsApp(phone: phone, message: message);
            },
            icon: const Icon(Icons.chat, size: 18),
            label: const Text('Open WhatsApp'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF168A48),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openWhatsApp({
    required String phone,
    required String message,
  }) async {
    try {
      final uri = Uri.parse(
        'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
      );

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        Get.snackbar(
          'WhatsApp',
          'Unable to open WhatsApp.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      Get.snackbar(
        'WhatsApp',
        'Unable to open WhatsApp.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  String _cleanPhoneNumber(String phone) {
    var value = phone.trim().replaceAll(RegExp(r'[^0-9+]'), '');

    if (value.startsWith('+91')) {
      value = value.substring(1);
    } else if (value.length == 10) {
      value = '91$value';
    } else if (value.startsWith('91') && value.length == 12) {
      // Already includes India's country code.
    } else {
      value = value.replaceFirst('+', '');
    }

    return value;
  }

  // positive = overdue, 0 = today
  int _daysFromDue(String dueDate) {
    try {
      final parsed = DateTime.parse(dueDate);
      final now = DateTime.now();

      return DateTime(now.year, now.month, now.day)
          .difference(DateTime(parsed.year, parsed.month, parsed.day))
          .inDays;
    } catch (_) {
      return 0;
    }
  }

  // ============================================================
  // DATE
  // ============================================================

  String _formatDate(String date) {
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(date));
    } catch (_) {
      return date;
    }
  }

  // ============================================================
  // MONEY
  // ============================================================

  String _money(double amount) {
    return '₹${_formatAmount(amount)}';
  }

  String _formatAmount(double amount) {
    final text = amount.round().toString();

    if (text.length <= 3) {
      return text;
    }

    final parts = <String>[];
    int end = text.length;

    while (end > 3) {
      final start = end - 3;
      parts.insert(0, text.substring(start, end));
      end = start;
    }

    parts.insert(0, text.substring(0, end));

    return parts.join(',');
  }
}
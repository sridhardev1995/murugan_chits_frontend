import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sri_murugan_chits/models/emi_entroll/emi_installment_model.dart';
import 'package:sri_murugan_chits/screens/master/diwali_entrollment/diwali_enrollment_detail_view.dart';
import 'package:sri_murugan_chits/screens/master/emi_entroll/emi_enrollment_detail_screen.dart';
import 'package:sri_murugan_chits/utils/colors/app_colors.dart';
import 'package:sri_murugan_chits/utils/global/app_text_style.dart';
import 'package:url_launcher/url_launcher.dart';

import 'emi_collection_controller.dart';

class EmiCollectionScreen extends GetView<EmiCollectionController> {
  const EmiCollectionScreen({super.key});

  /// Weeks shown per customer before "Show all".
  static const int _previewWeeks = 3;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      // Tap on empty area -> close keyboard.
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _hideKeyboard,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: controller.refreshCollections,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Scrolling the list closes the keyboard.
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(child: Obx(_summarySection)),
              SliverToBoxAdapter(child: _searchSection()),
              SliverToBoxAdapter(child: Obx(_tabSection)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: Obx(_collectionList),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _hideKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  // ============================================================
  // SUMMARY
  // ============================================================

  Widget _summarySection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: _summaryCard(
              title: 'Today Due',
              amount: controller.todayDueAmount,
              count: controller.todayDueCount,
              icon: Icons.calendar_today_rounded,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _summaryCard(
              title: 'Overdue',
              amount: controller.overdueAmount,
              count: controller.overdueCount,
              icon: Icons.warning_amber_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard({
    required String title,
    required double amount,
    required int count,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.black.withOpacity(0.08)),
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
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: AppColors.black),
              ),
              const Spacer(),
              Text('$count', style: AppTextStyle.semiBoldSmall),
            ],
          ),
          const SizedBox(height: 14),
          Text(title, style: AppTextStyle.regularSmall),
          const SizedBox(height: 4),
          Text(_money(amount), style: AppTextStyle.semiBoldLarge),
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH
  // ============================================================

  Widget _searchSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.black.withOpacity(0.08)),
            ),
            child: TextField(
              controller: controller.searchController,
              onChanged: controller.onSearchChanged,
              onSubmitted: (_) => _hideKeyboard(),
              textInputAction: TextInputAction.search,
              style: AppTextStyle.regular,
              cursorColor: AppColors.black,
              decoration: InputDecoration(
                hintText: 'Search name, phone or scheme',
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
      ),
    );
  }

  // ============================================================
  // TABS
  // ============================================================

  Widget _tabSection() {
    final selected = controller.selectedTab.value;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.black.withOpacity(0.08)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _tabButton(
                title: 'Today Due',
                selected: selected == 0,
                onTap: () => controller.changeTab(0),
              ),
            ),
            Expanded(
              child: _tabButton(
                title: 'Overdue',
                selected: selected == 1,
                onTap: () => controller.changeTab(1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabButton({
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: selected
              ? AppTextStyle.semiBold.copyWith(color: AppColors.black)
              : AppTextStyle.semiBold.copyWith(
                  color: AppColors.black.withOpacity(0.55),
                ),
        ),
      ),
    );
  }

  // ============================================================
  // LIST (groups are pre-built in the controller, then filtered)
  // ============================================================

  Widget _collectionList() {
    // Observes tab + groups + search query.
    final groups = controller.filteredGroups;
    final hasData = controller.currentGroups.isNotEmpty;
    final loading = controller.isCurrentTabLoading;

    // Spinner only when there is nothing to show yet.
    // On refresh / after payment the old list stays visible.
    if (!hasData && loading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    // Data exists but nothing matches the search.
    if (groups.isEmpty && controller.isSearching) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: _noResultsState(),
      );
    }

    if (groups.isEmpty) {
      return SliverFillRemaining(hasScrollBody: false, child: _emptyState());
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final group = groups[index];
        return Padding(
          key: ValueKey(group.key),
          padding: const EdgeInsets.only(bottom: 12),
          child: _groupCard(group),
        );
      }, childCount: groups.length),
    );
  }

  // ============================================================
  // GROUP CARD
  // ============================================================

  Widget _groupCard(EmiGroup group) {
    final items = group.items;
    final first = group.first;
    final pendingItems = group.pendingItems;
    final phone = (first.customerPhone ?? '').trim();

    // final first = group.first;
    final nominee = first.nomineeName?.trim() ?? '';

    final displayName = nominee.isNotEmpty
        ? '${first.customerName?.trim().isNotEmpty == true ? first.customerName!.trim() : 'Customer'} - $nominee'
        : (first.customerName?.trim().isNotEmpty == true
              ? first.customerName!.trim()
              : 'Customer');
    debugPrint('========== EMI NOMINEE DEBUG ==========');
    debugPrint('Customer: ${first.customerName}');
    debugPrint('Nominee: ${first.nomineeName}');
    debugPrint('Enrollment ID: ${first.enrollmentId}');
    debugPrint('=======================================');

    return GestureDetector(
      onTap: () async {
        Get.to(
          () => EmiEnrollmentDetailScreen(enrollmentId: first.enrollmentId!),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.black.withOpacity(0.08)),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withOpacity(0.035),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // CUSTOMER
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.20),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.semiBoldLarge,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.phone_outlined,
                            size: 14,
                            color: AppColors.black,
                          ),
                          const SizedBox(width: 5),
                          InkWell(
                            onTap: () => _callCustomer(phone),
                            borderRadius: BorderRadius.circular(4),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                phone.isEmpty ? 'No phone number' : phone,
                                style: AppTextStyle.regularSmall.copyWith(
                                  color: const Color(0xFF2563EB),
                                  decoration: phone.isEmpty
                                      ? TextDecoration.none
                                      : TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.category_outlined,
                            size: 14,
                            color: AppColors.black.withOpacity(0.55),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              first.schemeName ?? '-',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.regularSmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _statusBadge(
                  items.length > 1 ? '${items.length} weeks' : first.status,
                ),
              ],
            ),

            const SizedBox(height: 14),

            // TOTAL BALANCE (only when more than one week)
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
                        'Total Balance (${pendingItems.length} weeks)',
                        style: AppTextStyle.semiBold,
                      ),
                    ),
                    Text(
                      _money(group.totalBalance),
                      style: AppTextStyle.semiBoldLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // WEEK ROWS (first 3 only, unless expanded)
            Obx(() {
              final expanded = controller.expandedKeys.contains(group.key);
              final canCollapse = items.length > _previewWeeks;
              final visible = (!canCollapse || expanded)
                  ? items
                  : items.take(_previewWeeks).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...visible.map(_weekRow),
                  if (canCollapse)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => controller.toggleGroup(group.key),
                        child: Text(
                          expanded
                              ? 'Show less'
                              : 'Show all ${items.length} weeks',
                          style: AppTextStyle.semiBoldSmall.copyWith(
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            }),

            // ONE WHATSAPP REMINDER FOR ALL PENDING WEEKS
            const SizedBox(height: 2),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                onPressed: pendingItems.isEmpty
                    ? null
                    : () => _showWhatsAppReminder(pendingItems),
                icon: const Icon(Icons.chat_rounded, size: 19),
                label: Text(
                  pendingItems.length > 1
                      ? 'WhatsApp Reminder (${pendingItems.length} weeks)'
                      : 'WhatsApp Reminder',
                  style: AppTextStyle.button.copyWith(color: AppColors.black),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF168A45),
                  side: BorderSide(
                    color: const Color(0xFF168A45).withOpacity(0.55),
                  ),
                  disabledForegroundColor: AppColors.black.withOpacity(0.30),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // WEEK ROW
  // ============================================================

  Widget _weekRow(EmiInstallmentModel item) {
    final balance = item.balance;
    final days = _daysFromDue(item.dueDate);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.scaffold,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Week ${item.weekNo ?? '-'}',
                  style: AppTextStyle.semiBoldSmall,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Due ${_formatDate(item.dueDate)}',
                  style: AppTextStyle.regularSmall,
                ),
              ),
              if (days > 0)
                Text(
                  '$days day${days > 1 ? 's' : ''} overdue',
                  style: AppTextStyle.semiBoldSmall.copyWith(
                    color: const Color(0xFFC62828),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _miniAmount('EMI', item.amount ?? 0)),
              Expanded(child: _miniAmount('Paid', item.paidAmount ?? 0)),
              Expanded(child: _miniAmount('Balance', balance)),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: ElevatedButton.icon(
              onPressed: balance <= 0
                  ? null
                  : () => controller.collectPayment(item),
              icon: const Icon(Icons.payments_rounded, size: 18),
              label: Text(
                'Collect Week ${item.weekNo ?? ''}',
                style: AppTextStyle.button.copyWith(color: AppColors.black),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.black,
                disabledBackgroundColor: AppColors.white,
                disabledForegroundColor: AppColors.black.withOpacity(0.35),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniAmount(String title, double amount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTextStyle.regularSmall.copyWith(
            fontSize: 10,
            color: AppColors.black.withOpacity(0.45),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _money(amount),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.semiBold,
        ),
      ],
    );
  }

  // ============================================================
  // WHATSAPP REMINDER
  // ============================================================

  void _showWhatsAppReminder(List<EmiInstallmentModel> pendingItems) {
    if (pendingItems.isEmpty) return;

    final first = pendingItems.first;
    final phone = _cleanPhoneNumber(first.customerPhone ?? '');

    if (phone.isEmpty) {
      Get.snackbar(
        'WhatsApp Reminder',
        'Customer mobile number not available.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final customerName = first.customerName?.trim().isNotEmpty == true
        ? first.customerName!.trim()
        : 'Customer';

    final schemeName = first.schemeName ?? 'EMI';

    final totalBalance = pendingItems.fold<double>(
      0,
      (sum, e) => sum + e.balance,
    );

    final hasOverdue = pendingItems.any((e) => _daysFromDue(e.dueDate) > 0);

    final intro = pendingItems.length > 1
        ? 'This is a friendly reminder regarding your pending EMI payments.'
        : hasOverdue
        ? 'This is a friendly reminder regarding your pending EMI payment.'
        : 'This is a friendly reminder that your EMI payment is due today.';

    final closing = hasOverdue
        ? 'Kindly make the pending payment at your earliest convenience.'
        : 'Kindly make the payment today.';

    final weekLines = pendingItems
        .map((e) {
          final days = _daysFromDue(e.dueDate);

          final status = days > 0
              ? '⏰ Overdue $days day${days > 1 ? 's' : ''}'
              : '📅 Due today';

          return '▫️ Week ${e.weekNo ?? '-'}\n'
              '   Due Date: ${_formatDate(e.dueDate)}\n'
              '   EMI: ${_money(e.amount ?? 0)} | '
              'Paid: ${_money(e.paidAmount ?? 0)}\n'
              '   Balance: ${_money(e.balance)}\n'
              '   $status';
        })
        .join('\n\n');

    final message =
        '''🙏 Sri Murugan Chit

Dear $customerName,

$intro

📌 Scheme: $schemeName

$weekLines

💰 Total Balance Due: ${_money(totalBalance)}

$closing

Thank you.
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
            onPressed: Get.back,
            child: const Text('Cancel', style: AppTextStyle.semiBold),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Get.back();
              await _openWhatsApp(phone: phone, message: message);
            },
            icon: const Icon(Icons.chat_rounded, size: 18),
            label: const Text('Open WhatsApp', style: AppTextStyle.semiBold),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF168A45),
              foregroundColor: AppColors.white,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CALL CUSTOMER
  // ============================================================

  Future<void> _callCustomer(String phone) async {
    final value = phone.trim();

    if (value.isEmpty) {
      Get.snackbar(
        'Call Customer',
        'Customer mobile number not available.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final cleanedPhone = value.replaceAll(RegExp(r'[^0-9+]'), '');

    if (cleanedPhone.isEmpty || cleanedPhone == '+') {
      Get.snackbar(
        'Call Customer',
        'Customer mobile number is invalid.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    try {
      final uri = Uri(scheme: 'tel', path: cleanedPhone);
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened) {
        Get.snackbar(
          'Call Customer',
          'Unable to open the phone dialer.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Call Customer',
        'Unable to open the phone dialer.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _openWhatsApp({
    required String phone,
    required String message,
  }) async {
    try {
      final uri = Uri.parse(
        'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
      );
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) {
        Get.snackbar(
          'WhatsApp',
          'Unable to open WhatsApp.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      Get.snackbar(
        'WhatsApp',
        'Unable to open WhatsApp.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  String _cleanPhoneNumber(String phone) {
    var value = phone.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (value.startsWith('+91')) return value.substring(1);
    if (value.startsWith('91') && value.length == 12) return value;
    if (value.length == 10) return '91$value';
    return value.replaceFirst('+', '');
  }

  // positive = overdue, 0 = today, negative = upcoming
  int _daysFromDue(String? dueDate) {
    if (dueDate == null || dueDate.trim().isEmpty) return 0;

    try {
      final parsed = DateTime.parse(dueDate);
      final now = DateTime.now();

      return DateTime(
        now.year,
        now.month,
        now.day,
      ).difference(DateTime(parsed.year, parsed.month, parsed.day)).inDays;
    } catch (_) {
      return 0;
    }
  }

  // ============================================================
  // STATUS
  // ============================================================

  Widget _statusBadge(String? status) {
    final value = status ?? 'Pending';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(value, style: AppTextStyle.semiBoldSmall),
    );
  }

  // ============================================================
  // EMPTY STATES
  // ============================================================

  Widget _emptyState() {
    final isOverdue = controller.selectedTab.value == 1;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 72,
              width: 72,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.event_available_rounded,
                size: 36,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isOverdue ? 'No overdue EMI' : 'No EMI due today',
              style: AppTextStyle.semiBoldLarge,
            ),
            const SizedBox(height: 6),
            Text(
              isOverdue
                  ? 'There are no pending overdue EMI collections.'
                  : 'There are no EMI collections due today.',
              textAlign: TextAlign.center,
              style: AppTextStyle.regularSmall,
            ),
          ],
        ),
      ),
    );
  }

  /// Shown when a search is active but nothing matches.
  Widget _noResultsState() {
    final isOverdue = controller.selectedTab.value == 1;
    final tabName = isOverdue ? 'Overdue' : 'Today Due';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 72,
              width: 72,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 36,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 16),
            const Text('No results found', style: AppTextStyle.semiBoldLarge),
            const SizedBox(height: 6),
            Text(
              'No customer in "$tabName" matches '
              '"${controller.searchInput.value.trim()}".\n'
              'Try another name or phone number, or check the other tab.',
              textAlign: TextAlign.center,
              style: AppTextStyle.regularSmall,
            ),
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: controller.clearSearch,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: Text(
                'Clear search',
                style: AppTextStyle.semiBoldSmall.copyWith(
                  color: const Color(0xFF2563EB),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  String _money(double value) => '₹${value.toStringAsFixed(0)}';

  String _formatDate(String? value) {
    if (value == null || value.trim().isEmpty) return '-';

    try {
      final date = DateTime.parse(value);

      return '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/'
          '${date.year}';
    } catch (_) {
      return value;
    }
  }
}

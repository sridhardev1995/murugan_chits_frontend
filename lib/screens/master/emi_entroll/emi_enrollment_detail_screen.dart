import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:sri_murugan_chits/models/emi_entroll/emi_enrollment_model.dart';
import 'package:sri_murugan_chits/models/emi_entroll/emi_installment_model.dart';
import 'package:sri_murugan_chits/models/emi_entroll/emi_payment_model.dart';
import 'package:sri_murugan_chits/screens/master/emi_entroll/emi_enrollment_controller.dart';
import 'package:sri_murugan_chits/utils/colors/app_colors.dart';
import 'package:sri_murugan_chits/utils/colors/app_gradients.dart';
import 'package:sri_murugan_chits/utils/global/app_text_style.dart';
import 'package:sri_murugan_chits/utils/global/payment_receipt_widget.dart';
import 'package:url_launcher/url_launcher.dart';

// ================================================================
// SHARED HELPERS
// ================================================================

String _formatMoney(double? value) {
  return '₹${NumberFormat('#,##0.00').format(value ?? 0)}';
}

// ================================================================
// SCREEN
// ================================================================

class EmiEnrollmentDetailScreen extends StatefulWidget {
  final int enrollmentId;

  const EmiEnrollmentDetailScreen({super.key, required this.enrollmentId});

  @override
  State<EmiEnrollmentDetailScreen> createState() =>
      _EmiEnrollmentDetailScreenState();
}

class _EmiEnrollmentDetailScreenState extends State<EmiEnrollmentDetailScreen> {
  late final EmiEnrollmentController controller;

  // ==============================================================
  // BULK COLLECTION STATE
  // ==============================================================

  /// true while the user is picking multiple weeks
  final RxBool _selectionMode = false.obs;

  /// selected installment IDs
  final RxSet<int> _selectedIds = <int>{}.obs;

  /// Cash / UPI (backend supports only these for bulk)
  final RxString _bulkPaymentMode = 'Cash'.obs;

  @override
  void initState() {
    super.initState();

    controller = Get.find<EmiEnrollmentController>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        title: Text(
          'EMI Enrollment Details',
          style: AppTextStyle.semiBoldLarge,
        ),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.black,
        elevation: 0,
      ),

      // BULK COLLECT BAR (visible only in selection mode)
      bottomNavigationBar: _buildBulkBar(),

      body: Obx(() {
        if (controller.isDetailLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        final enrollment = controller.selectedEnrollment.value;

        if (enrollment == null) {
          return Center(
            child: Text(
              'Enrollment details not found',
              style: AppTextStyle.regular,
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            await _loadData();
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // CUSTOMER CARD
              _buildCustomerCard(enrollment),

              const SizedBox(height: 14),

              // CUSTOMER DETAILS
              _buildSectionCard(
                title: 'Customer Details',
                icon: Icons.person_outline,
                child: Column(
                  children: [
                    _infoRow('Customer Name', enrollment.customerName ?? '-'),
                    _infoRow('Phone', enrollment.customerPhone ?? '-'),
                    _infoRow('Customer ID', '${enrollment.customerId ?? '-'}'),
                    _infoRow('Enrollment ID', '${enrollment.id ?? '-'}'),
                    _infoRow(
                      'Nominee',
                      (enrollment.nomineeName?.trim().isNotEmpty ?? false)
                          ? enrollment.nomineeName!
                          : '-',
                      isLast: true,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _showNomineeDialog(enrollment),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit Nominee'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // EMI SUMMARY
              _buildEmiSummary(),

              const SizedBox(height: 14),

              // EMI PAYMENT SUMMARY
              _buildPaymentSummary(),

              const SizedBox(height: 14),

              // EMI WEEKLY SCHEDULE
              _buildEmiSchedule(enrollment),

              const SizedBox(height: 14),

              // STATUS ACTIONS
              _buildStatusActions(enrollment),

              const SizedBox(height: 30),
            ],
          ),
        );
      }),
    );
  }

  // ==============================================================
  // BULK: HELPERS
  // ==============================================================

  bool _isEnrollmentActive(EnrollmentModel enrollment) {
    final status = enrollment.status ?? '';
    return status != 'Closed' && status != 'Cancelled';
  }

  /// Installments that can still be collected
  List<EmiInstallmentModel> _pendingInstallments() {
    return controller.installments
        .where((e) => e.id != null && e.balance > 0)
        .toList();
  }

  /// Currently selected installments (sorted by week)
  List<EmiInstallmentModel> _selectedInstallments() {
    final list = controller.installments
        .where(
          (e) =>
              e.id != null && e.balance > 0 && _selectedIds.contains(e.id),
        )
        .toList();

    list.sort((a, b) => (a.weekNo ?? 0).compareTo(b.weekNo ?? 0));

    return list;
  }

  double _selectedTotal() {
    return _selectedInstallments().fold<double>(
      0,
      (sum, item) => sum + item.balance,
    );
  }

  void _enterSelectionMode() {
    _selectedIds.clear();
    _bulkPaymentMode.value = 'Cash';
    _selectionMode.value = true;
  }

  void _exitSelectionMode() {
    _selectedIds.clear();
    _selectionMode.value = false;
  }

  void _toggleSelection(EmiInstallmentModel emi) {
    final id = emi.id;
    if (id == null || emi.balance <= 0) return;

    if (_selectedIds.contains(id)) {
      _selectedIds.remove(id);
    } else {
      _selectedIds.add(id);
    }
  }

  void _selectAllPending() {
    final pending = _pendingInstallments();

    if (pending.isNotEmpty && _selectedIds.length == pending.length) {
      // everything already selected -> clear
      _selectedIds.clear();
      return;
    }

    _selectedIds
      ..clear()
      ..addAll(pending.map((e) => e.id!));
  }

  // ==============================================================
  // BULK: SUBMIT
  // ==============================================================

  Future<void> _submitBulk() async {
    if (controller.isPaymentLoading.value) return;

    final selected = _selectedInstallments();

    if (selected.isEmpty) {
      Get.snackbar(
        'Bulk Collect',
        'Select at least one EMI week',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final confirmed = await Get.dialog<bool>(
      _BulkConfirmDialog(
        installments: selected,
        paymentMode: _bulkPaymentMode.value,
      ),
    );

    if (confirmed != true) return;

    final success = await controller.bulkCollectEmis(
      enrollmentId: widget.enrollmentId,
      selectedInstallments: selected,
      paymentMode: _bulkPaymentMode.value,
    );

    if (success) {
      _exitSelectionMode();
    }
  }

  // ==============================================================
  // BULK: BOTTOM BAR
  // ==============================================================

  Widget _buildBulkBar() {
    return Obx(() {
      if (!_selectionMode.value) {
        return const SizedBox.shrink();
      }

      // touch observables so the bar rebuilds
      final count = _selectedIds.length;
      final mode = _bulkPaymentMode.value;
      final loading = controller.isPaymentLoading.value;

      // also rebuilds when the schedule changes
      controller.installments.length;

      final selected = _selectedInstallments();
      final total = _selectedTotal();

      return Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.10),
              blurRadius: 12,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // COUNT + TOTAL
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$count week${count == 1 ? '' : 's'} selected',
                            style: AppTextStyle.regularSmall.copyWith(
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _money(total),
                            style: AppTextStyle.semiBoldLarge,
                          ),
                        ],
                      ),
                    ),
                    if (selected.isNotEmpty)
                      Flexible(
                        child: Text(
                          selected
                              .map((e) => 'W${e.weekNo ?? '-'}')
                              .join(', '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: AppTextStyle.regularSmall.copyWith(
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 10),

                // PAYMENT MODE + COLLECT
                Row(
                  children: [
                    _bulkModeChip('Cash', Icons.money, mode == 'Cash'),
                    const SizedBox(width: 8),
                    _bulkModeChip('UPI', Icons.phone_android, mode == 'UPI'),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: (loading || count == 0) ? null : _submitBulk,
                        icon: loading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.payments_outlined, size: 18),
                        label: const Text('Collect'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.black,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _bulkModeChip(String title, IconData icon, bool selected) {
    return InkWell(
      onTap: () => _bulkPaymentMode.value = title,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withOpacity(0.18)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? const Color(0xFF8A7B00) : Colors.grey.shade600,
            ),
            const SizedBox(width: 5),
            Text(
              title,
              style: AppTextStyle.semiBoldSmall.copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  // ==============================================================
  // NOMINEE DIALOG
  // ==============================================================

  Future<void> _showNomineeDialog(EnrollmentModel enrollment) async {
    final result = await Get.dialog<String>(
      _NomineeDialog(initialName: enrollment.nomineeName ?? ''),
    );

    // null => cancel
    if (result == null || enrollment.id == null) return;

    await controller.updateNominee(
      enrollmentId: enrollment.id!,
      nomineeName: result,
    );
  }

  // ==============================================================
  // CUSTOMER CARD
  // ==============================================================

  Widget _buildCustomerCard(EnrollmentModel enrollment) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppGradients.primaryGradient,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.20),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person, color: AppColors.black, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  enrollment.customerName ?? 'Unknown Customer',
                  style: AppTextStyle.heading.copyWith(color: AppColors.black),
                ),
                const SizedBox(height: 5),
                Text(
                  enrollment.customerPhone ?? '',
                  style: AppTextStyle.regularSmall.copyWith(
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    enrollment.status ?? 'Unknown',
                    style: AppTextStyle.semiBoldSmall.copyWith(
                      color: AppColors.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // SECTION CARD
  // ==============================================================

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: const Color(0xFF8A7B00)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppTextStyle.semiBoldLarge)),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  // ==============================================================
  // INFO ROW
  // ==============================================================

  Widget _infoRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyle.regularSmall.copyWith(
                color: Colors.grey.shade600,
              ),
            ),
          ),
          const SizedBox(width: 15),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyle.semiBoldSmall,
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // EMI SUMMARY
  // ==============================================================

  Widget _buildEmiSummary() {
    return Obx(() {
      final summary = controller.emiSummary;

      final total = _toInt(summary['totalEmis']);
      final paid = _toInt(summary['paidEmis']);
      final collected = _toDouble(summary['totalCollected']);
      final balance = _toDouble(summary['balance']);
      final overdue = _toInt(summary['overdueEmis']);

      return _buildSectionCard(
        title: 'EMI Summary',
        icon: Icons.analytics_outlined,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _summaryBox(
                    'Total EMIs',
                    '$total',
                    Icons.calendar_month_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _summaryBox(
                    'Paid EMIs',
                    '$paid',
                    Icons.check_circle_outline,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _summaryBox(
                    'Collected',
                    _money(collected),
                    Icons.payments_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _summaryBox(
                    'Balance',
                    _money(balance),
                    Icons.account_balance_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _summaryBox(
              'Overdue EMIs',
              '$overdue',
              Icons.warning_amber_outlined,
              fullWidth: true,
            ),
          ],
        ),
      );
    });
  }

  // ==============================================================
  // PAYMENT SUMMARY
  // ==============================================================

  Widget _buildPaymentSummary() {
    return Obx(() {
      final total = controller.paymentTotal.value;
      final cash = controller.cashTotal.value;
      final upi = controller.upiTotal.value;

      return _buildSectionCard(
        title: 'Payment Summary',
        icon: Icons.payments_outlined,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _paymentSummaryBox(
                    title: 'Total Paid',
                    value: _money(total),
                    icon: Icons.account_balance_wallet,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _paymentSummaryBox(
                    title: 'Cash',
                    value: _money(cash),
                    icon: Icons.money,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _paymentSummaryBox(
                    title: 'UPI',
                    value: _money(upi),
                    icon: Icons.phone_android,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _paymentSummaryBox(
                    title: 'Transactions',
                    value: '${controller.paymentHistory.length}',
                    icon: Icons.receipt_long_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  _showAllPaymentHistory();
                },
                icon: const Icon(Icons.history),
                label: const Text('View Payment History'),
              ),
            ),
          ],
        ),
      );
    });
  }

  // ==============================================================
  // PAYMENT SUMMARY BOX
  // ==============================================================

  Widget _paymentSummaryBox({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: const Color(0xFF8A7B00)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyle.regularSmall.copyWith(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.semiBold,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // SUMMARY BOX
  // ==============================================================

  Widget _summaryBox(
    String title,
    String value,
    IconData icon, {
    bool fullWidth = false,
  }) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF8A7B00)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyle.regularSmall.copyWith(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.semiBold,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // EMI SCHEDULE
  // ==============================================================

  Widget _buildEmiSchedule(EnrollmentModel enrollment) {
    return Obx(() {
      final installments = controller.installments;
      final selecting = _selectionMode.value;
      final active = _isEnrollmentActive(enrollment);
      final hasPending = installments.any((e) => e.id != null && e.balance > 0);

      // touch the set so this Obx rebuilds on selection changes
      final selectedCount = _selectedIds.length;

      return _buildSectionCard(
        title: 'EMI Weekly Schedule',
        icon: Icons.view_week_outlined,
        child: controller.isScheduleLoading.value && installments.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            : installments.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'No EMI schedule found',
                  style: AppTextStyle.regular,
                ),
              )
            : Column(
                children: [
                  // BULK COLLECT TOOLBAR
                  if (active && hasPending)
                    selecting
                        ? _buildSelectionToolbar(selectedCount)
                        : _buildBulkStartButton(),

                  ...installments.map(_buildInstallmentCard),
                ],
              ),
      );
    });
  }

  // ==============================================================
  // BULK: START BUTTON
  // ==============================================================

  Widget _buildBulkStartButton() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: controller.isPaymentLoading.value
              ? null
              : _enterSelectionMode,
          icon: const Icon(Icons.checklist_rounded, size: 20),
          label: const Text('Bulk Collect (Multiple Weeks)'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.black,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // BULK: SELECTION TOOLBAR
  // ==============================================================

  Widget _buildSelectionToolbar(int selectedCount) {
    final pendingCount = _pendingInstallments().length;
    final allSelected = pendingCount > 0 && selectedCount == pendingCount;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Select weeks to collect',
              style: AppTextStyle.semiBoldSmall,
            ),
          ),
          TextButton(
            onPressed: _selectAllPending,
            child: Text(allSelected ? 'Clear' : 'Select All'),
          ),
          TextButton(
            onPressed: _exitSelectionMode,
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFFC62828)),
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // INSTALLMENT CARD
  // ==============================================================

  Widget _buildInstallmentCard(EmiInstallmentModel emi) {
    final amount = emi.amount ?? 0;
    final paid = emi.paidAmount ?? 0;
    final balance = emi.balance;

    final selecting = _selectionMode.value;
    final selectable = balance > 0 && emi.id != null;
    final selected = emi.id != null && _selectedIds.contains(emi.id);

    final Color borderColor = selected
        ? AppColors.primary
        : (emi.overdue && !emi.isPaid
              ? const Color(0xFFFFCDD2)
              : const Color(0xFFE5E7EB));

    final card = Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: selected
            ? AppColors.primary.withOpacity(0.08)
            : AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: selected ? 1.6 : 1),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // CHECKBOX (selection mode only)
              if (selecting) ...[
                SizedBox(
                  width: 28,
                  child: Checkbox(
                    value: selected,
                    activeColor: AppColors.primary,
                    checkColor: AppColors.black,
                    onChanged: selectable
                        ? (_) => _toggleSelection(emi)
                        : null,
                  ),
                ),
                const SizedBox(width: 6),
              ],

              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${emi.weekNo ?? '-'}',
                  style: AppTextStyle.semiBold.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF8A7B00),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Week ${emi.weekNo ?? '-'}',
                      style: AppTextStyle.semiBoldLarge,
                    ),
                    const SizedBox(height: 4),
                    _dueStatusLine(emi),
                  ],
                ),
              ),
              _statusChip(emi),
            ],
          ),

          const SizedBox(height: 12),

          const Divider(height: 1),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(child: _amountColumn('EMI', _money(amount))),
              Expanded(child: _amountColumn('Paid', _money(paid))),
              Expanded(child: _amountColumn('Balance', _money(balance))),
            ],
          ),

          // ACTION BUTTONS (hidden while selecting)
          if (!selecting) ...[
            if (balance > 0) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: controller.isPaymentLoading.value
                            ? null
                            : () => _showCollectDialog(emi),
                        icon: const Icon(Icons.payments_outlined, size: 18),
                        label: const Text('Collect'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.black,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () {
                        _showInstallmentHistory(emi);
                      },
                      child: const Icon(Icons.history, size: 20),
                    ),
                  ],
                ),
              ),

              // WHATSAPP REMINDER
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showWhatsAppReminder(emi),
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: const Text('WhatsApp Reminder'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF168A45),
                    side: BorderSide(
                      color: const Color(0xFF168A45).withOpacity(0.55),
                    ),
                  ),
                ),
              ),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _showInstallmentHistory(emi);
                    },
                    icon: const Icon(Icons.history),
                    label: const Text('View Payment History'),
                  ),
                ),
              ),
          ],
        ],
      ),
    );

    // In selection mode: tap anywhere on a pending card to toggle it.
    // Fully paid cards are dimmed and not selectable.
    if (selecting) {
      return Opacity(
        opacity: selectable ? 1 : 0.5,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: selectable ? () => _toggleSelection(emi) : null,
          child: card,
        ),
      );
    }

    return card;
  }

  // ==============================================================
  // WHATSAPP REMINDER
  //
  // 3 message types:
  //   - Overdue   (due date < today)
  //   - Due today (due date == today)
  //   - Upcoming  (due date > today)
  // ==============================================================

  void _showWhatsAppReminder(EmiInstallmentModel emi) {
    final enrollment = controller.selectedEnrollment.value;

    final phone = _cleanPhoneNumber(enrollment?.customerPhone ?? '');

    if (phone.isEmpty) {
      Get.snackbar(
        'WhatsApp Reminder',
        'Customer mobile number not available.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final customerName = (enrollment?.customerName?.trim().isNotEmpty ?? false)
        ? enrollment!.customerName!.trim()
        : 'Customer';

    final schemeName = (enrollment?.schemeName?.trim().isNotEmpty ?? false)
        ? enrollment!.schemeName!.trim()
        : 'EMI';

    final weekText = emi.weekNo != null ? 'EMI Week ${emi.weekNo}' : 'EMI';
    final dueDateText = _formatDate(emi.dueDate);
    final balance = emi.balance;

    // Days overdue (positive = overdue, 0 = today, negative = upcoming)
    int diffDays = 0;

    try {
      if (emi.dueDate != null && emi.dueDate!.isNotEmpty) {
        final due = DateTime.parse(emi.dueDate!);
        final now = DateTime.now();

        diffDays = DateTime(now.year, now.month, now.day)
            .difference(DateTime(due.year, due.month, due.day))
            .inDays;
      }
    } catch (_) {}

    final String message;

    if (diffDays > 0) {
      // OVERDUE
      message = '''🙏 Sri Murugan Chit

Dear $customerName,

This is a friendly reminder regarding your pending EMI payment.

📌 Scheme: $schemeName
📅 Installment: $weekText
📆 Due Date: $dueDateText

💰 EMI Amount: ${_money(emi.amount)}
💵 Amount Paid: ${_money(emi.paidAmount)}
⚠️ Balance Due: ${_money(balance)}
⏰ Overdue: $diffDays day${diffDays > 1 ? 's' : ''}

Kindly make the pending payment at your earliest convenience.

Thank you.
Sri Murugan Chit''';
    } else if (diffDays == 0) {
      // DUE TODAY
      message = '''🙏 Sri Murugan Chit

Dear $customerName,

This is a friendly reminder that your EMI payment is due today.

📌 Scheme: $schemeName
📅 Installment: $weekText
📆 Due Date: $dueDateText

💰 EMI Amount: ${_money(emi.amount)}
💵 Amount Paid: ${_money(emi.paidAmount)}
⚠️ Balance Due: ${_money(balance)}

Kindly make the payment today.

Thank you.
Sri Murugan Chit''';
    } else {
      // UPCOMING
      message = '''🙏 Sri Murugan Chit

Dear $customerName,

This is a friendly reminder about your upcoming EMI payment.

📌 Scheme: $schemeName
📅 Installment: $weekText
📆 Due Date: $dueDateText

💰 EMI Amount: ${_money(emi.amount)}
💵 Amount Paid: ${_money(emi.paidAmount)}
⚠️ Balance Due: ${_money(balance)}

Kindly make the payment on or before the due date.

Thank you.
Sri Murugan Chit''';
    }

    Get.dialog(
      AlertDialog(
        backgroundColor: AppColors.white,
        title: Text(
          'WhatsApp Reminder',
          style: AppTextStyle.semiBoldLarge,
        ),
        content: SingleChildScrollView(
          child: Text(message, style: AppTextStyle.regular),
        ),
        actions: [
          TextButton(
            onPressed: Get.back,
            child: Text('Cancel', style: AppTextStyle.semiBold),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Get.back();
              await _openWhatsApp(phone: phone, message: message);
            },
            icon: const Icon(Icons.chat_rounded, size: 18),
            label: Text('Open WhatsApp', style: AppTextStyle.semiBold),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF168A45),
              foregroundColor: AppColors.white,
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

      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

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
    final value = phone.trim().replaceAll(RegExp(r'[^0-9+]'), '');

    if (value.startsWith('+91')) return value.substring(1);
    if (value.startsWith('91') && value.length == 12) return value;
    if (value.length == 10) return '91$value';

    return value.replaceFirst('+', '');
  }

  // ==============================================================
  // DUE STATUS
  // ==============================================================

  Widget _dueStatusLine(EmiInstallmentModel emi) {
    DateTime? dueDate;

    try {
      dueDate = (emi.dueDate != null && emi.dueDate!.isNotEmpty)
          ? DateTime.parse(emi.dueDate!)
          : null;
    } catch (_) {}

    // PAID
    if (emi.isPaid) {
      DateTime? paidDate;

      try {
        paidDate = (emi.paidDate != null && emi.paidDate!.isNotEmpty)
            ? DateTime.parse(emi.paidDate!)
            : null;
      } catch (_) {}

      if (dueDate != null && paidDate != null) {
        final diff = DateTime(
          paidDate.year,
          paidDate.month,
          paidDate.day,
        ).difference(DateTime(dueDate.year, dueDate.month, dueDate.day)).inDays;

        if (diff <= 0) {
          return _statusLine(
            icon: Icons.check_circle_outline,
            text:
                'Due ${_formatDate(emi.dueDate)} · '
                'Paid ${_formatDate(emi.paidDate)}',
            color: const Color(0xFF2E7D32),
          );
        }

        return _statusLine(
          icon: Icons.error_outline,
          text:
              'Due ${_formatDate(emi.dueDate)} · '
              'Paid ${_formatDate(emi.paidDate)} '
              '($diff day${diff > 1 ? 's' : ''} late)',
          color: const Color(0xFFC62828),
        );
      }

      return _statusLine(
        icon: Icons.check_circle_outline,
        text: 'Paid · ${_formatDate(emi.paidDate)}',
        color: const Color(0xFF2E7D32),
      );
    }

    // NOT PAID
    if (dueDate != null) {
      final today = DateTime.now();

      final diff = DateTime(
        today.year,
        today.month,
        today.day,
      ).difference(DateTime(dueDate.year, dueDate.month, dueDate.day)).inDays;

      if (diff > 0) {
        return _statusLine(
          icon: Icons.warning_amber_outlined,
          text:
              'Overdue by $diff day${diff > 1 ? 's' : ''} · '
              'Due ${_formatDate(emi.dueDate)}',
          color: const Color(0xFFC62828),
        );
      }

      return _statusLine(
        icon: Icons.event_outlined,
        text: 'Due ${_formatDate(emi.dueDate)}',
        color: Colors.grey.shade600,
      );
    }

    return _statusLine(
      icon: Icons.event_outlined,
      text: 'Due date not set',
      color: Colors.grey.shade500,
    );
  }

  // ==============================================================
  // STATUS LINE
  // ==============================================================

  Widget _statusLine({
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.semiBoldSmall.copyWith(
              color: color,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  // ==============================================================
  // AMOUNT COLUMN
  // ==============================================================

  Widget _amountColumn(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: AppTextStyle.regularSmall.copyWith(
          fontSize: 11,
          color: Colors.grey.shade600,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        value,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.semiBold.copyWith(fontSize: 12),
      ),
    ],
  );

  // ==============================================================
  // STATUS CHIP
  // ==============================================================

  Widget _statusChip(EmiInstallmentModel emi) {
    String text = emi.status ?? 'Pending';

    Color bg = const Color(0xFFFFF3E0);
    Color fg = const Color(0xFFE65100);

    if (emi.overdue && !emi.isPaid) {
      text = 'Overdue';
      bg = const Color(0xFFFFEBEE);
      fg = const Color(0xFFC62828);
    } else if (emi.isPaid) {
      text = 'Paid';
      bg = const Color(0xFFE8F5E9);
      fg = const Color(0xFF2E7D32);
    } else if (emi.isPartial) {
      text = 'Partial';
      bg = const Color(0xFFFFF8E1);
      fg = const Color(0xFFF57F17);
    }

    return Container(
      constraints: const BoxConstraints(maxWidth: 70),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        maxLines: 2,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle.semiBoldSmall.copyWith(color: fg, fontSize: 10),
      ),
    );
  }

  // ==============================================================
  // COLLECT PAYMENT + RECEIPT
  // ==============================================================

  Future<void> _showCollectDialog(EmiInstallmentModel emi) async {
    final result = await Get.dialog<_CollectResult>(
      _CollectPaymentDialog(emi: emi),
    );

    if (result == null) return;

    // The controller saves the payment, reloads the server history and shows
    // the receipt using the receipt number returned by the backend.
    final bool success;

    if (result.isSplit) {
      success = await controller.collectSplitPayment(
        installment: emi,
        payments: result.payments,
        status: result.status,
      );
    } else {
      success = await controller.collectInstallment(
        installment: emi,
        amount: result.amount,
        status: result.status,
        paymentMode: result.paymentMode,
      );
    }

    if (!success) return;

    // On success the controller has already refreshed payment history,
    // installment schedule and enrollment details from the backend.
  }

  // ==============================================================
  // SHOW RECEIPT (uses PaymentReceiptWidget - has Share button)
  // ==============================================================

  void _showReceipt({
    String? receiptNumber,
    String? customerName,
    String? customerCode,
    String? installmentLabel,
    String? paidAmount,
    String? paymentMode,
    Map<String, String>? paymentBreakdown,
    List<String>? coveredWeeks,
    String? paymentDate,
    DateTime? paymentDateTime,
    String? remainingBalance,
    String? phoneNumber,
  }) {
    Get.dialog(
      Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PaymentReceiptWidget(
                receiptNumber: receiptNumber,
                customerName: customerName,
                customerCode: customerCode,
                schemeType: 'EMI',
                installmentLabel: installmentLabel,
                paidAmount: paidAmount,
                paymentMode: paymentMode,
                paymentBreakdown: paymentBreakdown,
                coveredWeeks: coveredWeeks,
                paymentDate: paymentDate,
                paymentDateTime: paymentDateTime,
                remainingBalance: remainingBalance,
                phoneNumber: phoneNumber,
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: Get.back,
                child: const Text(
                  'Close',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // SHARE RECEIPT FROM HISTORY
  //
  // A bulk / split payment is stored as many rows with ONE receipt
  // number. The backend sends receipt_total / receipt_weeks /
  // receipt_modes, so the receipt shows ALL weeks and ALL modes.
  // ==============================================================

  void _shareHistoryReceipt(
    EmiPaymentModel payment,
    EmiInstallmentModel? installment,
    String receiptLabel,
  ) {
    final enrollment = controller.selectedEnrollment.value;

    // WEEKS covered by this receipt
    final weekNumbers = (payment.receiptWeeks ?? '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final weekLabels = weekNumbers.isNotEmpty
        ? weekNumbers.map((w) => 'Week $w').toList()
        : [
            installment != null
                ? 'Week ${installment.weekNo ?? '-'}'
                : 'EMI Payment',
          ];

    // MODES of this receipt -> {"Cash": 1000, "UPI": 800}
    final modeTotals = <String, double>{};

    for (final part in (payment.receiptModes ?? '').split(',')) {
      final pieces = part.split(':');
      if (pieces.length != 2) continue;

      final mode = pieces[0].trim();
      final amt = double.tryParse(pieces[1].trim()) ?? 0;

      if (mode.isEmpty) continue;

      modeTotals[mode] = (modeTotals[mode] ?? 0) + amt;
    }

    if (modeTotals.isEmpty && payment.paymentMode != null) {
      modeTotals[payment.paymentMode!] = payment.amount ?? 0;
    }

    // REAL payment time: created_at first, then payment_date
    final realTime = DateTime.tryParse(
      payment.createdAt ?? payment.paymentDate ?? '',
    );

    _showReceipt(
      receiptNumber: receiptLabel,
      customerName: enrollment?.customerName,
      customerCode: '${enrollment?.customerId ?? '-'}',
      installmentLabel: weekLabels.join(', '),
      coveredWeeks: weekLabels.length > 1 ? weekLabels : null,
      paidAmount: _money(payment.receiptTotal ?? payment.amount),
      paymentMode: modeTotals.keys.join(' + '),
      paymentBreakdown: {
        for (final e in modeTotals.entries) e.key: _money(e.value),
      },
      paymentDate: _formatDateTime(payment.createdAt ?? payment.paymentDate),
      paymentDateTime: realTime,
      remainingBalance: _money(_toDouble(controller.emiSummary['balance'])),
      phoneNumber: _cleanPhoneNumber(enrollment?.customerPhone ?? ''),
    );
  }

  // ==============================================================
  // INSTALLMENT PAYMENT HISTORY
  // ==============================================================

  Future<void> _showInstallmentHistory(EmiInstallmentModel emi) async {
    if (emi.id == null) {
      return;
    }

    await controller.loadPaymentHistory(emi.id!);

    Get.dialog(
      _paymentHistoryDialog(
        title: 'Week ${emi.weekNo ?? '-'} Payment History',
        installment: emi,
      ),
    );
  }

  // ==============================================================
  // ALL PAYMENT HISTORY
  // ==============================================================

  void _showAllPaymentHistory() {
    Get.dialog(
      _paymentHistoryDialog(title: 'Payment History', installment: null),
    );
  }

  // ==============================================================
  // PAYMENT HISTORY DIALOG
  // ==============================================================

  Widget _paymentHistoryDialog({
    required String title,
    required EmiInstallmentModel? installment,
  }) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 700),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: AppTextStyle.semiBoldLarge),
                  ),
                  IconButton(
                    onPressed: Get.back,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),

              const Divider(),

              Obx(() {
                if (controller.isPaymentLoading.value) {
                  return const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final history = controller.paymentHistory;

                if (history.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(30),
                    child: Center(
                      child: Text(
                        'No payment history found',
                        style: AppTextStyle.regular,
                      ),
                    ),
                  );
                }

                return Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: history.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final payment = history[index];

                      return _paymentHistoryItem(payment, installment);
                    },
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // PAYMENT HISTORY ITEM (with Share Receipt + Reverse)
  // ==============================================================

  Widget _paymentHistoryItem(
    EmiPaymentModel payment,
    EmiInstallmentModel? installment,
  ) {
    final isReversed = payment.isReversed;
    final receiptLabel = (payment.receiptNumber?.trim().isNotEmpty ?? false)
        ? payment.receiptNumber!.trim()
        : 'Not available';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isReversed
                  ? const Color(0xFFFFEBEE)
                  : payment.isCash
                  ? const Color(0xFFE8F5E9)
                  : const Color(0xFFE3F2FD),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              payment.isCash ? Icons.money : Icons.phone_android,
              size: 20,
              color: isReversed
                  ? const Color(0xFFC62828)
                  : payment.isCash
                  ? const Color(0xFF2E7D32)
                  : const Color(0xFF1565C0),
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        payment.paymentMode ?? '-',
                        style: AppTextStyle.semiBoldSmall,
                      ),
                    ),
                    Text(_money(payment.amount), style: AppTextStyle.semiBold),
                  ],
                ),

                const SizedBox(height: 4),

                Text(
                  _formatDateTime(payment.createdAt ?? payment.paymentDate),
                  style: AppTextStyle.regularSmall.copyWith(
                    color: Colors.grey.shade600,
                  ),
                ),

                const SizedBox(height: 3),
                Text(
                  'Receipt: $receiptLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.regularSmall.copyWith(
                    color: Colors.grey.shade700,
                    fontSize: 11,
                  ),
                ),

                const SizedBox(height: 4),

                Row(
                  children: [
                    _paymentStatusChip(payment.status ?? '-'),
                    if (payment.reversedByUsername != null) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'By ${payment.reversedByUsername}',
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.regularSmall.copyWith(
                            fontSize: 10,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),

                if (payment.reversalReason != null &&
                    payment.reversalReason!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Reason: ${payment.reversalReason}',
                    style: AppTextStyle.regularSmall.copyWith(
                      fontSize: 10,
                      color: Colors.red.shade700,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // SHARE RECEIPT (opens customer's WhatsApp chat directly)
          if (!isReversed)
            IconButton(
              tooltip: 'Send Receipt on WhatsApp',
              onPressed: () =>
                  _shareHistoryReceipt(payment, installment, receiptLabel),
              icon: const Icon(Icons.share, color: Color(0xFF168A45)),
            ),

          // REVERSE
          if (!isReversed)
            IconButton(
              tooltip: 'Reverse Payment',
              onPressed: () {
                _confirmReversePayment(payment, installment);
              },
              icon: const Icon(Icons.undo, color: Color(0xFFC62828)),
            ),
        ],
      ),
    );
  }

  // ==============================================================
  // PAYMENT STATUS CHIP
  // ==============================================================

  Widget _paymentStatusChip(String status) {
    final reversed = status.trim().toLowerCase() == 'reversed';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: reversed ? const Color(0xFFFFEBEE) : const Color(0xFFE8F5E9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: AppTextStyle.semiBoldSmall.copyWith(
          fontSize: 9,
          color: reversed ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
        ),
      ),
    );
  }

  // ==============================================================
  // CONFIRM REVERSE PAYMENT
  // ==============================================================

  Future<void> _confirmReversePayment(
    EmiPaymentModel payment,
    EmiInstallmentModel? installment,
  ) async {
    if (payment.id == null) {
      return;
    }

    if (installment?.id == null) {
      Get.snackbar('Error', 'Installment not found');
      return;
    }

    final reason = await Get.dialog<String>(
      _ReversePaymentDialog(payment: payment),
    );

    // null => cancelled
    if (reason == null) {
      return;
    }

    final success = await controller.reversePayment(
      paymentId: payment.id!,
      installmentId: installment!.id!,
      reason: reason.isEmpty ? 'Payment reversed by admin' : reason,
    );

    if (success) {
      // Refresh payment history
      await controller.loadPaymentHistory(installment.id!);
    }
  }

  // ==============================================================
  // LOAD DATA
  // ==============================================================

  Future<void> _loadData() async {
    await controller.loadEnrollmentDetail(widget.enrollmentId);

    await controller.loadEnrollmentSchedule(widget.enrollmentId);

    // Load first available payment history
    // so payment summary is visible.
    if (controller.installments.isNotEmpty) {
      final firstInstallment = controller.installments.first;

      if (firstInstallment.id != null) {
        await controller.loadPaymentHistory(firstInstallment.id!);
      }
    }
  }

  // ==============================================================
  // STATUS ACTIONS
  // ==============================================================

  Widget _buildStatusActions(EnrollmentModel enrollment) {
    final status = enrollment.status ?? '';

    if (status == 'Closed' || status == 'Cancelled') {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Enrollment Actions', style: AppTextStyle.semiBoldLarge),
          const SizedBox(height: 12),
          Row(
            children: [
              if (status != 'Closed')
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _confirmStatus(enrollment, 'Closed');
                    },
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Close'),
                  ),
                ),
              if (status != 'Closed' && status != 'Cancelled')
                const SizedBox(width: 10),
              if (status != 'Cancelled')
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      _confirmStatus(enrollment, 'Cancelled');
                    },
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // CONFIRM STATUS
  // ==============================================================

  void _confirmStatus(EnrollmentModel enrollment, String status) {
    Get.dialog(
      AlertDialog(
        title: Text('$status Enrollment?', style: AppTextStyle.semiBoldLarge),
        content: Text(
          'Are you sure you want to mark this enrollment as $status?',
          style: AppTextStyle.regular,
        ),
        actions: [
          TextButton(onPressed: Get.back, child: const Text('No')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.black,
            ),
            onPressed: () async {
              Get.back();

              await controller.changeEnrollmentStatus(
                enrollmentId: enrollment.id!,
                status: status,
              );
            },
            child: const Text('Yes'),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // INT PARSER
  // ==============================================================

  int _toInt(dynamic value) {
    if (value == null) {
      return 0;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value.toString()) ?? 0;
  }

  // ==============================================================
  // DOUBLE PARSER
  // ==============================================================

  double _toDouble(dynamic value) {
    if (value == null) {
      return 0;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString()) ?? 0;
  }

  // ==============================================================
  // MONEY
  // ==============================================================

  String _money(double? value) => _formatMoney(value);

  // ==============================================================
  // DATE
  // ==============================================================

  String _formatDate(String? value) {
    if (value == null || value.isEmpty) {
      return '-';
    }

    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(value));
    } catch (_) {
      return value;
    }
  }

  // ==============================================================
  // DATE TIME
  // ==============================================================

  String _formatDateTime(String? value) {
    if (value == null || value.isEmpty) {
      return '-';
    }

    try {
      return DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.parse(value));
    } catch (_) {
      return value;
    }
  }
}

// ================================================================
// BULK CONFIRM DIALOG
// Returns true when the admin confirms, otherwise null / false.
// ================================================================

class _BulkConfirmDialog extends StatelessWidget {
  final List<EmiInstallmentModel> installments;
  final String paymentMode;

  const _BulkConfirmDialog({
    required this.installments,
    required this.paymentMode,
  });

  @override
  Widget build(BuildContext context) {
    final total = installments.fold<double>(
      0,
      (sum, item) => sum + item.balance,
    );

    return AlertDialog(
      title: Text('Confirm Bulk Collection', style: AppTextStyle.semiBoldLarge),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The full remaining balance of each selected week will be '
              'collected under ONE receipt.',
              style: AppTextStyle.regularSmall.copyWith(
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  itemCount: installments.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = installments[index];

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Week ${item.weekNo ?? '-'}',
                            style: AppTextStyle.regular,
                          ),
                          Text(
                            _formatMoney(item.balance),
                            style: AppTextStyle.semiBold,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Payment Mode', style: AppTextStyle.regular),
                Text(paymentMode, style: AppTextStyle.semiBold),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total Amount', style: AppTextStyle.semiBoldLarge),
                Text(_formatMoney(total), style: AppTextStyle.semiBoldLarge),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.black,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Confirm & Collect'),
        ),
      ],
    );
  }
}

// ================================================================
// COLLECT PAYMENT DIALOG (own StatefulWidget)
// ================================================================

class _CollectResult {
  final bool isSplit;
  final double amount;
  final String status;
  final String paymentMode;
  final List<Map<String, dynamic>> payments;

  const _CollectResult({
    required this.isSplit,
    required this.status,
    this.amount = 0,
    this.paymentMode = 'Cash',
    this.payments = const [],
  });
}

class _CollectPaymentDialog extends StatefulWidget {
  final EmiInstallmentModel emi;

  const _CollectPaymentDialog({required this.emi});

  @override
  State<_CollectPaymentDialog> createState() => _CollectPaymentDialogState();
}

class _CollectPaymentDialogState extends State<_CollectPaymentDialog> {
  late final TextEditingController _amountController;
  late final TextEditingController _cashController;
  late final TextEditingController _upiController;

  String _selectedStatus = 'Paid';
  String _paymentType = 'Cash';

  @override
  void initState() {
    super.initState();

    _amountController = TextEditingController(
      text: widget.emi.balance.toStringAsFixed(2),
    );
    _cashController = TextEditingController();
    _upiController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _cashController.dispose();
    _upiController.dispose();
    super.dispose();
  }

  double _parseDouble(String value) {
    return double.tryParse(value.trim()) ?? 0;
  }

  String _money(double? value) => _formatMoney(value);

  void _submit() {
    final balance = widget.emi.balance;

    // NORMAL PAYMENT
    if (_paymentType != 'Split') {
      final amount = _parseDouble(_amountController.text);

      if (amount <= 0) {
        Get.snackbar('Validation', 'Enter a valid paid amount');
        return;
      }

      if (amount > balance) {
        Get.snackbar('Validation', 'Payment cannot exceed balance');
        return;
      }

      if (_selectedStatus == 'Paid' && amount != balance) {
        Get.snackbar(
          'Validation',
          'For Paid status, full balance ${_money(balance)} is required',
        );
        return;
      }

      if (_selectedStatus == 'Partial' && amount >= balance) {
        Get.snackbar(
          'Validation',
          'Use Paid status when full balance is collected',
        );
        return;
      }

      Navigator.of(context).pop(
        _CollectResult(
          isSplit: false,
          amount: amount,
          status: _selectedStatus,
          paymentMode: _paymentType,
        ),
      );
      return;
    }

    // SPLIT PAYMENT
    final cash = _parseDouble(_cashController.text);
    final upi = _parseDouble(_upiController.text);
    final splitTotal = cash + upi;

    if (cash <= 0 && upi <= 0) {
      Get.snackbar('Validation', 'Enter Cash or UPI amount');
      return;
    }

    if (splitTotal > balance) {
      Get.snackbar('Validation', 'Split payment cannot exceed balance');
      return;
    }

    if (_selectedStatus == 'Paid' && splitTotal != balance) {
      Get.snackbar(
        'Validation',
        'For Paid status, Cash + UPI must equal ${_money(balance)}',
      );
      return;
    }

    if (_selectedStatus == 'Partial' && splitTotal >= balance) {
      Get.snackbar(
        'Validation',
        'Use Paid status when full balance is collected',
      );
      return;
    }

    final payments = <Map<String, dynamic>>[];

    if (cash > 0) {
      payments.add({'amount': cash, 'paymentMode': 'Cash'});
    }

    if (upi > 0) {
      payments.add({'amount': upi, 'paymentMode': 'UPI'});
    }

    Navigator.of(context).pop(
      _CollectResult(
        isSplit: true,
        status: _selectedStatus,
        payments: payments,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final emi = widget.emi;
    final balance = emi.balance;

    return AlertDialog(
      title: Text(
        'Collect Week ${emi.weekNo ?? '-'}',
        style: AppTextStyle.semiBoldLarge,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogInfoRow('EMI Amount', _money(emi.amount)),
            const SizedBox(height: 8),
            _dialogInfoRow('Already Paid', _money(emi.paidAmount)),
            const SizedBox(height: 8),
            _dialogInfoRow('Balance', _money(balance)),

            const SizedBox(height: 16),

            // PAYMENT TYPE
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Payment Type', style: AppTextStyle.semiBoldSmall),
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: _paymentTypeButton(
                    title: 'Cash',
                    icon: Icons.money,
                    selected: _paymentType == 'Cash',
                    onTap: () => setState(() => _paymentType = 'Cash'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _paymentTypeButton(
                    title: 'UPI',
                    icon: Icons.phone_android,
                    selected: _paymentType == 'UPI',
                    onTap: () => setState(() => _paymentType = 'UPI'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _paymentTypeButton(
                    title: 'Split',
                    icon: Icons.call_split,
                    selected: _paymentType == 'Split',
                    onTap: () => setState(() => _paymentType = 'Split'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // NORMAL PAYMENT
            if (_paymentType != 'Split')
              TextField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Paid Amount',
                  prefixText: '₹ ',
                  border: const OutlineInputBorder(),
                  helperText: 'Maximum ${_money(balance)}',
                ),
              ),

            // SPLIT PAYMENT
            if (_paymentType == 'Split') ...[
              TextField(
                controller: _cashController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Cash Amount',
                  prefixText: '₹ ',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),

              const SizedBox(height: 10),

              TextField(
                controller: _upiController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'UPI Amount',
                  prefixText: '₹ ',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),

              const SizedBox(height: 10),

              _splitTotalBox(
                cash: _parseDouble(_cashController.text),
                upi: _parseDouble(_upiController.text),
                balance: balance,
              ),
            ],

            const SizedBox(height: 14),

            // STATUS
            DropdownButtonFormField<String>(
              initialValue: _selectedStatus,
              decoration: const InputDecoration(
                labelText: 'Status',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'Paid', child: Text('Paid')),
                DropdownMenuItem(value: 'Partial', child: Text('Partial')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _selectedStatus = value;
                  });
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.black,
          ),
          onPressed: _submit,
          child: const Text('Collect'),
        ),
      ],
    );
  }

  // ==============================================================
  // PAYMENT TYPE BUTTON
  // ==============================================================

  Widget _paymentTypeButton({
    required String title,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withOpacity(0.18)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? const Color(0xFF8A7B00) : Colors.grey.shade600,
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: AppTextStyle.semiBoldSmall.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  // ==============================================================
  // SPLIT TOTAL
  // ==============================================================

  Widget _splitTotalBox({
    required double cash,
    required double upi,
    required double balance,
  }) {
    final total = cash + upi;
    final remaining = balance - total;
    final valid = total > 0 && total <= balance;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: valid ? const Color(0xFFF1F8E9) : const Color(0xFFFFEBEE),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: valid ? const Color(0xFFC5E1A5) : const Color(0xFFFFCDD2),
        ),
      ),
      child: Column(
        children: [
          _dialogInfoRow('Cash', _money(cash)),
          const SizedBox(height: 5),
          _dialogInfoRow('UPI', _money(upi)),
          const Divider(),
          _dialogInfoRow('Total', _money(total)),
          const SizedBox(height: 5),
          _dialogInfoRow('Remaining', _money(remaining < 0 ? 0 : remaining)),
        ],
      ),
    );
  }

  // ==============================================================
  // DIALOG INFO ROW
  // ==============================================================

  Widget _dialogInfoRow(String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        label,
        style: AppTextStyle.regular.copyWith(color: Colors.grey.shade600),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: AppTextStyle.semiBold,
        ),
      ),
    ],
  );
}

// ================================================================
// REVERSE PAYMENT DIALOG (own StatefulWidget)
// Returns the trimmed reason string, or null when cancelled.
// ================================================================

class _ReversePaymentDialog extends StatefulWidget {
  final EmiPaymentModel payment;

  const _ReversePaymentDialog({required this.payment});

  @override
  State<_ReversePaymentDialog> createState() => _ReversePaymentDialogState();
}

class _ReversePaymentDialogState extends State<_ReversePaymentDialog> {
  late final TextEditingController _reasonController;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;

    return AlertDialog(
      title: Text('Reverse Payment?', style: AppTextStyle.semiBoldLarge),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Amount: ${_formatMoney(payment.amount)}',
            style: AppTextStyle.semiBoldSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Mode: ${payment.paymentMode ?? '-'}',
            style: AppTextStyle.regularSmall,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _reasonController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Reversal Reason',
              hintText: 'Enter reason',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFC62828),
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            Navigator.of(context).pop(_reasonController.text.trim());
          },
          child: const Text('Reverse'),
        ),
      ],
    );
  }
}

// ================================================================
// NOMINEE DIALOG
// ================================================================

class _NomineeDialog extends StatefulWidget {
  final String initialName;

  const _NomineeDialog({required this.initialName});

  @override
  State<_NomineeDialog> createState() => _NomineeDialogState();
}

class _NomineeDialogState extends State<_NomineeDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Nominee Name', style: AppTextStyle.semiBoldLarge),
      content: TextField(
        controller: _controller,
        maxLength: 150,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Nominee Name',
          hintText: 'Leave empty to remove nominee',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.black,
          ),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:sri_murugan_chits/models/emi_entroll/emi_enrollment_model.dart';
import 'package:sri_murugan_chits/screens/master/emi_entroll/emi_enrollment_controller.dart';
import 'package:sri_murugan_chits/screens/master/emi_entroll/emi_enrollment_detail_screen.dart';
import 'package:sri_murugan_chits/screens/master/emi_entroll/emi_enrollment_screen.dart';
import 'package:sri_murugan_chits/utils/colors/app_colors.dart';
import 'package:sri_murugan_chits/utils/global/app_text_style.dart';

// Created once (building NumberFormat / DateFormat per row is slow).
final NumberFormat _amountFormat = NumberFormat('#,##0');
final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

class EmiEnrollmentListScreen extends StatelessWidget {
  const EmiEnrollmentListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Get.put(EmiEnrollmentController()) created a brand new controller
    // object (5 TextEditingControllers + Dio) on every build, then threw it
    // away. Only create it when it is really missing.
    final controller = Get.isRegistered<EmiEnrollmentController>()
        ? Get.find<EmiEnrollmentController>()
        : Get.put(EmiEnrollmentController());

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.black,
        onPressed: () {
          Get.to(() => const AddEnrollmentScreen());
        },
        child: const Icon(Icons.add, size: 28),
      ),
      appBar: AppBar(
        title: Text(
          'EMI Enrollments',
          style: AppTextStyle.semiBoldLarge,
        ),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.black,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () {
              Get.toNamed('/customer');
            },
            icon: const Icon(Icons.emoji_people),
          ),
        ],
      ),
      body: Column(
        children: [
          // ======================================================
          // SEARCH + FILTER
          // ======================================================
          Container(
            color: AppColors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              children: [
                TextField(
                  controller: controller.searchController,
                  onChanged: controller.onSearchChanged,
                  textInputAction: TextInputAction.search,
                  style: AppTextStyle.regular,
                  decoration: InputDecoration(
                    hintText: 'Search customer, nominee, phone, scheme or ID...',
                    hintStyle: AppTextStyle.regular.copyWith(
                      color: Colors.grey.shade500,
                    ),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: Obx(() {
                      if (controller.searchText.value.isEmpty) {
                        return const SizedBox();
                      }

                      return IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: controller.clearSearch,
                      );
                    }),
                    filled: true,
                    fillColor: AppColors.scaffold,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // STATUS FILTER
                Obx(() {
                  final status = controller.selectedStatus.value;

                  return Row(
                    children: [
                      Text(
                        'Status:',
                        style: AppTextStyle.semiBold,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          // key forces rebuild so initialValue
                          // always matches the controller value
                          key: ValueKey('status_$status'),
                          initialValue: status,
                          style: AppTextStyle.regular,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            filled: true,
                            fillColor: AppColors.scaffold,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: '',
                              child: Text('All'),
                            ),
                            DropdownMenuItem(
                              value: 'Active',
                              child: Text('Active'),
                            ),
                            DropdownMenuItem(
                              value: 'Closed',
                              child: Text('Closed'),
                            ),
                            DropdownMenuItem(
                              value: 'Cancelled',
                              child: Text('Cancelled'),
                            ),
                          ],
                          onChanged: controller.changeStatus,
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),

          // Search progress bar (while the full list is being loaded)
          Obx(() {
            if (!controller.isSearching.value) {
              return const SizedBox.shrink();
            }
            return const LinearProgressIndicator(minHeight: 2);
          }),

          // ======================================================
          // LIST
          // ======================================================
          Expanded(
            child: Obx(() {
              final items = controller.filtered;
              final loading = controller.isLoading.value;
              final showLoader = controller.isLoadingMore.value;

              // Full-screen spinner only when there is nothing to show.
              // On refresh the existing list stays visible.
              if (loading && items.isEmpty) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (items.isEmpty) {
                final hasSearch = controller.searchText.value.trim().isNotEmpty;

                return RefreshIndicator(
                  onRefresh: controller.refreshEnrollments,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 160),
                      Center(
                        child: Text(
                          controller.isSearching.value
                              ? 'Searching...'
                              : hasSearch
                                  ? 'No results for "${controller.searchText.value.trim()}"'
                                  : 'No EMI enrollments found',
                          style: AppTextStyle.regular.copyWith(
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: controller.refreshEnrollments,
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    // Start loading the next page BEFORE the user reaches
                    // the bottom (loadMore() ignores repeated calls).
                    if (notification.depth == 0 &&
                        (notification is ScrollUpdateNotification ||
                            notification is ScrollEndNotification) &&
                        notification.metrics.extentAfter < 500) {
                      controller.loadMore();
                    }

                    return false;
                  },
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length + (showLoader ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= items.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            ),
                          ),
                        );
                      }

                      final enrollment = items[index];

                      return _EnrollmentCard(
                        key: ValueKey(enrollment.id),
                        enrollment: enrollment,
                        onTap: () {
                          Get.to(
                            () => EmiEnrollmentDetailScreen(
                              enrollmentId: enrollment.id!,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ================================================================
// ENROLLMENT CARD
// ================================================================

class _EnrollmentCard extends StatelessWidget {
  final EnrollmentModel enrollment;
  final VoidCallback onTap;

  const _EnrollmentCard({
    super.key,
    required this.enrollment,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final status = enrollment.status ?? 'Unknown';
    final initial = (enrollment.customerName ?? 'U').trim().isNotEmpty
        ? enrollment.customerName!.trim()[0].toUpperCase()
        : 'U';

    final nominee = enrollment.nomineeName?.trim() ?? '';

    // "Customer - Nominee" (customer name only when no nominee)
    final displayName = nominee.isNotEmpty
        ? '${enrollment.customerName ?? 'Unknown Customer'} - $nominee'
        : (enrollment.customerName ?? 'Unknown Customer');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // CUSTOMER HEADER
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      initial,
                      style: AppTextStyle.semiBoldLarge.copyWith(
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
                          displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.semiBoldLarge,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          enrollment.customerPhone ?? '',
                          style: AppTextStyle.regularSmall.copyWith(
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${enrollment.schemeName ?? 'EMI Scheme'} · ${enrollment.weeks ?? 0} weeks',
                          style: AppTextStyle.regularSmall.copyWith(
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StatusBadge(status: status),
                ],
              ),

              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 6),

              // SUMMARY ROWS
              _SummaryRow(
                label: 'Requested',
                value: enrollment.requestedAmount ?? 0,
                valueColor: AppColors.black,
              ),
              _SummaryRow(
                label: 'Commission',
                value: enrollment.commissionAmount ?? 0,
                valueColor: const Color(0xFFC62828),
              ),
              _SummaryRow(
                label: 'Disbursed',
                value: enrollment.disbursedAmount ?? 0,
                valueColor: const Color(0xFF2E7D32),
                showDivider: false,
              ),

              const SizedBox(height: 10),

              // FOOTER
              Row(
                children: [
                  Icon(
                    Icons.date_range_outlined,
                    size: 16,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _formatDate(enrollment.startDate),
                    style: AppTextStyle.regularSmall.copyWith(
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    '#${enrollment.id ?? '-'}',
                    style: AppTextStyle.regularSmall.copyWith(
                      color: Colors.grey.shade500,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: Colors.grey.shade400,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String? value) {
    if (value == null || value.isEmpty) {
      return '-';
    }
    try {
      return _dateFormat.format(DateTime.parse(value));
    } catch (_) {
      return value;
    }
  }
}

// ================================================================
// SUMMARY ROW
// ================================================================

class _SummaryRow extends StatelessWidget {
  final String label;
  final double value;
  final Color valueColor;
  final bool showDivider;

  const _SummaryRow({
    required this.label,
    required this.value,
    required this.valueColor,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: AppTextStyle.regularSmall.copyWith(
                  color: Colors.grey.shade600,
                ),
              ),
              Text(
                '₹${_amountFormat.format(value)}',
                style: AppTextStyle.semiBold.copyWith(
                  color: valueColor,
                ),
              ),
            ],
          ),
        ),
        if (showDivider) Divider(height: 1, color: Colors.grey.shade200),
      ],
    );
  }
}

// ================================================================
// STATUS BADGE (pill)
// ================================================================

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color background;
    Color foreground;

    switch (status.toLowerCase()) {
      case 'active':
        background = const Color(0xFFE8F5E9);
        foreground = const Color(0xFF2E7D32);
        break;

      case 'closed':
        background = const Color(0xFFE3F2FD);
        foreground = const Color(0xFF1565C0);
        break;

      case 'cancelled':
        background = const Color(0xFFFFEBEE);
        foreground = const Color(0xFFC62828);
        break;

      default:
        background = const Color(0xFFF3F4F6);
        foreground = const Color(0xFF6B7280);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: AppTextStyle.semiBoldSmall.copyWith(color: foreground),
      ),
    );
  }
}
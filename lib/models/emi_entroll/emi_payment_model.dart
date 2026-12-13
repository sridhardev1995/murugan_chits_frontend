class EmiPaymentModel {
  final int? id;
  final int? enrollmentId;
  final int? installmentId;
  final double? amount;
  final String? paymentMode;
  final String? paymentDate;

  // Receipt number
  final String? receiptNumber;

  final String? status;
  final String? reversedAt;
  final int? reversedBy;
  final String? reversedByUsername;
  final String? reversalReason;
  final String? createdAt;

  // ============================================================
  // RECEIPT GROUP (all rows sharing the same receipt number)
  //
  // Bulk payment  -> many weeks, one receipt
  // Split payment -> many modes, one receipt
  // ============================================================

  /// Total of ALL active rows of this receipt
  final double? receiptTotal;

  /// Week numbers of this receipt, e.g. "4,5"
  final String? receiptWeeks;

  /// Modes + amounts of this receipt, e.g. "Cash:1000.00,UPI:800.00"
  final String? receiptModes;

  EmiPaymentModel({
    this.id,
    this.enrollmentId,
    this.installmentId,
    this.amount,
    this.paymentMode,
    this.paymentDate,

    // Receipt number
    this.receiptNumber,

    this.status,
    this.reversedAt,
    this.reversedBy,
    this.reversedByUsername,
    this.reversalReason,
    this.createdAt,

    // Receipt group
    this.receiptTotal,
    this.receiptWeeks,
    this.receiptModes,
  });

  factory EmiPaymentModel.fromJson(
    Map<String, dynamic> json,
  ) {
    int? toInt(dynamic value) {
      if (value == null) return null;

      if (value is int) {
        return value;
      }

      if (value is num) {
        return value.toInt();
      }

      return int.tryParse(
        value.toString(),
      );
    }

    double? toDouble(dynamic value) {
      if (value == null) return null;

      if (value is num) {
        return value.toDouble();
      }

      return double.tryParse(
        value.toString(),
      );
    }

    return EmiPaymentModel(
      id: toInt(json['id']),

      enrollmentId: toInt(json['enrollment_id']),

      installmentId: toInt(json['installment_id']),

      amount: toDouble(json['amount']),

      paymentMode: json['payment_mode']?.toString(),

      paymentDate: json['payment_date']?.toString(),

      // Receipt number
      receiptNumber: json['receipt_number']?.toString(),

      status: json['status']?.toString(),

      reversedAt: json['reversed_at']?.toString(),

      reversedBy: toInt(json['reversed_by']),

      reversedByUsername: json['reversed_by_username']?.toString(),

      reversalReason: json['reversal_reason']?.toString(),

      createdAt: json['created_at']?.toString(),

      // Receipt group (from backend JOIN)
      receiptTotal: toDouble(json['receipt_total']),

      receiptWeeks: json['receipt_weeks']?.toString(),

      receiptModes: json['receipt_modes']?.toString(),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  bool get isActive => status == 'Active';

  bool get isReversed => status == 'Reversed';

  bool get isCash => paymentMode == 'Cash';

  bool get isUpi => paymentMode == 'UPI';

  /// true when this receipt covers more than one week
  bool get isBulkReceipt =>
      (receiptWeeks ?? '').split(',').where((e) => e.trim().isNotEmpty).length >
      1;

  /// Week numbers as a list, e.g. [4, 5]
  List<int> get receiptWeekList => (receiptWeeks ?? '')
      .split(',')
      .map((e) => int.tryParse(e.trim()))
      .whereType<int>()
      .toList();
}
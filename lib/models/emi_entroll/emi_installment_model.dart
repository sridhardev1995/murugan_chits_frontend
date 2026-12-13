
class EmiInstallmentModel {
  final int? id;
  final int? enrollmentId;
  final int? weekNo;
  final String? dueDate;
  final double? amount;
  final double? paidAmount;
  final String? paidDate;
  final String? status;
  final int? isOverdue;

  // COLLECTION DETAILS
  final int? customerId;
  final String? customerName;
  final String? customerPhone;
  final String? nomineeName;
  final int? schemeId;
  final String? schemeName;
  final int? overdueDays;

  EmiInstallmentModel({
    this.id,
    this.enrollmentId,
    this.weekNo,
    this.dueDate,
    this.amount,
    this.paidAmount,
    this.paidDate,
    this.status,
    this.isOverdue,
    this.customerId,
    this.customerName,
    this.customerPhone,
    this.nomineeName,
    this.schemeId,
    this.schemeName,
    this.overdueDays,
  });

  factory EmiInstallmentModel.fromJson(
    Map<String, dynamic> json,
  ) {
    int? toInt(dynamic value) {
      if (value == null) return null;

      if (value is int) return value;
      if (value is num) return value.toInt();

      return int.tryParse(value.toString());
    }

    double? toDouble(dynamic value) {
      if (value == null) return null;

      if (value is num) return value.toDouble();

      return double.tryParse(value.toString());
    }

    String? toStringValue(dynamic value) {
      if (value == null) return null;

      final text = value.toString().trim();

      return text.isEmpty ? null : text;
    }

    return EmiInstallmentModel(
      id: toInt(json['id']),
      enrollmentId: toInt(json['enrollment_id']),
      weekNo: toInt(json['week_no']),
      dueDate: toStringValue(json['due_date']),
      amount: toDouble(json['amount']),
      paidAmount: toDouble(json['paid_amount']),
      paidDate: toStringValue(json['paid_date']),
      status: toStringValue(json['status']),
      isOverdue: toInt(json['is_overdue']),

      // COLLECTION FIELDS
      customerId: toInt(json['customer_id']),
      customerName: toStringValue(json['customer_name']),
      customerPhone: toStringValue(json['customer_phone']),

      // NOMINEE
      nomineeName: toStringValue(
        json['nominee_name'] ?? json['nomineeName'],
      ),

      schemeId: toInt(json['scheme_id']),
      schemeName: toStringValue(json['scheme_name']),
      overdueDays: toInt(json['overdue_days']),
    );
  }

  double get balance {
    final remaining = (amount ?? 0) - (paidAmount ?? 0);

    return remaining < 0 ? 0 : remaining;
  }

  bool get isPaid => status == 'Paid';

  bool get isPartial => status == 'Partial';

  bool get isPending =>
      status == 'Pending' || status == 'Unpaid';

  bool get overdue => isOverdue == 1;

  bool get hasCustomerDetails =>
      customerName != null && customerName!.trim().isNotEmpty;

  bool get hasOverdueDays =>
      overdueDays != null && overdueDays! > 0;
}

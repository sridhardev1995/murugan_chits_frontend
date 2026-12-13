
import 'package:sri_murugan_chits/models/emi_entroll/emi_enrollment_model.dart';
import 'package:sri_murugan_chits/models/emi_entroll/emi_installment_model.dart';
import 'package:sri_murugan_chits/services/api/api_constants.dart';
import 'package:sri_murugan_chits/services/api/api_servies.dart';

class EnrollmentRepository {
  final ApiService apiService = ApiService();

  // ============================================================
  // GET ENROLLMENTS
  // ============================================================

  Future<Map<String, dynamic>> getEnrollments({
    int page = 1,
    int limit = 20,
    String customerId = '',
    String schemeId = '',
    String status = '',
  }) async {
    final response = await apiService.get(
      ApiConstants.enrollments,
      queryParameters: {
        'page': page,
        'limit': limit,
        if (customerId.isNotEmpty) 'customerId': customerId,
        if (schemeId.isNotEmpty) 'schemeId': schemeId,
        if (status.isNotEmpty) 'status': status,
      },
    );

    final responseData = Map<String, dynamic>.from(response.data);
    final List<dynamic> data = responseData['data'] ?? [];

    final List<EnrollmentModel> enrollments = data
        .map(
          (item) => EnrollmentModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();

    return {
      'enrollments': enrollments,
      'pagination': responseData['pagination'],
    };
  }

  // ============================================================
  // CREATE ENROLLMENT
  // ============================================================

  Future<EnrollmentModel> createEnrollment({
    required int customerId,
    required int schemeId,
    required double requestedAmount,
    required String nomineeName,
    String? commissionType,
    double? commissionValue,
    int? weeks,
    String? startDate,
  }) async {
    final body = {
      'customerId': customerId,
      'schemeId': schemeId,
      'requestedAmount': requestedAmount,
      'nomineeName': nomineeName.trim(),
      if (commissionType != null) 'commissionType': commissionType,
      if (commissionValue != null) 'commissionValue': commissionValue,
      if (weeks != null) 'weeks': weeks,
      if (startDate != null) 'startDate': startDate,
    };

    final response = await apiService.post(
      ApiConstants.enrollments,
      data: body,
    );

    return EnrollmentModel.fromJson(
      Map<String, dynamic>.from(response.data['data']),
    );
  }

  // ============================================================
  // CHANGE ENROLLMENT STATUS
  // ============================================================

  Future<void> changeStatus({
    required int id,
    required String status,
  }) async {
    await apiService.patch(
      ApiConstants.enrollmentStatus(id),
      data: {'status': status},
    );
  }

  // ============================================================
  // UPDATE NOMINEE
  // ============================================================

  Future<void> updateNominee({
    required int id,
    required String nomineeName,
  }) async {
    await apiService.patch(
      ApiConstants.enrollmentNominee(id),
      data: {'nomineeName': nomineeName.trim()},
    );
  }

  // ============================================================
  // GET ENROLLMENT BY ID
  // ============================================================

  Future<EnrollmentModel> getEnrollmentById(int id) async {
    final response = await apiService.get(
      ApiConstants.enrollmentById(id),
    );

    return EnrollmentModel.fromJson(
      Map<String, dynamic>.from(response.data['data']),
    );
  }

  // ============================================================
  // GET EMI SCHEDULE
  // ============================================================

  Future<Map<String, dynamic>> getEnrollmentSchedule(
    int enrollmentId,
  ) async {
    final response = await apiService.get(
      ApiConstants.enrollmentEmis(enrollmentId),
    );

    final responseData = Map<String, dynamic>.from(response.data);
    final data = Map<String, dynamic>.from(
      responseData['data'] ?? {},
    );

    final scheduleData = (data['schedule'] ?? []) as List;

    final schedule = scheduleData
        .map(
          (item) => EmiInstallmentModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();

    return {
      'enrollment': data['enrollment'],
      'schedule': schedule,
      'summary': data['summary'] ?? {},
      'paymentSummary': data['paymentSummary'] ?? {},
    };
  }

  // ============================================================
  // COLLECT SINGLE EMI PAYMENT
  // ============================================================

  Future<Map<String, dynamic>> collectInstallment({
    required int installmentId,
    required String status,
    required double amount,
    required String paymentMode,
    String? paidDate,
  }) async {
    final response = await apiService.patch(
      ApiConstants.collectEmi(installmentId),
      data: {
        'status': status,
        'amount': amount,
        'paymentMode': paymentMode,
        if (paidDate != null) 'paidDate': paidDate,
      },
    );

    final responseData = Map<String, dynamic>.from(response.data);

    if (responseData['success'] != true) {
      throw Exception(
        responseData['message']?.toString() ??
            'Unable to collect EMI payment',
      );
    }

    final data = Map<String, dynamic>.from(
      responseData['data'] ?? {},
    );

    EmiInstallmentModel? installment;
    final installmentData = data['installment'];

    if (installmentData is Map) {
      installment = EmiInstallmentModel.fromJson(
        Map<String, dynamic>.from(installmentData),
      );
    }

    return {
      'installment': installment,
      'payments': data['payments'] ?? [],
      'receiptNumber':
          data['receiptNumber'] ?? data['receipt_number'],
      'totalAmount':
          data['totalAmount'] ?? data['total_amount'] ?? amount,
      'paidAmount':
          data['paidAmount'] ?? data['paid_amount'] ?? amount,
      'balance': data['balance'] ?? 0,
      'status': data['status'] ?? status,
      'paymentSummary':
          data['paymentSummary'] ?? data['payment_summary'] ?? {},
    };
  }

  // ============================================================
  // COLLECT SPLIT PAYMENT - SINGLE EMI
  // ============================================================

  Future<Map<String, dynamic>> collectSplitPayment({
    required int installmentId,
    required String status,
    required List<Map<String, dynamic>> payments,
    String? paidDate,
  }) async {
    if (payments.isEmpty) {
      throw Exception('At least one payment is required');
    }

    final response = await apiService.patch(
      ApiConstants.collectEmi(installmentId),
      data: {
        'status': status,
        'payments': payments,
        if (paidDate != null) 'paidDate': paidDate,
      },
    );

    final responseData = Map<String, dynamic>.from(response.data);

    if (responseData['success'] != true) {
      throw Exception(
        responseData['message']?.toString() ??
            'Unable to collect split EMI payment',
      );
    }

    final data = Map<String, dynamic>.from(
      responseData['data'] ?? {},
    );

    EmiInstallmentModel? installment;
    final installmentData = data['installment'];

    if (installmentData is Map) {
      installment = EmiInstallmentModel.fromJson(
        Map<String, dynamic>.from(installmentData),
      );
    }

    double requestedTotal = 0;

    for (final payment in payments) {
      requestedTotal +=
          double.tryParse(payment['amount']?.toString() ?? '0') ?? 0;
    }

    return {
      'installment': installment,
      'payments': data['payments'] ?? [],
      'receiptNumber':
          data['receiptNumber'] ?? data['receipt_number'],
      'totalAmount':
          data['totalAmount'] ?? data['total_amount'] ?? requestedTotal,
      'paidAmount':
          data['paidAmount'] ?? data['paid_amount'] ?? requestedTotal,
      'balance': data['balance'] ?? 0,
      'status': data['status'] ?? status,
      'paymentSummary':
          data['paymentSummary'] ?? data['payment_summary'] ?? {},
      'requestedTotal': requestedTotal,
    };
  }

  // ============================================================
  // BULK COLLECT MULTIPLE EMI INSTALLMENTS
  //
  // One enrollment
  // Multiple installment IDs
  // One receipt number
  //
  // Backend currently supports Cash / UPI.
  // ============================================================

  Future<Map<String, dynamic>> bulkCollectEmis({
    required int enrollmentId,
    required List<int> installmentIds,
    required String paymentMode,
    String? paidDate,
  }) async {
    if (installmentIds.isEmpty) {
      throw Exception('Please select at least one EMI installment');
    }

    if (!['Cash', 'UPI'].contains(paymentMode)) {
      throw Exception('Payment mode must be Cash or UPI');
    }

    final response = await apiService.post(
      ApiConstants.bulkCollectEmis(enrollmentId),
      data: {
        'installmentIds': installmentIds,
        'paymentMode': paymentMode,
        if (paidDate != null) 'paidDate': paidDate,
      },
    );

    final responseData = Map<String, dynamic>.from(response.data);

    if (responseData['success'] != true) {
      throw Exception(
        responseData['message']?.toString() ??
            'Unable to collect selected EMI installments',
      );
    }

    final data = Map<String, dynamic>.from(
      responseData['data'] ?? {},
    );

    return {
      ...data,
      'receiptNumber':
          data['receiptNumber'] ?? data['receipt_number'],
      'paidAmount':
          data['paidAmount'] ??
          data['paid_amount'] ??
          data['totalAmount'] ??
          data['total_amount'] ??
          0,
      'payments': data['payments'] ?? [],
      'installments': data['installments'] ?? [],
    };
  }

  // ============================================================
  // GET PAYMENT HISTORY
  // ============================================================

  Future<Map<String, dynamic>> getPaymentHistory(
    int installmentId,
  ) async {
    final response = await apiService.get(
      ApiConstants.emiPaymentHistory(installmentId),
    );

    final responseData = Map<String, dynamic>.from(response.data);
    final data = Map<String, dynamic>.from(
      responseData['data'] ?? {},
    );

    final history = (data['history'] ?? []) as List;

    return {
      'installment': data['installment'],
      'history': history
          .map(
            (item) => Map<String, dynamic>.from(item),
          )
          .toList(),
      'summary': data['summary'] ?? {},
    };
  }

  // ============================================================
  // REVERSE PAYMENT
  // ============================================================

  Future<Map<String, dynamic>> reversePayment({
    required int paymentId,
    String? reason,
  }) async {
    final response = await apiService.post(
      ApiConstants.emiReversePayment(paymentId),
      data: {
        'reason': reason ?? 'Payment reversed by admin',
      },
    );

    final responseData = Map<String, dynamic>.from(response.data);

    return {
      'message': responseData['message'],
      'data': responseData['data'],
    };
  }
}

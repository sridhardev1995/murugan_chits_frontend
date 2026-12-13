
class ApiConstants {
  // ============================================================
  // BASE
  // ============================================================

  // static const String baseUrl = "https://habifix.in/api";
  static const String baseUrl = "http://10.91.202.75:5000/api";

  // ============================================================
  // AUTH
  // ============================================================

  static const String login = "/auth/login";
  static const String changePassword = "/auth/change-password";
  static const String resetPassword = "/auth/reset-password";
  static const String profile = "/auth/profile";

  // ============================================================
  // CUSTOMERS
  // ============================================================

  static const String customers = "/customers";

  static String customerById(int id) => "/customers/$id";

  static String customerStatus(int id) => "/customers/$id/status";

  // ============================================================
  // DIWALI SCHEMES
  // ============================================================

  static const String diwaliSchemes = "/diwali-schemes";

  static String diwaliSchemeById(int id) => "/diwali-schemes/$id";

  static String diwaliSchemeStatus(int id) => "/diwali-schemes/$id/status";

  // ============================================================
  // DIWALI ENROLLMENTS
  // ============================================================

  static const String diwaliEnrollments = "/diwali-enrollments";

  static String diwaliEnrollmentById(int id) => "/diwali-enrollments/$id";

  static String diwaliEnrollmentUpdate(int id) => "/diwali-enrollments/$id";

  static String diwaliWeekPayment(int enrollmentId, int weekNumber) {
    return "/diwali-enrollments/$enrollmentId/weeks/$weekNumber/pay";
  }

  static String diwaliBulkPayment(int enrollmentId) {
    return "/diwali-enrollments/$enrollmentId/bulk-pay";
  }

  static String diwaliPaymentHistory(int enrollmentId) {
    return "/diwali-enrollments/$enrollmentId/payment-history";
  }

  static String diwaliRevertPayment(int transactionId) {
    return "/diwali-enrollments/payments/$transactionId/revert";
  }

  static String diwaliRevertPaymentGroup(String paymentGroupId) {
    return "/diwali-enrollments/payment-groups/$paymentGroupId/revert";
  }

  static String diwaliModifyChits(int enrollmentId) {
    return "/diwali-enrollments/$enrollmentId/modify-chits";
  }

  static String diwaliAdjustmentLogs(int enrollmentId) {
    return "/diwali-enrollments/$enrollmentId/adjustment-logs";
  }

  // ============================================================
  // DIWALI COLLECTION DASHBOARD
  // ============================================================

  static const String diwaliTodayDue =
      "/diwali-enrollments/collections/today-due";

  static const String diwaliOverdue = "/diwali-enrollments/collections/overdue";

  static const String diwaliTodaySummary =
      "/diwali-enrollments/collections/today-summary";

  // ============================================================
  // EMI SCHEMES
  // ============================================================

  static const String schemes = "/schemes";

  static String schemeById(int id) => "/schemes/$id";

  static String schemeStatus(int id) => "/schemes/$id/status";

  // ============================================================
  // EMI ENROLLMENTS
  // ============================================================

  static const String enrollments = "/enrollments";

  static String enrollmentById(int id) => "/enrollments/$id";

  static String enrollmentStatus(int id) => "/enrollments/$id/status";

  // ============================================================
  // EMI INSTALLMENTS
  // ============================================================

  static String enrollmentEmis(int enrollmentId) {
    return "/enrollments/$enrollmentId/emis";
  }

  // ============================================================
  // EMI SINGLE COLLECTION
  // ============================================================

  static String collectEmi(int emiId) {
    return "/emis/$emiId/collect";
  }

  // ============================================================
  // EMI MULTIPLE INSTALLMENTS BULK COLLECTION
  // ============================================================

  // POST
  // /api/enrollments/:enrollmentId/emis/bulk-collect
  //
  // Supports multiple selected installments
  // One shared receipt number

  static String bulkCollectEmis(int enrollmentId) {
    return "/enrollments/$enrollmentId/emis/bulk-collect";
  }

  // ============================================================
  // EMI PAYMENT HISTORY
  // ============================================================

  static String emiPaymentHistory(int emiId) {
    return "/emis/$emiId/payments";
  }

  // ============================================================
  // EMI REVERSE PAYMENT
  // ============================================================

  static String emiReversePayment(int paymentId) {
    return "/emis/$paymentId/reverse-payment";
  }

  // ============================================================
  // EMI BASE
  // ============================================================

  static const String emis = "/emis";

  // ============================================================
  // DASHBOARD
  // ============================================================

  static const String dashboardSummary = '/dashboard/summary';

  static const String emiTodayDue = "/enrollments/collections/today-due";

  static const String emiOverdue = "/enrollments/collections/overdue";

  // ============================================================
  // TODAY COLLECTION
  // ============================================================

  static const String todayCollections = "/collections/today";

  static const String todayCollectionSummary = "/collections/today-summary";

  // ============================================================
  // REPORTS
  // ============================================================

  static const String emiPaymentReport = '/reports/emi-payments';

  static const String emiProfitReport = "/reports/emi-profit";

  // ============================================================
  // NOMINEE
  // ============================================================

  static String enrollmentNominee(int id) {
    return "/enrollments/$id/nominee";
  }

  // ============================================================
  // HEALTH
  // ============================================================

  static const String health = "/health";
}

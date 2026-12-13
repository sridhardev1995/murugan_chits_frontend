import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:sri_murugan_chits/models/emi_entroll/emi_installment_model.dart';
import 'package:sri_murugan_chits/services/api/api_constants.dart';
import 'package:sri_murugan_chits/services/api/api_servies.dart';

class EmiCollectionRepository {
  final ApiService _apiService = ApiService();

  // ============================================================
  // TODAY DUE
  // ============================================================

  
Future<List<EmiInstallmentModel>> getTodayDue() async {
  try {
    final response = await _apiService.get(
      ApiConstants.emiTodayDue,
    );

    debugPrint('========== EMI TODAY DUE RAW API ==========');
    debugPrint(response.data.toString());

    final data = response.data;

    if (data is Map &&
        data['success'] == true &&
        data['data'] is List) {
      final List items = data['data'];

      for (final item in items) {
        debugPrint(
          'Enrollment: ${item['enrollment_id']} | '
          'Nominee: ${item['nominee_name']} | '
          'Keys: ${(item as Map).keys.toList()}',
        );
      }

      return items
          .whereType<Map>()
          .map(
            (item) => EmiInstallmentModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    }

    return [];
  } on DioException catch (e) {
    debugPrint('EMI TODAY DUE API ERROR: ${e.response?.data}');
    throw Exception(
      e.response?.data?['message'] ??
          'Unable to load EMI today due',
    );
  } catch (e) {
    debugPrint('EMI TODAY DUE ERROR: $e');
    throw Exception('Unable to load EMI today due');
  }
}


  // ============================================================
  // OVERDUE
  // ============================================================

  
Future<List<EmiInstallmentModel>> getOverdue() async {
  try {
    final response = await _apiService.get(
      ApiConstants.emiOverdue,
    );

    debugPrint('========== EMI OVERDUE RAW API ==========');
    debugPrint(response.data.toString());

    final data = response.data;

    if (data is Map &&
        data['success'] == true &&
        data['data'] is List) {
      final List items = data['data'];

      for (final item in items) {
        debugPrint(
          'Enrollment: ${item['enrollment_id']} | '
          'Nominee: ${item['nominee_name']} | '
          'Keys: ${(item as Map).keys.toList()}',
        );
      }

      return items
          .whereType<Map>()
          .map(
            (item) => EmiInstallmentModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    }

    return [];
  } on DioException catch (e) {
    debugPrint('EMI OVERDUE API ERROR: ${e.response?.data}');
    throw Exception(
      e.response?.data?['message'] ??
          'Unable to load EMI overdue',
    );
  } catch (e) {
    debugPrint('EMI OVERDUE ERROR: $e');
    throw Exception('Unable to load EMI overdue');
  }
}

}
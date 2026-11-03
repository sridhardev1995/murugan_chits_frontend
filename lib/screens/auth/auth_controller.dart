import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import 'package:sri_murugan_chits/models/user/user_model.dart';
import 'package:sri_murugan_chits/services/api/api_constants.dart';
import 'package:sri_murugan_chits/services/api/api_servies.dart';
import 'package:sri_murugan_chits/services/api/storage_service.dart';

class AuthController extends GetxController {
  final ApiService apiService = ApiService();

  final RxBool isLoading = false.obs;
  final RxBool isPasswordVisible = false.obs;
  final Rx<UserModel?> user = Rx<UserModel?>(null);

  void _log(String message) {
    if (kDebugMode) debugPrint('[Auth] $message');
  }

  void _error(String title, String message) {
    Get.snackbar(title, message, snackPosition: SnackPosition.BOTTOM);
  }

  // ============================================================
  // LOGIN
  // ============================================================

  Future<void> login(String username, String password) async {
    // Ignore double taps while a request is running.
    if (isLoading.value) return;

    if (username.isEmpty) {
      _error('Login Failed', 'Please enter username');
      return;
    }

    if (password.isEmpty) {
      _error('Login Failed', 'Please enter password');
      return;
    }

    isLoading.value = true;
    final sw = Stopwatch()..start();

    try {
      final response = await apiService.post(
        ApiConstants.login,
        data: {
          'username': username,
          'password': password,
        },
      );

      // This number tells you if the SERVER is the slow part.
      _log('login API: ${sw.elapsedMilliseconds}ms '
          '(status ${response.statusCode})');

      final data = response.data;

      if (data is Map && data['success'] == true) {
        final token = data['token']?.toString() ?? '';

        if (token.isEmpty) {
          _error('Login Failed', 'Token was not received from server');
          return;
        }

        final admin = data['admin'];
        final adminMap =
            admin is Map ? Map<String, dynamic>.from(admin) : null;

        final int? adminId = adminMap?['id'] is int
            ? adminMap!['id'] as int
            : int.tryParse(adminMap?['id']?.toString() ?? '');

        await StorageService.saveSession(
          token: token,
          adminId: adminId,
          username: adminMap?['username']?.toString(),
        );

        _log('session saved: ${sw.elapsedMilliseconds}ms');

        if (adminMap != null) {
          try {
            user.value = UserModel.fromJson(adminMap);
          } catch (e) {
            _log('user model parse error: $e');
          }
        }

        // Go straight to dashboard (no success snackbar / extra storage read).
        Get.offAllNamed('/dashboard');
        return;
      }

      _error(
        'Login Failed',
        (data is Map ? data['message']?.toString() : null) ??
            'Invalid username or password',
      );
    } on DioException catch (e) {
      _log('login error ${e.response?.statusCode} '
          '${e.requestOptions.uri} after ${sw.elapsedMilliseconds}ms');

      String message = 'Something went wrong';

      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        message = 'Server is taking too long. Please try again.';
      } else if (e.type == DioExceptionType.connectionError) {
        message = 'No internet connection.';
      } else if (e.response?.data is Map) {
        message =
            e.response?.data['message']?.toString() ?? 'Login failed';
      } else if (e.response?.statusCode != null) {
        message = 'Request failed (${e.response?.statusCode})';
      }

      _error('Login Failed', message);
    } catch (e) {
      _log('unknown login error: $e');
      _error('Error', 'Something went wrong. Please try again.');
    } finally {
      isLoading.value = false;
    }
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> logout() async {
    try {
      await StorageService.logout();
      user.value = null;
      Get.offAllNamed('/login');
    } catch (e) {
      _log('logout error: $e');
      _error('Error', 'Unable to logout');
    }
  }

  // ============================================================
  // PASSWORD VISIBILITY
  // ============================================================

  void togglePasswordVisibility() {
    isPasswordVisible.value = !isPasswordVisible.value;
  }
}
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sri_murugan_chits/screens/auth/auth_controller.dart';
import 'package:sri_murugan_chits/utils/colors/app_colors.dart';
import 'package:sri_murugan_chits/utils/global/app_text_style.dart';

/// Brand colors taken from the logo.
class _Brand {
  static const Color navy = Color(0xFF0A2A5C);
  static const Color gold = Color(0xFFC9971C);
  static const Color goldDark = Color(0xFFA67508);
}

const String _logoAsset = 'assets/images/logo.png';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthController controller = Get.find<AuthController>();

  // Remove the default text before release
  final _usernameController = TextEditingController(text: 'admin');
  final _passwordController = TextEditingController(text: 'admin123');

  bool _logoPrecached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Decode the logo once, at the size we actually draw it.
    if (!_logoPrecached) {
      _logoPrecached = true;
      precacheImage(
        ResizeImage(
          const AssetImage(_logoAsset),
          width: (_logoWidth(context) * MediaQuery.of(context).devicePixelRatio)
              .round(),
        ),
        context,
      );
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  double _logoWidth(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width * 0.7 > 300 ? 300 : width * 0.7;
  }

  void _submit() {
    // Close keyboard first so it doesn't animate during navigation.
    FocusManager.instance.primaryFocus?.unfocus();

    controller.login(
      _usernameController.text.trim(),
      _passwordController.text.trim(),
    );
  }

  InputDecoration _decoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      hintText: hint,
      hintStyle: AppTextStyle.regular.copyWith(color: Colors.grey),
      prefixIcon: Icon(icon, color: _Brand.navy),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.grey.shade50,
      border: border(Colors.grey.shade300),
      enabledBorder: border(Colors.grey.shade300),
      focusedBorder: border(_Brand.gold, 1.5),
    );
  }

  @override
  Widget build(BuildContext context) {
    final logoWidth = _logoWidth(context);
    final cacheWidth =
        (logoWidth * MediaQuery.of(context).devicePixelRatio).round();

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              children: [
                Image.asset(
                  _logoAsset,
                  width: logoWidth,
                  cacheWidth: cacheWidth,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 16),

                Container(
                  width: 60,
                  height: 3,
                  decoration: BoxDecoration(
                    color: _Brand.gold,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 18),

                Text(
                  'Welcome Back',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.heading.copyWith(
                    fontSize: 24,
                    color: _Brand.navy,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Login to continue',
                  style: AppTextStyle.regular.copyWith(color: Colors.grey),
                ),
                const SizedBox(height: 32),

                // Username
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Username',
                    style: AppTextStyle.semiBold.copyWith(color: _Brand.navy),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _usernameController,
                  style: AppTextStyle.regular,
                  cursorColor: _Brand.gold,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  decoration: _decoration(
                    hint: 'Enter username',
                    icon: Icons.person_outline,
                  ),
                ),
                const SizedBox(height: 18),

                // Password
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Password',
                    style: AppTextStyle.semiBold.copyWith(color: _Brand.navy),
                  ),
                ),
                const SizedBox(height: 8),
                Obx(
                  () => TextField(
                    controller: _passwordController,
                    style: AppTextStyle.regular,
                    cursorColor: _Brand.gold,
                    obscureText: !controller.isPasswordVisible.value,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    decoration: _decoration(
                      hint: 'Enter password',
                      icon: Icons.lock_outline,
                      suffix: IconButton(
                        onPressed: controller.togglePasswordVisibility,
                        icon: Icon(
                          controller.isPasswordVisible.value
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                // Login button
                Obx(
                  () => controller.isLoading.value
                      ? const SizedBox(
                          height: 50,
                          width: 50,
                          child: CircularProgressIndicator(
                            color: _Brand.gold,
                          ),
                        )
                      : SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _Brand.navy,
                              foregroundColor: Colors.white,
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Login',
                              style: AppTextStyle.semiBoldLarge.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 12),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Get.toNamed('/change-password'),
                      child: Text(
                        'Change Password',
                        style: AppTextStyle.semiBold.copyWith(
                          color: _Brand.navy,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Get.toNamed('/forgot-password'),
                      child: Text(
                        'Forgot Password?',
                        style: AppTextStyle.semiBold.copyWith(
                          color: _Brand.goldDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),

                Text(
                  'Developed by Starwick Infotech',
                  style: AppTextStyle.semiBold.copyWith(
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
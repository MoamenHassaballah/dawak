import 'package:dawak/viewmodels/auth_viewmodel.dart';
import 'package:dawak/views/authentication/password_recovery_widgets.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    required this.accessToken,
    required this.onPasswordReset,
    super.key,
  });

  final String accessToken;
  final VoidCallback onPasswordReset;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isSubmitting = false;
  bool _isPasswordVisible = false;
  String? _errorMessage;

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isSubmitting) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final result = await context.read<AuthViewModel>().resetPassword(
      accessToken: widget.accessToken,
      newPassword: _passwordController.text,
      confirmPassword: _confirmPasswordController.text,
    );
    if (!mounted) {
      return;
    }

    if (!result.isSuccess) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = _recoveryErrorMessage(result);
      });
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.check_circle_outline, color: AppColors.accent),
        title: AppText(
          text: 'passwordResetSuccessTitle',
          style: AppTextConstants.subheadingStyle(dialogContext),
        ),
        content: AppText(
          text: 'passwordResetSuccessMessage',
          style: AppTextConstants.bodyStyle(dialogContext),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: AppText(
              text: 'ok',
              style: AppTextConstants.bodyStyle(dialogContext),
            ),
          ),
        ],
      ),
    );

    if (mounted) {
      widget.onPasswordReset();
    }
  }

  String _recoveryErrorMessage(PasswordRecoveryResult result) {
    if (result.message != null) {
      return result.message!;
    }
    return context.tr(switch (result.failure) {
      PasswordRecoveryFailure.connection => 'passwordRecoveryConnectionError',
      PasswordRecoveryFailure.invalidResponse =>
        'passwordRecoveryInvalidResponse',
      _ => 'passwordRecoveryFailed',
    });
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.primary,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.lock_reset_outlined,
                    size: 72,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 24),
                  AppText(
                    text: 'chooseNewPassword',
                    style: AppTextConstants.subheadingStyle(context),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: !_isPasswordVisible,
                    textInputAction: TextInputAction.next,
                    style: AppTextConstants.bodyStyle(context),
                    decoration:
                        recoveryInputDecoration(
                          context,
                          'newPassword',
                          Icons.lock_outline,
                        ).copyWith(
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _isPasswordVisible = !_isPasswordVisible,
                            ),
                            icon: Icon(
                              _isPasswordVisible
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return context.tr('passwordRequired');
                      }
                      if (value.length < 8) {
                        return context.tr('passwordTooShort');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: !_isPasswordVisible,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    style: AppTextConstants.bodyStyle(context),
                    decoration: recoveryInputDecoration(
                      context,
                      'confirmPassword',
                      Icons.lock_outline,
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return context.tr('confirmPasswordRequired');
                      }
                      if (value != _passwordController.text) {
                        return context.tr('passwordsDoNotMatch');
                      }
                      return null;
                    },
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    RecoveryErrorText(message: _errorMessage!),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: recoveryButtonStyle(),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : AppText(
                            text: 'resetPassword',
                            color: Colors.white,
                            style: AppTextConstants.bodyStyle(context).copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:ui' as ui;

import 'package:dawak/extensions/context_ext.dart';
import 'package:dawak/viewmodels/auth_viewmodel.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/authentication/password_recovery_widgets.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class ForgotPasswordSheet extends StatefulWidget {
  const ForgotPasswordSheet({super.key});

  @override
  State<ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<ForgotPasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isSubmitting) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final result = await context.read<AuthViewModel>().requestPasswordReset(
      email: _emailController.text,
    );
    if (!mounted) {
      return;
    }

    if (result.isSuccess) {
      Navigator.of(context).pop(_emailController.text.trim());
      return;
    }

    setState(() {
      _isSubmitting = false;
      _errorMessage = _recoveryErrorMessage(result, 'passwordRecoveryFailed');
    });
  }

  String _recoveryErrorMessage(
    PasswordRecoveryResult result,
    String fallbackKey,
  ) {
    if (result.message != null) {
      return result.message!;
    }
    return context.tr(switch (result.failure) {
      PasswordRecoveryFailure.connection => 'passwordRecoveryConnectionError',
      PasswordRecoveryFailure.invalidResponse =>
        'passwordRecoveryInvalidResponse',
      _ => fallbackKey,
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.stroke,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  AppText(
                    text: 'forgotPassword',
                    style: AppTextConstants.subheadingStyle(context),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  AppText(
                    text: 'passwordRecoveryEmailPrompt',
                    color: AppColors.grey,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: recoveryInputDecoration(
                      context,
                      'email',
                      Icons.email_outlined,
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty) {
                        return context.tr('emailRequired');
                      }
                      if (!RegExp(
                        r"^[\w-.]+@([\w-]+\.)+[\w-]{2,}$",
                      ).hasMatch(email)) {
                        return context.tr('emailInvalid');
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
                            text: 'sendVerificationCode',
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

class OtpVerificationResult<T extends Object> {
  const OtpVerificationResult.success(this.data)
    : isSuccess = true,
      message = null;

  const OtpVerificationResult.failure(this.message)
    : isSuccess = false,
      data = null;

  final bool isSuccess;
  final T? data;
  final String? message;
}

class OtpVerificationScreen<T extends Object> extends StatefulWidget {
  const OtpVerificationScreen({
    required this.email,
    required this.onVerify,
    required this.onResend,
    this.onSuccess,
    this.onSuccessCallback,
    super.key,
  }) : assert(
         onSuccess != null || onSuccessCallback != null,
         'Either onSuccess or onSuccessCallback must be provided.',
       );

  final String email;
  final Future<OtpVerificationResult<T>> Function(String otp) onVerify;
  final Future<ResendOtpResult> Function(String email) onResend;
  final Widget Function(BuildContext context, T data)? onSuccess;
  final Future<void> Function(BuildContext context, T data)? onSuccessCallback;

  @override
  State<OtpVerificationScreen<T>> createState() =>
      _OtpVerificationScreenState<T>();
}

class _OtpVerificationScreenState<T extends Object>
    extends State<OtpVerificationScreen<T>> {
  final _formKey = GlobalKey<FormState>();
  final _otpControllers = List.generate(6, (_) => TextEditingController());
  final _otpFocusNodes = List.generate(6, (_) => FocusNode());
  bool _isSubmitting = false;
  String? _errorMessage;
  Timer? _resendTimer;
  int _resendSecondsRemaining = 60;
  bool _isResending = false;

  String get _otp =>
      _otpControllers.map((controller) => controller.text).join();

  @override
  void initState() {
    super.initState();
    _startResendTimer();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_resendSecondsRemaining <= 1) {
        _resendTimer?.cancel();
        setState(() => _resendSecondsRemaining = 0);
      } else {
        setState(() => _resendSecondsRemaining--);
      }
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isSubmitting) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final result = await widget.onVerify(_otp.trim());
    if (!mounted) {
      return;
    }

    final data = result.data;
    if (!result.isSuccess || data == null) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = result.message ?? context.tr('passwordRecoveryFailed');
      });
      return;
    }

    if (widget.onSuccessCallback != null) {
      await widget.onSuccessCallback!(context, data);
    } else if (widget.onSuccess != null) {
      context.push(widget.onSuccess!(context, data));
    }
  }

  void _handleOtpChanged(int index, String value) {
    if (value.length == 1 && index < _otpFocusNodes.length - 1) {
      _otpFocusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _otpFocusNodes[index - 1].requestFocus();
    }
    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
  }

  Future<void> _resend() async {
    if (_resendSecondsRemaining > 0 || _isResending) return;
    setState(() {
      _isResending = true;
      _errorMessage = null;
    });
    final result = await widget.onResend(widget.email);
    if (!mounted) return;
    if (result.isSuccess) {
      setState(() {
        _isResending = false;
        _resendSecondsRemaining = 60;
      });
      _startResendTimer();
    } else {
      setState(() {
        _isResending = false;
        _errorMessage =
            result.message ??
            context.tr(switch (result.failure) {
              ResendOtpFailure.connection => 'passwordRecoveryConnectionError',
              ResendOtpFailure.invalidResponse =>
                'passwordRecoveryInvalidResponse',
              _ => 'resendOtpFailed',
            });
      });
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    for (final controller in _otpControllers) {
      controller.dispose();
    }
    for (final focusNode in _otpFocusNodes) {
      focusNode.dispose();
    }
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
                    Icons.mark_email_read_outlined,
                    size: 72,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 24),
                  AppText(
                    text: 'verifyYourEmail',
                    style: AppTextConstants.subheadingStyle(context),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr('passwordRecoveryOtpPrompt'),
                    textAlign: TextAlign.center,
                    style: AppTextConstants.bodyStyle(
                      context,
                    ).copyWith(color: AppColors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.email,
                    textAlign: TextAlign.center,
                    style: AppTextConstants.bodyStyle(context).copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    textDirection: ui.TextDirection.ltr,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(6, (index) {
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: TextFormField(
                            controller: _otpControllers[index],
                            focusNode: _otpFocusNodes[index],
                            autofocus: index == 0,
                            keyboardType: TextInputType.number,
                            textInputAction: index == 5
                                ? TextInputAction.done
                                : TextInputAction.next,
                            textDirection: ui.TextDirection.ltr,
                            textAlign: TextAlign.center,
                            maxLength: 1,
                            maxLengthEnforcement: MaxLengthEnforcement.enforced,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (value) =>
                                _handleOtpChanged(index, value),
                            onFieldSubmitted: (_) {
                              if (index == 5) {
                                _submit();
                              } else {
                                _otpFocusNodes[index + 1].requestFocus();
                              }
                            },
                            style: AppTextConstants.headingStyle(
                              context,
                            ).copyWith(fontSize: 24, color: AppColors.primary),
                            decoration: InputDecoration(
                              counterText: '',
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: AppColors.stroke),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: AppColors.primary,
                                  width: 2,
                                ),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Colors.redAccent,
                                ),
                              ),
                            ),
                            validator: index == 0
                                ? (_) => _otp.length == 6
                                      ? null
                                      : context.tr('otpInvalid')
                                : null,
                          ),
                        ),
                      );
                    }),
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
                            text: 'verifyCode',
                            color: Colors.white,
                            style: AppTextConstants.bodyStyle(context).copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _resendSecondsRemaining == 0 && !_isResending
                        ? _resend
                        : null,
                    child: _isResending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : AppText(
                            text: _resendSecondsRemaining == 0
                                ? 'resendOtp'
                                : context.tr(
                                    'resendOtpCountdown',
                                    namedArgs: {
                                      'seconds': _resendSecondsRemaining
                                          .toString(),
                                    },
                                  ),
                            translate: _resendSecondsRemaining == 0,
                            color: _resendSecondsRemaining == 0
                                ? AppColors.primary
                                : AppColors.grey,
                            style: AppTextConstants.bodyStyle(context).copyWith(
                              fontSize: 14,
                              color: _resendSecondsRemaining == 0
                                  ? AppColors.primary
                                  : AppColors.grey,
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

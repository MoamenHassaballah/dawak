import 'package:dawak/models/pharmacy_profile.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/session_expired_dialog.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

Future<PharmacyProfile?> showPharmacyEmailUpdateSheet(
  BuildContext context, {
  required String initialEmail,
  Future<PharmacyProfileResult> Function(String email)? onUpdate,
  Future<PharmacyProfileResult> Function(
    String currentEmail,
    String newEmail,
    String password,
  )?
  onUpdateWithCredentials,
  required Future<void> Function() onSessionExpired,
}) {
  return showModalBottomSheet<PharmacyProfile>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PharmacyEmailUpdateSheet(
      initialEmail: initialEmail,
      onUpdate: onUpdate,
      onUpdateWithCredentials: onUpdateWithCredentials,
      onSessionExpired: onSessionExpired,
    ),
  );
}

Future<bool?> showPharmacyPasswordUpdateSheet(
  BuildContext context, {
  required Future<PharmacyPasswordResult> Function(
    String currentPassword,
    String newPassword,
  )
  onUpdate,
  required Future<void> Function() onSessionExpired,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PharmacyPasswordUpdateSheet(
      onUpdate: onUpdate,
      onSessionExpired: onSessionExpired,
    ),
  );
}

class _PharmacyEmailUpdateSheet extends StatefulWidget {
  const _PharmacyEmailUpdateSheet({
    required this.initialEmail,
    this.onUpdate,
    this.onUpdateWithCredentials,
    required this.onSessionExpired,
  });

  final String initialEmail;
  final Future<PharmacyProfileResult> Function(String email)? onUpdate;
  final Future<PharmacyProfileResult> Function(
    String currentEmail,
    String newEmail,
    String password,
  )?
  onUpdateWithCredentials;
  final Future<void> Function() onSessionExpired;

  @override
  State<_PharmacyEmailUpdateSheet> createState() =>
      _PharmacyEmailUpdateSheetState();
}

class _PharmacyEmailUpdateSheetState extends State<_PharmacyEmailUpdateSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final TextEditingController _currentEmailController;
  late final TextEditingController _passwordController;
  bool _isPasswordObscured = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _currentEmailController = TextEditingController(text: widget.initialEmail);
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _currentEmailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    final result = widget.onUpdateWithCredentials != null
        ? await widget.onUpdateWithCredentials!(
            _currentEmailController.text.trim(),
            _emailController.text.trim(),
            _passwordController.text,
          )
        : await widget.onUpdate!(_emailController.text.trim());
    if (!mounted) {
      return;
    }
    setState(() => _isSaving = false);

    if (result.isSuccess && result.profile != null) {
      Navigator.of(context).pop(result.profile);
      return;
    }
    if (result.failure == PharmacyProfileFailure.unauthorized) {
      await showSessionExpiredDialog(context, onLogin: widget.onSessionExpired);
      return;
    }

    setState(() {
      _errorMessage = _failureMessage(context, result.failure, result.message);
    });
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'changeEmail',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.onUpdateWithCredentials != null) ...[
              TextFormField(
                controller: _currentEmailController,
                readOnly: true,
                decoration: _inputDecoration(
                  context: context,
                  label: 'currentEmail',
                  icon: Icons.email_outlined,
                ).copyWith(fillColor: AppColors.background),
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _emailController,
              autofocus: widget.onUpdateWithCredentials == null,
              keyboardType: TextInputType.emailAddress,
              textInputAction: widget.onUpdateWithCredentials == null
                  ? TextInputAction.done
                  : TextInputAction.next,
              onFieldSubmitted: widget.onUpdateWithCredentials == null
                  ? (_) => _submit()
                  : null,
              decoration: _inputDecoration(
                context: context,
                label: widget.onUpdateWithCredentials == null
                    ? 'email'
                    : 'newEmail',
                icon: widget.onUpdateWithCredentials == null
                    ? Icons.email_outlined
                    : Icons.mark_email_read_outlined,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return context.tr('emailRequired');
                }
                if (widget.onUpdateWithCredentials != null &&
                    value.trim().toLowerCase() ==
                    _currentEmailController.text.trim().toLowerCase()) {
                  return context.tr('newEmailMustBeDifferent');
                }
                if (!RegExp(
                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                ).hasMatch(value.trim())) {
                  return context.tr('emailInvalid');
                }
                return null;
              },
            ),
            if (widget.onUpdateWithCredentials != null) ...[
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordController,
              obscureText: _isPasswordObscured,
              textInputAction: TextInputAction.done,
              decoration: _inputDecoration(
                context: context,
                label: 'password',
                icon: Icons.lock_outline,
                suffixIcon: IconButton(
                  onPressed: () => setState(
                    () => _isPasswordObscured = !_isPasswordObscured,
                  ),
                  icon: Icon(
                    _isPasswordObscured
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (value) => value == null || value.isEmpty
                  ? context.tr('passwordRequired')
                  : null,
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              _ErrorMessage(message: _errorMessage!),
            ],
            const SizedBox(height: 20),
            _SheetActions(onSave: _submit, isSaving: _isSaving),
          ],
        ),
      ),
    );
  }
}

class _PharmacyPasswordUpdateSheet extends StatefulWidget {
  const _PharmacyPasswordUpdateSheet({
    required this.onUpdate,
    required this.onSessionExpired,
  });

  final Future<PharmacyPasswordResult> Function(
    String currentPassword,
    String newPassword,
  )
  onUpdate;
  final Future<void> Function() onSessionExpired;

  @override
  State<_PharmacyPasswordUpdateSheet> createState() =>
      _PharmacyPasswordUpdateSheetState();
}

class _PharmacyPasswordUpdateSheetState
    extends State<_PharmacyPasswordUpdateSheet> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    final result = await widget.onUpdate(
      _currentPasswordController.text,
      _newPasswordController.text,
    );
    if (!mounted) {
      return;
    }
    setState(() => _isSaving = false);

    if (result.isSuccess) {
      Navigator.of(context).pop(true);
      return;
    }
    if (result.failure == PharmacyProfileFailure.unauthorized) {
      await showSessionExpiredDialog(context, onLogin: widget.onSessionExpired);
      return;
    }

    setState(() {
      _errorMessage = _failureMessage(context, result.failure, result.message);
    });
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool obscureText,
    required VoidCallback onToggleObscure,
    required String? Function(String?) validator,
    required TextInputAction textInputAction,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: textInputAction,
      decoration: _inputDecoration(
        context: context,
        label: label,
        icon: Icons.lock_outline,
        suffixIcon: IconButton(
          onPressed: onToggleObscure,
          tooltip: context.tr('togglePasswordVisibility'),
          icon: Icon(
            obscureText
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
        ),
      ),
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'changePassword',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _passwordField(
              controller: _currentPasswordController,
              label: 'currentPassword',
              obscureText: _obscureCurrentPassword,
              textInputAction: TextInputAction.next,
              onToggleObscure: () => setState(
                () => _obscureCurrentPassword = !_obscureCurrentPassword,
              ),
              validator: (value) => value == null || value.isEmpty
                  ? context.tr('currentPasswordRequired')
                  : null,
            ),
            const SizedBox(height: 14),
            _passwordField(
              controller: _newPasswordController,
              label: 'newPassword',
              obscureText: _obscureNewPassword,
              textInputAction: TextInputAction.done,
              onToggleObscure: () =>
                  setState(() => _obscureNewPassword = !_obscureNewPassword),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return context.tr('newPasswordRequired');
                }
                if (value.length < 8) {
                  return context.tr('passwordTooShort');
                }
                return null;
              },
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              _ErrorMessage(message: _errorMessage!),
            ],
            const SizedBox(height: 20),
            _SheetActions(onSave: _submit, isSaving: _isSaving),
          ],
        ),
      ),
    );
  }
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(title),
                style: AppTextConstants.subheadingStyle(
                  context,
                ).copyWith(color: AppColors.primary, fontSize: 20),
              ),
              const SizedBox(height: 18),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetActions extends StatelessWidget {
  const _SheetActions({required this.onSave, required this.isSaving});

  final VoidCallback onSave;
  final bool isSaving;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: isSaving ? null : () => Navigator.of(context).maybePop(),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(color: AppColors.stroke),
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
            child: Text(context.tr('cancel')),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: isSaving ? null : onSave,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
            child: isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(context.tr('save')),
          ),
        ),
      ],
    );
  }
}

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade700, size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: Colors.red.shade700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

String _failureMessage(
  BuildContext context,
  PharmacyProfileFailure? failure,
  String? message,
) {
  if (message?.trim().isNotEmpty == true) {
    return message!.trim();
  }
  return switch (failure) {
    PharmacyProfileFailure.connection => context.tr('profileConnectionError'),
    PharmacyProfileFailure.unauthorized => context.tr(
      'profileUnauthorizedError',
    ),
    PharmacyProfileFailure.forbidden => context.tr('profileForbiddenError'),
    PharmacyProfileFailure.missingSession ||
    PharmacyProfileFailure.storage => context.tr('profileSessionError'),
    _ => context.tr('profileSaveFailed'),
  };
}

InputDecoration _inputDecoration({
  required BuildContext context,
  required String label,
  required IconData icon,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    labelText: context.tr(label),
    prefixIcon: Icon(icon),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  );
}

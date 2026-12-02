import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

Future<void> showPharmacyEmailUpdateSheet(
  BuildContext context, {
  required String initialEmail,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PharmacyEmailUpdateSheet(initialEmail: initialEmail),
  );
}

Future<void> showPharmacyPasswordUpdateSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _PharmacyPasswordUpdateSheet(),
  );
}

class _PharmacyEmailUpdateSheet extends StatefulWidget {
  const _PharmacyEmailUpdateSheet({required this.initialEmail});

  final String initialEmail;

  @override
  State<_PharmacyEmailUpdateSheet> createState() =>
      _PharmacyEmailUpdateSheetState();
}

class _PharmacyEmailUpdateSheetState extends State<_PharmacyEmailUpdateSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  bool _showApiNotice = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _showApiNotice = true);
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
            TextFormField(
              controller: _emailController,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _save(),
              decoration: _inputDecoration(
                context: context,
                label: 'email',
                icon: Icons.email_outlined,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return context.tr('emailRequired');
                }
                if (!RegExp(
                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                ).hasMatch(value.trim())) {
                  return context.tr('emailInvalid');
                }
                return null;
              },
            ),
            if (_showApiNotice) ...[
              const SizedBox(height: 12),
              _ApiNotice(message: context.tr('pharmacySecurityApiPending')),
            ],
            const SizedBox(height: 20),
            _SheetActions(onSave: _save),
          ],
        ),
      ),
    );
  }
}

class _PharmacyPasswordUpdateSheet extends StatefulWidget {
  const _PharmacyPasswordUpdateSheet();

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
  bool _showApiNotice = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _showApiNotice = true);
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
            if (_showApiNotice) ...[
              const SizedBox(height: 12),
              _ApiNotice(message: context.tr('pharmacySecurityApiPending')),
            ],
            const SizedBox(height: 20),
            _SheetActions(onSave: _save),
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
  const _SheetActions({required this.onSave});

  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).maybePop(),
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
            onPressed: onSave,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
            child: Text(context.tr('save')),
          ),
        ),
      ],
    );
  }
}

class _ApiNotice extends StatelessWidget {
  const _ApiNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: AppColors.primary, size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: AppColors.primary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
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

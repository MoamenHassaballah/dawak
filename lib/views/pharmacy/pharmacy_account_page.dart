import 'package:dawak/extensions/context_ext.dart';
import 'package:dawak/models/pharmacy_profile.dart';
import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/auth_viewmodel.dart';
import 'package:dawak/views/authentication/password_recovery_flow.dart';
import 'package:dawak/views/authentication/login_screen.dart';
import 'package:dawak/views/pharmacy/pharmacy_edit_account_page.dart';
import 'package:dawak/views/pharmacy/pharmacy_account_update_sheets.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:dawak/views/widgets/language_selection_section.dart';
import 'package:dawak/views/widgets/session_expired_dialog.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class PharmacyAccountPage extends StatefulWidget {
  const PharmacyAccountPage({super.key, this.sessionStorage, this.viewModel});

  final AuthSessionStorage? sessionStorage;
  final PharmacyViewModel? viewModel;

  @override
  State<PharmacyAccountPage> createState() => _PharmacyAccountPageState();
}

class _PharmacyAccountPageState extends State<PharmacyAccountPage> {
  late final AuthSessionStorage _sessionStorage;
  late final PharmacyViewModel _viewModel;
  late final bool _ownsViewModel;
  late Future<PharmacyProfileResult> _profileFuture;
  bool _isSigningOut = false;
  bool _sessionExpiredDialogScheduled = false;

  @override
  void initState() {
    super.initState();
    _sessionStorage = widget.sessionStorage ?? SecureAuthSessionStorage();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ?? PharmacyViewModel(sessionStorage: _sessionStorage);
    _profileFuture = _viewModel.getProfile();
  }

  @override
  void dispose() {
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _signOut() async {
    setState(() => _isSigningOut = true);
    try {
      await _sessionStorage.clearSession();
      await OneSignalService.logout();
    } on PlatformException {
      if (!mounted) {
        return;
      }
      setState(() => _isSigningOut = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.tr('signOutFailed'))));
      return;
    }

    if (!mounted) {
      return;
    }
    context.pushAndRemoveUntil(const LoginScreen(), (route) => false);
  }

  Future<void> _handleExpiredSession() async {
    var sessionClearFailed = false;
    try {
      await _sessionStorage.clearSession();
    } on PlatformException {
      sessionClearFailed = true;
    }
    try {
      await OneSignalService.logout();
    } on PlatformException {
      sessionClearFailed = true;
    }

    if (!mounted) {
      return;
    }
    if (sessionClearFailed) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.tr('signOutFailed'))));
    }
    context.pushAndRemoveUntil(const LoginScreen(), (route) => false);
  }

  void _scheduleSessionExpiredDialog() {
    if (_sessionExpiredDialogScheduled || !mounted) {
      return;
    }
    _sessionExpiredDialogScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      showSessionExpiredDialog(context, onLogin: _handleExpiredSession);
    });
  }

  Future<void> _openEditAccount(PharmacyProfile profile) async {
    final updatedProfile = await context.push<PharmacyProfile>(
      PharmacyEditAccountPage(
        initialProfile: profile,
        viewModel: _viewModel,
        onSessionExpired: _handleExpiredSession,
      ),
    );
    if (!mounted || updatedProfile == null) {
      return;
    }

    setState(() {
      _profileFuture = Future.value(
        PharmacyProfileResult.success(updatedProfile),
      );
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.tr('profileUpdateSuccess'))));
  }

  Future<void> _openEmailUpdate(PharmacyProfile profile) async {
    final updatedProfile = await showPharmacyEmailUpdateSheet(
      context,
      initialEmail: profile.email,
      onUpdateWithCredentials: (currentEmail, newEmail, password) =>
          _updatePharmacyEmail(profile, currentEmail, newEmail, password),
      onSessionExpired: _handleExpiredSession,
    );
    if (!mounted || updatedProfile == null) {
      return;
    }

    setState(() {
      _profileFuture = Future.value(
        PharmacyProfileResult.success(updatedProfile),
      );
    });
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const AppText(text: 'emailUpdateSuccessTitle'),
        content: const AppText(text: 'emailUpdateSuccess'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const AppText(text: 'ok'),
          ),
        ],
      ),
    );
  }

  Future<PharmacyProfileResult> _updatePharmacyEmail(
    PharmacyProfile profile,
    String currentEmail,
    String newEmail,
    String password,
  ) async {
    final authViewModel = context.read<AuthViewModel>();
    final otpSendFailedMessage = context.tr('emailOtpSendFailed');
    final loginResult = await authViewModel.login(
      email: currentEmail,
      password: password,
    );
    if (!loginResult.isSuccess) {
      return PharmacyProfileResult.failure(
        PharmacyProfileFailure.server,
        message: _emailUpdateLoginError(loginResult),
      );
    }

    final emailUpdateResult = await _viewModel.updateEmail(
      currentProfile: profile,
      email: newEmail,
    );
    if (!emailUpdateResult.isSuccess) {
      return PharmacyProfileResult.failure(
        PharmacyProfileFailure.server,
        message: emailUpdateResult.message ?? otpSendFailedMessage,
      );
    }

    if (!mounted) {
      return const PharmacyProfileResult.failure(PharmacyProfileFailure.server);
    }
    final otpVerificationFailedMessage = context.tr(
      'emailOtpVerificationFailed',
    );
    final verification = await context.push<PharmacyProfile>(
      OtpVerificationScreen<PharmacyProfile>(
        email: newEmail,
        onVerify: (otp) async {
          final fallbackMessage = otpVerificationFailedMessage;
          final result = await _viewModel.verifyEmail(
            currentProfile: profile,
            email: newEmail,
            otp: otp,
          );
          if (result.isSuccess && result.profile != null) {
            return OtpVerificationResult.success(result.profile!);
          }
          return OtpVerificationResult.failure(
            result.message ?? fallbackMessage,
          );
        },
        onResend: (email) => authViewModel.resendSignupOtp(email: email),
        onSuccessCallback: (screenContext, response) async {
          screenContext.pop(response);
        },
      ),
    );
    if (!mounted || verification == null) {
      return const PharmacyProfileResult.failure(PharmacyProfileFailure.server);
    }

    return PharmacyProfileResult.success(verification);
  }

  String _emailUpdateLoginError(LoginResult result) {
    final serverMessage = result.response?.message?.trim();
    if (serverMessage?.isNotEmpty == true) {
      return serverMessage!;
    }
    return switch (result.failure) {
      LoginFailure.connection => context.tr('profileConnectionError'),
      LoginFailure.invalidCredentials => context.tr('loginInvalidCredentials'),
      LoginFailure.rateLimited => context.tr('loginRateLimited'),
      _ => context.tr('emailCredentialsInvalid'),
    };
  }

  Future<void> _openPasswordUpdate() async {
    final didUpdate = await showPharmacyPasswordUpdateSheet(
      context,
      onUpdate: (currentPassword, newPassword) => _viewModel.updatePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      ),
      onSessionExpired: _handleExpiredSession,
    );
    if (!mounted || didUpdate != true) {
      return;
    }
    await _showPasswordUpdatedDialog();
  }

  Future<void> _showPasswordUpdatedDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('passwordUpdatedTitle')),
        content: Text(context.tr('passwordUpdatedRelogin')),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await _signOut();
            },
            child: Text(context.tr('ok')),
          ),
        ],
      ),
    );
  }

  String _statusLabel(String? status) {
    final value = status?.trim();
    if (value == null || value.isEmpty) {
      return context.tr('accountStatusUnavailable');
    }
    return switch (value.toLowerCase()) {
      'active' || 'approved' || 'verified' => context.tr('accountStatusActive'),
      'pending' ||
      'under_review' ||
      'under review' => context.tr('accountStatusPending'),
      'inactive' ||
      'disabled' ||
      'suspended' ||
      'blocked' ||
      'rejected' => context.tr('accountStatusInactive'),
      _ => value,
    };
  }

  Color _statusColor(String? status) {
    return switch (status?.trim().toLowerCase()) {
      'active' || 'approved' || 'verified' => AppColors.accent2,
      'pending' || 'under_review' || 'under review' => Colors.orange.shade800,
      'inactive' ||
      'disabled' ||
      'suspended' ||
      'blocked' ||
      'rejected' => Colors.red.shade700,
      _ => AppColors.grey,
    };
  }

  Widget _detail({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.grey),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextConstants.bodyStyle(
                    context,
                  ).copyWith(color: AppColors.grey, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: AppTextConstants.bodyStyle(
                    context,
                  ).copyWith(color: AppColors.primary, fontSize: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _profileFailureMessage(PharmacyProfileResult result) {
    final message = result.message?.trim();
    if (message?.isNotEmpty == true) {
      return message!;
    }
    return switch (result.failure) {
      PharmacyProfileFailure.missingSession => context.tr(
        'profileSessionError',
      ),
      PharmacyProfileFailure.connection => context.tr('profileConnectionError'),
      PharmacyProfileFailure.unauthorized => context.tr(
        'profileUnauthorizedError',
      ),
      PharmacyProfileFailure.forbidden => context.tr('profileForbiddenError'),
      PharmacyProfileFailure.invalidResponse => context.tr('profileLoadFailed'),
      PharmacyProfileFailure.storage => context.tr('profileSessionError'),
      _ => context.tr('pharmacyAccountLoadFailed'),
    };
  }

  Widget _profileImage(String? imageUrl) {
    final image = imageUrl?.trim();
    if (image == null || image.isEmpty) {
      return Icon(
        Icons.local_pharmacy_outlined,
        color: AppColors.primary,
        size: 58,
      );
    }
    final separator = image.contains('?') ? '&' : '?';
    return ClipOval(
      child: Image.network(
        '$image${separator}t=${DateTime.now().millisecondsSinceEpoch}',
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(
          Icons.local_pharmacy_outlined,
          color: AppColors.primary,
          size: 58,
        ),
      ),
    );
  }

  Widget _buildAccount(PharmacyProfile profile) {
    final displayName = profile.name.trim().isNotEmpty
        ? profile.name
        : context.tr('pharmacyAccount');
    final description = profile.description ?? "";
    final statusColor = _statusColor(profile.status);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('myAccount'),
            style: AppTextConstants.headingStyle(
              context,
            ).copyWith(color: AppColors.primary, fontSize: 24),
          ),
          const SizedBox(height: 20),
          Center(
            child: Column(
              children: [
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    color: AppColors.decoration,
                    shape: BoxShape.circle,
                  ),
                  child: _profileImage(profile.image),
                ),
                const SizedBox(height: 12),
                AppText(
                  text: displayName,
                  textAlign: TextAlign.center,
                  style: AppTextConstants.subheadingStyle(
                    context,
                  ).copyWith(color: AppColors.primary, fontSize: 20),
                ),
                if (description.isEmpty) const SizedBox(height: 8),

                if (description.isNotEmpty) ...{
                  AppText(
                    text: description,
                    textAlign: TextAlign.center,
                    color: AppColors.grey,
                    style: AppTextConstants.bodyStyle(
                      context,
                    ).copyWith(color: AppColors.grey, fontSize: 15),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 8),
                },

                DecoratedBox(
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, size: 9, color: statusColor),
                        const SizedBox(width: 7),
                        Text(
                          '${context.tr('accountStatus')}: ${_statusLabel(profile.status)}',
                          style: AppTextConstants.bodyStyle(
                            context,
                          ).copyWith(color: statusColor, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () => _openEditAccount(profile),
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 17,
                    color: AppColors.primary,
                  ),
                  label: Text(
                    context.tr('editAccountData'),
                    style: AppTextConstants.bodyStyle(
                      context,
                    ).copyWith(color: AppColors.primary, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr('personalInformation'),
            style: AppTextConstants.subheadingStyle(
              context,
            ).copyWith(color: AppColors.primary, fontSize: 17),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                _detail(
                  icon: Icons.local_pharmacy_outlined,
                  label: context.tr('pharmacyName'),
                  value: displayName,
                ),
                Divider(color: AppColors.stroke),
                _detail(
                  icon: Icons.email_outlined,
                  label: context.tr('email'),
                  value: profile.email,
                ),
                Divider(color: AppColors.stroke),
                _detail(
                  icon: Icons.phone_outlined,
                  label: context.tr('phone'),
                  value: profile.phone,
                ),
                Divider(color: AppColors.stroke),
                _detail(
                  icon: Icons.location_on_outlined,
                  label: context.tr('address'),
                  value: profile.address,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            context.tr('securityAndPrivacy'),
            style: AppTextConstants.subheadingStyle(
              context,
            ).copyWith(color: AppColors.primary, fontSize: 17),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                _accountAction(
                  icon: Icons.email_outlined,
                  title: context.tr('changeEmail'),
                  onTap: () => _openEmailUpdate(profile),
                ),
                Divider(color: AppColors.stroke),
                _accountAction(
                  icon: Icons.lock_outline,
                  title: context.tr('changePassword'),
                  onTap: _openPasswordUpdate,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const LanguageSelectionSection(),
          const SizedBox(height: 24),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: ListTile(
              leading: Icon(Icons.logout, color: Colors.red.shade700),
              title: Text(
                context.tr('signOut'),
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(color: Colors.red.shade700, fontSize: 15),
              ),
              trailing: _isSigningOut
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.arrow_forward_ios_outlined,
                      size: 17,
                      color: AppColors.grey,
                    ),
              onTap: _isSigningOut ? null : _signOut,
            ),
          ),
        ],
      ),
    );
  }

  Widget _accountAction({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: AppColors.primary),
        title: Text(
          title,
          style: AppTextConstants.bodyStyle(
            context,
          ).copyWith(color: AppColors.primary, fontSize: 15),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios_outlined,
          size: 17,
          color: AppColors.grey,
        ),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PharmacyProfileResult>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final result = snapshot.data;
        if (result?.failure == PharmacyProfileFailure.unauthorized) {
          _scheduleSessionExpiredDialog();
        }
        if (snapshot.hasError || result == null || !result.isSuccess) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  result == null
                      ? context.tr('pharmacyAccountLoadFailed')
                      : _profileFailureMessage(result),
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _profileFuture = _viewModel.getProfile();
                  }),
                  child: Text(context.tr('retry')),
                ),
              ],
            ),
          );
        }
        return _buildAccount(result.profile!);
      },
    );
  }
}

import 'package:dawak/extensions/context_ext.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/views/authentication/login_screen.dart';
import 'package:dawak/views/pharmacy/pharmacy_edit_account_page.dart';
import 'package:dawak/views/pharmacy/pharmacy_account_update_sheets.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PharmacyAccountPage extends StatefulWidget {
  const PharmacyAccountPage({super.key, this.sessionStorage});

  final AuthSessionStorage? sessionStorage;

  @override
  State<PharmacyAccountPage> createState() => _PharmacyAccountPageState();
}

class _PharmacyAccountPageState extends State<PharmacyAccountPage> {
  late final AuthSessionStorage _sessionStorage;
  late Future<_PharmacyAccountInfo> _accountFuture;
  bool _isSigningOut = false;

  @override
  void initState() {
    super.initState();
    _sessionStorage = widget.sessionStorage ?? SecureAuthSessionStorage();
    _accountFuture = _loadAccount();
  }

  Future<_PharmacyAccountInfo> _loadAccount() async {
    final values = await Future.wait([
      _sessionStorage.readFirstName(),
      _sessionStorage.readAccountStatus(),
    ]);
    return _PharmacyAccountInfo(name: values[0], status: values[1]);
  }

  Future<void> _signOut() async {
    setState(() => _isSigningOut = true);
    try {
      await _sessionStorage.clearSession();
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

  Future<void> _openEditAccount(_PharmacyAccountInfo info) async {
    await context.push<void>(
      PharmacyEditAccountPage(
        initialName: info.name ?? '',
        initialStatus: info.status,
      ),
    );
  }

  Future<void> _openEmailUpdate() async {
    await showPharmacyEmailUpdateSheet(context);
  }

  Future<void> _openPasswordUpdate() async {
    await showPharmacyPasswordUpdateSheet(context);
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

  Widget _buildAccount(_PharmacyAccountInfo info) {
    final displayName = info.name?.trim().isNotEmpty == true
        ? info.name!
        : context.tr('pharmacyAccount');
    final statusColor = _statusColor(info.status);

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
                  child: Icon(
                    Icons.local_pharmacy_outlined,
                    color: AppColors.primary,
                    size: 58,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  displayName,
                  textAlign: TextAlign.center,
                  style: AppTextConstants.subheadingStyle(
                    context,
                  ).copyWith(color: AppColors.primary, fontSize: 20),
                ),
                const SizedBox(height: 8),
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
                          '${context.tr('accountStatus')}: ${_statusLabel(info.status)}',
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
                  onPressed: () => _openEditAccount(info),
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
                  value: context.tr('notProvided'),
                ),
                Divider(color: AppColors.stroke),
                _detail(
                  icon: Icons.phone_outlined,
                  label: context.tr('phone'),
                  value: context.tr('notProvided'),
                ),
                Divider(color: AppColors.stroke),
                _detail(
                  icon: Icons.location_on_outlined,
                  label: context.tr('address'),
                  value: context.tr('notProvided'),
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
                  onTap: _openEmailUpdate,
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
    return FutureBuilder<_PharmacyAccountInfo>(
      future: _accountFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || snapshot.data == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.tr('pharmacyAccountLoadFailed')),
                TextButton(
                  onPressed: () => setState(() {
                    _accountFuture = _loadAccount();
                  }),
                  child: Text(context.tr('retry')),
                ),
              ],
            ),
          );
        }
        return _buildAccount(snapshot.data!);
      },
    );
  }
}

class _PharmacyAccountInfo {
  const _PharmacyAccountInfo({required this.name, required this.status});

  final String? name;
  final String? status;
}

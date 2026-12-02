import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class PharmacyEditAccountPage extends StatefulWidget {
  const PharmacyEditAccountPage({
    super.key,
    required this.initialName,
    this.initialStatus,
  });

  final String initialName;
  final String? initialStatus;

  @override
  State<PharmacyEditAccountPage> createState() =>
      _PharmacyEditAccountPageState();
}

class _PharmacyEditAccountPageState extends State<PharmacyEditAccountPage> {
  late final TextEditingController _nameController;
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        style: AppTextConstants.bodyStyle(
          context,
        ).copyWith(color: AppColors.primary, fontSize: 15),
        decoration: InputDecoration(
          labelText: context.tr(label),
          prefixIcon: Icon(icon, color: AppColors.grey, size: 19),
          filled: true,
          fillColor: Colors.white,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.stroke),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.primary),
          ),
        ),
      ),
    );
  }

  String _statusLabel() {
    final status = widget.initialStatus?.trim();
    if (status == null || status.isEmpty) {
      return context.tr('accountStatusUnavailable');
    }
    return switch (status.toLowerCase()) {
      'active' || 'approved' || 'verified' => context.tr('accountStatusActive'),
      'pending' ||
      'under_review' ||
      'under review' => context.tr('accountStatusPending'),
      'inactive' ||
      'disabled' ||
      'suspended' ||
      'blocked' ||
      'rejected' => context.tr('accountStatusInactive'),
      _ => status,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(
                      Icons.arrow_back_ios_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      context.tr('editPharmacyProfile'),
                      style: AppTextConstants.subheadingStyle(
                        context,
                      ).copyWith(color: AppColors.primary, fontSize: 21),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${context.tr('accountStatus')}: ${_statusLabel()}',
                              style: AppTextConstants.bodyStyle(context)
                                  .copyWith(
                                    color: AppColors.primary,
                                    fontSize: 14,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          _field(
                            controller: _nameController,
                            label: 'pharmacyName',
                            icon: Icons.local_pharmacy_outlined,
                            keyboardType: TextInputType.name,
                          ),
                          _field(
                            controller: _emailController,
                            label: 'email',
                            icon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                          ),
                          _field(
                            controller: _phoneController,
                            label: 'phone',
                            icon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                          ),
                          _field(
                            controller: _addressController,
                            label: 'address',
                            icon: Icons.location_on_outlined,
                            keyboardType: TextInputType.streetAddress,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.tr('pharmacyProfileApiPending'),
                      textAlign: TextAlign.center,
                      style: AppTextConstants.bodyStyle(
                        context,
                      ).copyWith(color: AppColors.grey, fontSize: 13),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              side: BorderSide(color: AppColors.stroke),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: Text(context.tr('cancel')),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: Text(context.tr('save')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

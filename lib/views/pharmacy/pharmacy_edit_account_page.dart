import 'dart:io';

import 'package:dawak/extensions/context_ext.dart';
import 'package:dawak/models/pharmacy_profile.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
import 'package:dawak/views/authentication/select_address_page.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/session_expired_dialog.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

class PharmacyEditAccountPage extends StatefulWidget {
  const PharmacyEditAccountPage({
    super.key,
    required this.initialProfile,
    required this.viewModel,
    required this.onSessionExpired,
  });

  final PharmacyProfile initialProfile;
  final PharmacyViewModel viewModel;
  final Future<void> Function() onSessionExpired;

  @override
  State<PharmacyEditAccountPage> createState() =>
      _PharmacyEditAccountPageState();
}

class _PharmacyEditAccountPageState extends State<PharmacyEditAccountPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  double? _latitude;
  double? _longitude;
  final _imagePicker = ImagePicker();
  Uint8List? _selectedImageBytes;
  String? _selectedImageContentType;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialProfile.name);
    _descriptionController = TextEditingController(
      text: widget.initialProfile.description ?? '',
    );
    _emailController = TextEditingController(text: widget.initialProfile.email);
    _phoneController = TextEditingController(text: widget.initialProfile.phone);
    _addressController = TextEditingController(
      text: widget.initialProfile.address,
    );
    _latitude = widget.initialProfile.latitude;
    _longitude = widget.initialProfile.longitude;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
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
    String? Function(String?)? validator,
    bool readOnly = false,
    int maxLines = 1,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        readOnly: readOnly,
        onTap: onTap,
        maxLines: maxLines,
        validator: validator,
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

  Future<void> _save() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSaving = true);
    final result = await widget.viewModel.updateProfile(
      currentProfile: widget.initialProfile,
      name: _nameController.text,
      description: _descriptionController.text,
      phone: _phoneController.text,
      address: _addressController.text,
      latitude: _latitude,
      longitude: _longitude,
      profileImageBytes: _selectedImageBytes,
      profileImageContentType: _selectedImageContentType,
    );
    if (!mounted) {
      return;
    }
    setState(() => _isSaving = false);

    if (result.isSuccess) {
      Navigator.of(context).pop(result.profile);
      return;
    }
    if (result.failure == PharmacyProfileFailure.unauthorized) {
      await showSessionExpiredDialog(context, onLogin: widget.onSessionExpired);
      return;
    }

    final message = result.message?.trim();
    final fallback = switch (result.failure) {
      PharmacyProfileFailure.connection => context.tr('profileConnectionError'),
      PharmacyProfileFailure.forbidden => context.tr('profileForbiddenError'),
      PharmacyProfileFailure.missingSession ||
      PharmacyProfileFailure.storage => context.tr('profileSessionError'),
      _ => context.tr('profileSaveFailed'),
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message?.isNotEmpty == true ? message! : fallback),
      ),
    );
  }

  Future<void> _selectProfileImage() async {
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (image == null) {
        return;
      }

      final imageBytes = await image.readAsBytes();
      if (!mounted) {
        return;
      }
      setState(() {
        _selectedImageBytes = imageBytes;
        _selectedImageContentType = image.mimeType;
      });
    } on PlatformException {
      _showImageSelectionError();
    } on FileSystemException {
      _showImageSelectionError();
    }
  }

  void _showImageSelectionError() {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('profileImagePickFailed'))),
    );
  }

  Future<void> _selectAddress() async {
    final initialSelection = _latitude == null || _longitude == null
        ? null
        : SelectedAddress(
            latitude: _latitude!,
            longitude: _longitude!,
            address: _addressController.text,
          );
    final selection = await context.push<SelectedAddress>(
      SelectAddressPage(initialSelection: initialSelection),
    );
    if (!mounted || selection == null) return;
    setState(() {
      _addressController.text = selection.address;
      _latitude = selection.latitude;
      _longitude = selection.longitude;
    });
  }

  Widget _avatar() {
    return Tooltip(
      message: context.tr('selectProfileImage'),
      child: InkWell(
        onTap: _selectProfileImage,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 124,
          height: 124,
          child: Stack(
            children: [
              Container(
                width: 124,
                height: 124,
                decoration: BoxDecoration(
                  color: AppColors.decoration,
                  shape: BoxShape.circle,
                ),
                child: ClipOval(
                  child: _selectedImageBytes != null
                      ? Image.memory(
                          _selectedImageBytes!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.local_pharmacy_outlined,
                            color: AppColors.primary,
                            size: 58,
                          ),
                        )
                      : widget.initialProfile.image?.isNotEmpty == true
                      ? Image.network(
                          widget.initialProfile.image!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.local_pharmacy_outlined,
                            color: AppColors.primary,
                            size: 58,
                          ),
                        )
                      : Icon(
                          Icons.local_pharmacy_outlined,
                          color: AppColors.primary,
                          size: 58,
                        ),
                ),
              ),
              Positioned(
                right: 2,
                bottom: 2,
                child: CircleAvatar(
                  radius: 17,
                  backgroundColor: Colors.white,
                  child: Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _statusLabel() {
    final status = widget.initialProfile.status.trim();
    if (status.isEmpty) {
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
                    Center(child: _avatar()),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          children: [
                            _field(
                              controller: _nameController,
                              label: 'pharmacyName',
                              icon: Icons.local_pharmacy_outlined,
                              keyboardType: TextInputType.name,
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? context.tr('nameRequired')
                                  : null,
                            ),
                            _field(
                              controller: _descriptionController,
                              label: 'description',
                              icon: Icons.description_outlined,
                              keyboardType: TextInputType.multiline,
                              maxLines: 3,
                            ),
                            _field(
                              controller: _emailController,
                              label: 'email',
                              icon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              readOnly: true,
                            ),
                            _field(
                              controller: _phoneController,
                              label: 'phone',
                              icon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return context.tr('phoneRequired');
                                }
                                if (!RegExp(
                                  r'^\+?[0-9]{7,15}$',
                                ).hasMatch(value.trim())) {
                                  return context.tr('phoneInvalid');
                                }
                                return null;
                              },
                            ),
                            _field(
                              controller: _addressController,
                              label: 'address',
                              icon: Icons.location_on_outlined,
                              keyboardType: TextInputType.streetAddress,
                              readOnly: true,
                              onTap: _selectAddress,
                            ),
                          ],
                        ),
                      ),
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
                            onPressed: _isSaving ? null : _save,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(context.tr('save')),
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

import 'dart:async';
import 'dart:io';

import 'package:dawak/network/socket_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/patient_viewmodel.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/patient_request_widget.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

class PatientRequestPage extends StatefulWidget {
  const PatientRequestPage({super.key, this.viewModel, this.responseStream});

  final PatientViewModel? viewModel;
  final Stream<Map<String, dynamic>>? responseStream;

  @override
  State<PatientRequestPage> createState() => _PatientRequestPageState();
}

class _PatientRequestPageState extends State<PatientRequestPage> {
  late final PatientViewModel _patientViewModel;
  late final bool _ownsViewModel;
  late Future<PatientProfileResult> _profileFuture;
  late final AuthSessionStorage _sessionStorage;
  StreamSubscription<Map<String, dynamic>>? _responseSubscription;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _patientViewModel = widget.viewModel ?? PatientViewModel();
    _profileFuture = _patientViewModel.getProfile();
    _sessionStorage = SecureAuthSessionStorage();
    final responseStream = widget.responseStream;
    if (responseStream == null) {
      _initializeSocket();
    } else {
      _responseSubscription = responseStream.listen(_handleNewResponse);
    }
  }

  @override
  void dispose() {
    if (_ownsViewModel) {
      _patientViewModel.dispose();
    }
    final responseSubscription = _responseSubscription;
    if (responseSubscription != null) {
      unawaited(responseSubscription.cancel());
    }
    SocketService.instance.stopListeningForNewResponse();
    super.dispose();
  }

  Future<void> _openCreateRequestDialog() async {
    final result = await showDialog<PatientRequestResult>(
      context: context,
      builder: (context) => _CreateRequestDialog(
        onCreateRequest: (name) => _patientViewModel.createRequest(name: name),
      ),
    );
    if (!mounted || result == null) {
      return;
    }

    final message = result.message?.trim();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message?.isNotEmpty == true ? message! : context.tr('requestCreated'),
        ),
      ),
    );
  }

  Future<void> _initializeSocket() async {
    try {
      final accessToken = await _sessionStorage.readAccessToken();

      if (!mounted || accessToken == null || accessToken.isEmpty) {
        debugPrint('No access token found.');
        return;
      }

      await SocketService.instance.connect(accessToken);

      if (!mounted) return;

      SocketService.instance.listenForNewResponse(_handleNewResponse);
    } catch (error) {
      debugPrint('Socket initialization error: $error');
    }
  }

  void _handleNewResponse(Map<String, dynamic> response) {
    if (!mounted) {
      return;
    }

    final responseData = response['response'] is Map
        ? Map<String, dynamic>.from(response['response'] as Map)
        : response;
    if (responseData['id']?.toString().trim().isNotEmpty != true) {
      debugPrint('Received a pharmacy response without an ID.');
      return;
    }

    unawaited(_showNewResponseDialog(response));
  }

  Future<void> _showNewResponseDialog(Map<String, dynamic> notification) async {
    final responseData = notification['response'] is Map
        ? Map<String, dynamic>.from(notification['response'] as Map)
        : notification;
    final pharmacy = notification['pharmacy'] is Map
        ? Map<String, dynamic>.from(notification['pharmacy'] as Map)
        : null;
    String displayValue(Object? value) {
      final text = value?.toString().trim();
      return text?.isNotEmpty == true ? text! : context.tr('notProvided');
    }

    final status = responseData['status'];
    final statusText = status is bool
        ? context.tr(
            status ? 'responseStatusAvailable' : 'responseStatusUnavailable',
          )
        : displayValue(status);
    final details = <(String, Object?)>[
      ('responseId', responseData['id']),
      ('requestId', responseData['request_id']),
      ('responsePharmacyName', pharmacy?['name']),
      ('responsePharmacyId', pharmacy?['id'] ?? responseData['pharmacy_id']),
      ('responseCreatedAt', responseData['created_at']),
      ('responsePrice', responseData['price']),
      ('responseAmount', responseData['amount']),
      ('responseNotes', responseData['notes']),
    ];

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('newPharmacyResponse')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (label, value) in details)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '${context.tr(label)}: ${displayValue(value)}',
                    textAlign: TextAlign.end,
                  ),
                ),
              Text(
                '${context.tr('responseStatus')}: $statusText',
                textAlign: TextAlign.end,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.tr('ok')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FutureBuilder<PatientProfileResult>(
            future: _profileFuture,
            builder: (context, snapshot) {
              final result = snapshot.data;
              final firstName = result?.profile?.name.trim();
              final greeting =
                  snapshot.hasError || (result != null && !result.isSuccess)
                  ? context.tr('patientGreetingLoadError')
                  : firstName?.isNotEmpty == true
                  ? context.tr(
                      'patientGreetingWithName',
                      namedArgs: {'name': firstName!},
                    )
                  : context.tr('patientGreeting');

              return Text(
                greeting,
                textAlign: TextAlign.start,
                style: AppTextConstants.headingStyle(
                  context,
                ).copyWith(color: AppColors.primary, fontSize: 28),
              );
            },
          ),
          const SizedBox(height: 16),
          _OrderMedicineBanner(onOrderNow: _openCreateRequestDialog),
          const SizedBox(height: 32),
          Directionality(
            textDirection: .ltr,
            child: Row(
              children: [
                const Expanded(
                  child: _ShortcutCard(
                    icon: Icons.near_me_outlined,
                    title: 'nearestPharmacy',
                    subtitle: 'browseMap',
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: _ShortcutCard(
                    icon: Icons.cached,
                    title: 'reorder',
                    subtitle: 'previousOrders',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ShortcutCard(
                    icon: Icons.document_scanner_outlined,
                    title: 'newPrescription',
                    subtitle: 'uploadPrescription',
                    highlighted: true,
                    onTap: _openCreateRequestDialog,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 36),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.tr('recentOrders'),
                style: AppTextConstants.headingStyle(
                  context,
                ).copyWith(fontSize: 25, color: AppColors.primary),
              ),
              TextButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.arrow_forward_ios_outlined),
                label: Text(context.tr('viewAllOrders')),
                iconAlignment: IconAlignment.end,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: AppTextConstants.bodyStyle(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const PatientRequestWidget(
            name: 'augmentinName',
            date: 'todayOrderDate',
            acceptedCount: 3,
            rejectedCount: 1,
            isActive: true,
          ),
          const PatientRequestWidget(
            name: 'concorName',
            date: 'octoberOrderDate',
            acceptedCount: 5,
            rejectedCount: 1,
          ),
          const PatientRequestWidget(
            name: 'panadolName',
            date: 'mayOrderDate',
            acceptedCount: 3,
            rejectedCount: 2,
          ),
        ],
      ),
    );
  }
}

class _CreateRequestDialog extends StatefulWidget {
  const _CreateRequestDialog({required this.onCreateRequest});

  final Future<PatientRequestResult> Function(String name) onCreateRequest;

  @override
  State<_CreateRequestDialog> createState() => _CreateRequestDialogState();
}

class _CreateRequestDialogState extends State<_CreateRequestDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _imagePicker = ImagePicker();
  Uint8List? _imageBytes;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _selectImage(ImageSource source) async {
    try {
      final image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (image == null) {
        return;
      }

      final bytes = await image.readAsBytes();
      if (!mounted) {
        return;
      }
      setState(() {
        _imageBytes = bytes;
        _errorMessage = null;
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
    setState(() => _errorMessage = context.tr('profileImagePickFailed'));
  }

  Future<void> _createRequest() async {
    if (_isSubmitting || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    // Image selection is ready; this endpoint currently receives only the name.
    final result = await widget.onCreateRequest(_nameController.text.trim());
    if (!mounted) {
      return;
    }
    if (result.isSuccess) {
      Navigator.of(context).pop(result);
      return;
    }

    setState(() {
      _isSubmitting = false;
      final message = result.message?.trim();
      _errorMessage = message?.isNotEmpty == true
          ? message
          : switch (result.failure) {
              PatientProfileFailure.connection => context.tr(
                'profileConnectionError',
              ),
              PatientProfileFailure.unauthorized => context.tr(
                'profileUnauthorizedError',
              ),
              PatientProfileFailure.forbidden => context.tr(
                'profileForbiddenError',
              ),
              PatientProfileFailure.missingSession ||
              PatientProfileFailure.storage => context.tr(
                'profileSessionError',
              ),
              _ => context.tr('requestCreateFailed'),
            };
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Icon(Icons.medication_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(context.tr('createMedicineRequest'))),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: context.tr('medicineName'),
                    prefixIcon: const Icon(Icons.medication_outlined),
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? context.tr('medicineNameRequired')
                      : null,
                ),
                const SizedBox(height: 16),
                Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.stroke),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _imageBytes == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo_outlined,
                              color: AppColors.grey,
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.tr('prescriptionImageOptional'),
                              style: AppTextConstants.bodyStyle(
                                context,
                              ).copyWith(color: AppColors.grey, fontSize: 13),
                            ),
                          ],
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(_imageBytes!, fit: BoxFit.cover),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: IconButton.filled(
                                onPressed: _isSubmitting
                                    ? null
                                    : () => setState(() => _imageBytes = null),
                                icon: const Icon(Icons.close),
                                tooltip: context.tr('removeSelectedImage'),
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _isSubmitting
                          ? null
                          : () => _selectImage(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(context.tr('takePhoto')),
                    ),
                    OutlinedButton.icon(
                      onPressed: _isSubmitting
                          ? null
                          : () => _selectImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(context.tr('chooseFromGallery')),
                    ),
                  ],
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style: AppTextConstants.bodyStyle(
                      context,
                    ).copyWith(color: Colors.red.shade700, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: Text(context.tr('cancel')),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _createRequest,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.tr('createRequest')),
        ),
      ],
    );
  }
}

class _OrderMedicineBanner extends StatelessWidget {
  const _OrderMedicineBanner({required this.onOrderNow});

  final VoidCallback onOrderNow;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        height: 200,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF00475D), Color(0xFF003B49)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned.directional(
              textDirection: context.locale == Locale("ar") ? .rtl : .ltr,
              end: 0,
              start: 0,
              bottom: 0,
              top: 0,
              child: Image.asset(
                'assets/images/patient_home_top.png',
                fit: BoxFit.fill,
              ),
            ),
            Positioned.directional(
              textDirection: context.locale == Locale("ar") ? .rtl : .ltr,
              top: 20,
              start: 18,
              bottom: 16,
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: SizedBox(
                  width: MediaQuery.sizeOf(context).width * 0.62,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('findMedicineTitle'),
                        textAlign: TextAlign.end,
                        style: AppTextConstants.headingStyle(
                          context,
                        ).copyWith(color: Colors.white, fontSize: 27),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr('findMedicineDescription'),
                        style: AppTextConstants.bodyStyle(
                          context,
                        ).copyWith(color: Colors.white, fontSize: 16),
                      ),
                      const Spacer(),
                      ElevatedButton(
                        onPressed: onOrderNow,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: Text(
                          context.tr('orderNow'),
                          style: AppTextConstants.subheadingStyle(
                            context,
                          ).copyWith(color: Colors.white, fontSize: 19),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.highlighted = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 156,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: highlighted
                ? Border.all(color: AppColors.decoration)
                : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: highlighted
                    ? const Color(0xFFBDF5E4)
                    : const Color(0xFFE9EDFF),
                child: Icon(
                  icon,
                  color: highlighted
                      ? const Color(0xFF007A61)
                      : AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(title),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextConstants.subheadingStyle(
                  context,
                ).copyWith(fontSize: 15, color: const Color(0xFF182238)),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(subtitle),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(fontSize: 13, color: Colors.blueGrey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

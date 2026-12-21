import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
//import 'package:timezone/browser.dart' as tz;

class PharmacyRequest {
  const PharmacyRequest({
    required this.id,
    required this.medicineNameKey,
    required this.detailsKey,
    required this.receivedMinutesAgo,
    required this.responseMinutesRemaining,
    required this.availablePharmacies,
    required this.createdAt,
    this.isNew = false,
    this.isCompleted = false,
    this.isAvailable = false,
    this.isResponding = false,
    this.hasResponded = false,
    this.medicineName,
    this.imageUrl,
    this.status,
  });

  final String id;
  final String medicineNameKey;
  final String detailsKey;
  final int receivedMinutesAgo;
  final int responseMinutesRemaining;
  final int availablePharmacies;
  final bool isNew;
  final bool isCompleted;
  final bool isAvailable;
  final bool isResponding;
  final bool? hasResponded;
  final String? medicineName;
  final String? imageUrl;
  final String createdAt;
  final String? status;

  PharmacyRequest copyWith({bool? hasResponded}) {
    return PharmacyRequest(
      id: id,
      medicineNameKey: medicineNameKey,
      detailsKey: detailsKey,
      receivedMinutesAgo: receivedMinutesAgo,
      responseMinutesRemaining: responseMinutesRemaining,
      availablePharmacies: availablePharmacies,
      isNew: hasResponded == true ? false : isNew,
      isCompleted: isCompleted,
      isAvailable: isAvailable,
      isResponding: isResponding,
      hasResponded: hasResponded ?? this.hasResponded,
      medicineName: medicineName,
      imageUrl: imageUrl,
      createdAt: createdAt,
      status: status,
    );
  }

  factory PharmacyRequest.fromResponse(Map<String, dynamic> request) {
    // final createdAtUTC =
    //     DateTime.tryParse(request['created_at']?.toString() ?? '') ??
    //     DateTime.now().toUtc();

    final parsedDate = DateTime.tryParse(
      request['created_at']?.toString() ?? '',
    );

    final cairoTime = (parsedDate ?? DateTime.now().toUtc()).toUtc().add(
      const Duration(hours: 2),
    );

    final createdAt = DateFormat('MMM dd, yyyy hh:mm a').format(cairoTime);

    final receivedMinutesAgo = DateTime.now()
        .difference(cairoTime)
        .inMinutes
        .clamp(0, 999999);
    final medicineName = request['name']?.toString().trim();
    final imageUrl = request['image']?.toString().trim();
    final status = request['status']?.toString().trim();

    return PharmacyRequest(
      id: request['id'].toString(),
      medicineNameKey: '',
      detailsKey: '',
      receivedMinutesAgo: receivedMinutesAgo,
      responseMinutesRemaining: 0,
      availablePharmacies: 0,
      isNew: status == 'pending' && request['has_responded'] != true,
      hasResponded: request['has_responded'] is bool
          ? request['has_responded'] as bool
          : false,
      medicineName: medicineName?.isEmpty == true ? null : medicineName,
      imageUrl: imageUrl?.isEmpty == true ? null : imageUrl,
      status: status,
      isCompleted:
          status == 'expired' ||
          status == 'completed' ||
          status == 'cancelled' ||
          status == 'canceled',
      createdAt: createdAt,
    );
  }

  bool get canRespond => hasResponded == false;
}

class PharmacyRequestResponse {
  const PharmacyRequestResponse({
    required this.request,
    required this.quantity,
    required this.price,
    required this.alternativeMedicine,
    required this.patientNote,
    required this.fullPack,
  });

  final PharmacyRequest request;
  final int quantity;
  final int price;
  final String? alternativeMedicine;
  final String? patientNote;
  final bool fullPack;
}

typedef PharmacyResponseHandler =
    Future<bool> Function(PharmacyRequestResponse response);

class PharmacyRequestsWidget extends StatefulWidget {
  const PharmacyRequestsWidget({
    super.key,
    required this.initialRequests,
    this.requestStream,
    this.onSubmitResponse,
    this.onMarkUnavailable,
    this.showHeader = true,
    this.unrespondedOnly = false,
    this.onHistoryTap,
  });

  final List<PharmacyRequest> initialRequests;
  final Stream<List<PharmacyRequest>>? requestStream;
  final PharmacyResponseHandler? onSubmitResponse;
  final ValueChanged<PharmacyRequest>? onMarkUnavailable;
  final bool showHeader;
  final bool unrespondedOnly;
  final VoidCallback? onHistoryTap;

  @override
  State<PharmacyRequestsWidget> createState() => _PharmacyRequestsWidgetState();
}

class _PharmacyRequestsWidgetState extends State<PharmacyRequestsWidget> {
  final Set<String> _dismissedRequestIds = {};

  Future<bool> _submitResponse(PharmacyRequestResponse response) async {
    final didSubmit = await widget.onSubmitResponse?.call(response) ?? false;
    return didSubmit;
  }

  void _removeRequest(PharmacyRequest request) {
    widget.onMarkUnavailable?.call(request);
    setState(() => _dismissedRequestIds.add(request.id));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PharmacyRequest>>(
      stream: widget.requestStream,
      initialData: widget.initialRequests,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Text(context.tr('requestsLoadFailed')),
          );
        }

        final seenRequestIds = <String>{};
        final requests = [...widget.initialRequests, ...?snapshot.data]
            .where(
              (request) =>
                  !_dismissedRequestIds.contains(request.id) &&
                  (!widget.unrespondedOnly || request.hasResponded != true) &&
                  seenRequestIds.add(request.id),
            )
            .toList();
        final newCount = requests
            .where(
              (request) => !request.isCompleted && request.hasResponded != true,
            )
            .length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showHeader)
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 22, 28, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${context.tr('recentRequests')} (${context.tr('newRequestsCount', namedArgs: {'count': '$newCount'})})',
                        textAlign: TextAlign.start,
                        style: AppTextConstants.subheadingStyle(
                          context,
                        ).copyWith(color: AppColors.primary, fontSize: 19),
                      ),
                    ),
                    InkWell(
                      onTap: widget.onHistoryTap,
                      child: Icon(Icons.arrow_forward_ios_outlined),
                    ),
                  ],
                ),
              ),
            for (final request in requests)
              Padding(
                key: ValueKey(request.id),
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                child: _ExpandableRequestCard(
                  request: request,
                  onSubmit: _submitResponse,
                  onUnavailable: _removeRequest,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ExpandableRequestCard extends StatefulWidget {
  const _ExpandableRequestCard({
    required this.request,
    required this.onSubmit,
    required this.onUnavailable,
  });

  final PharmacyRequest request;
  final PharmacyResponseHandler? onSubmit;
  final ValueChanged<PharmacyRequest>? onUnavailable;

  @override
  State<_ExpandableRequestCard> createState() => _ExpandableRequestCardState();
}

class _ExpandableRequestCardState extends State<_ExpandableRequestCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    if (_isExpanded) {
      return _DetailedRequestCard(
        request: widget.request,
        onSubmit: widget.onSubmit,
        onUnavailable: widget.onUnavailable,
        onCollapse: () => setState(() => _isExpanded = false),
      );
    }

    return _CompactRequestCard(
      request: widget.request,
      onUnavailable: widget.onUnavailable,
      onExpand: () => setState(() => _isExpanded = true),
    );
  }
}

class _RequestStatusRow extends StatelessWidget {
  const _RequestStatusRow({required this.request});

  final PharmacyRequest request;

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = request.status?.toLowerCase();
    final statusKey = switch (normalizedStatus) {
      'pending' when request.hasResponded != true => 'requestStatusPending',
      'active' || 'searching' || 'in_progress' => 'requestStatusActive',
      'expired' => 'requestStatusExpired',
      'completed' || 'complete' => 'requestStatusCompleted',
      'cancelled' || 'canceled' => 'requestStatusCancelled',
      _ =>
        request.isResponding
            ? 'requestStatusInProgress'
            : request.hasResponded == true
            ? 'requestStatusResponded'
            : 'requestStatusActive',
    };
    final isTerminal =
        request.isCompleted ||
        normalizedStatus == 'completed' ||
        normalizedStatus == 'cancelled' ||
        normalizedStatus == 'canceled';
    final statusColor = switch (statusKey) {
      'requestStatusPending' => const Color(0xFFD88900),
      'requestStatusActive' => const Color(0xFF007A61),
      'requestStatusInProgress' => const Color(0xFF8B5CF6),
      'requestStatusResponded' => const Color(0xFF2563EB),
      'requestStatusExpired' => const Color(0xFFA91515),
      'requestStatusCompleted' => const Color(0xFF718096),
      'requestStatusCancelled' => const Color(0xFFB42318),
      _ => isTerminal ? Colors.red.shade700 : AppColors.accent2,
    };
    final statusBackground = switch (statusKey) {
      'requestStatusExpired' => const Color(0xFFFFD7D2),
      'requestStatusCompleted' => const Color(0xFFF0F1FF),
      _ => statusColor.withValues(alpha: 0.1),
    };
    return Row(
      children: [
        _StatusBadge(
          label: context.tr(statusKey),
          color: statusColor,
          backgroundColor: statusBackground,
          icon: isTerminal ? Icons.warning_amber_rounded : Icons.circle,
        ),
        const SizedBox(width: 8),
        // Expanded(
        //   child: Text(
        //     context.tr(
        //       request.isAvailable
        //           ? 'requestAvailable'
        //           : 'requestNotAvailableYet',
        //     ),
        //     maxLines: 1,
        //     overflow: TextOverflow.ellipsis,
        //     textAlign: TextAlign.end,
        //     style: AppTextConstants.bodyStyle(context).copyWith(
        //       color: request.isAvailable
        //           ? AppColors.accent2
        //           : Colors.red.shade700,
        //       fontSize: 12,
        //     ),
        //   ),
        // ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.color,
    required this.icon,
    this.backgroundColor,
  });

  final String label;
  final Color color;
  final IconData icon;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextConstants.bodyStyle(
              context,
            ).copyWith(color: color, fontSize: 11),
          ),
          const SizedBox(width: 5),
          Icon(icon, size: 13, color: color),
        ],
      ),
    );
  }
}

class _RequestTitle extends StatelessWidget {
  const _RequestTitle({required this.request, this.showRequestMetadata = true});

  final PharmacyRequest request;
  final bool showRequestMetadata;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: .start,
      children: [
        Text(
          request.medicineName == null && request.medicineNameKey.isEmpty
              ? context.tr('notProvided')
              : request.medicineName == null
              ? context.tr(request.medicineNameKey)
              : request.medicineName!.isEmpty
              ? context.tr('notProvided')
              : request.medicineName!,
          textAlign: TextAlign.start,
          style: AppTextConstants.subheadingStyle(
            context,
          ).copyWith(color: AppColors.primary, fontSize: 17),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: .center,
          children: [
            Icon(Icons.access_time, size: 16, color: AppColors.grey),
            const SizedBox(width: 6),
            AppText(
              text: request.createdAt,
              style: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: AppColors.grey, fontSize: 12),
            ),
          ],
        ),
        if (showRequestMetadata &&
            (request.medicineName != null || request.imageUrl != null)) ...[
          const SizedBox(height: 8),
          Text(
            '${context.tr('requestId')}: ${request.id}',
            textAlign: TextAlign.start,
            style: AppTextConstants.bodyStyle(
              context,
            ).copyWith(color: AppColors.grey, fontSize: 12),
          ),
        ],
        if (request.imageUrl != null) ...[
          const SizedBox(height: 12),
          Image.network(
            request.imageUrl!,
            height: 140,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) =>
                const Icon(Icons.broken_image_outlined, size: 48),
          ),
        ],
      ],
    );
  }
}

class _DetailedRequestCard extends StatefulWidget {
  const _DetailedRequestCard({
    required this.request,
    required this.onSubmit,
    required this.onUnavailable,
    this.onCollapse,
  });

  final PharmacyRequest request;
  final PharmacyResponseHandler? onSubmit;
  final ValueChanged<PharmacyRequest>? onUnavailable;
  final VoidCallback? onCollapse;

  @override
  State<_DetailedRequestCard> createState() => _DetailedRequestCardState();
}

class _DetailedRequestCardState extends State<_DetailedRequestCard> {
  final _priceController = TextEditingController();
  final _noteController = TextEditingController();
  int _quantity = 1;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _priceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Widget _stepButton({required IconData icon, VoidCallback? onPressed}) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFFE9EDFF),
        foregroundColor: AppColors.primary,
      ),
    );
  }

  Widget _input({
    required String label,
    required TextEditingController controller,
    String? hintText,
    TextInputType? keyboardType,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.start,
            style: AppTextConstants.bodyStyle(
              context,
            ).copyWith(color: AppColors.primary, fontSize: 11),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            textAlign: TextAlign.start,
            style: AppTextConstants.bodyStyle(
              context,
            ).copyWith(color: AppColors.primary, fontSize: 12),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: AppColors.grey, fontSize: 12),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 13,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.stroke),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.stroke),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }

    final priceText = _priceController.text.trim();
    if (priceText.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.tr('priceRequired'))));
      return;
    }

    final price = int.tryParse(priceText);
    if (price == null || price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('requestPriceMustBeWholeNumber'))),
      );
      return;
    }

    final noteText = _noteController.text.trim();
    // if (noteText.isEmpty) {
    //   ScaffoldMessenger.of(
    //     context,
    //   ).showSnackBar(SnackBar(content: Text(context.tr('noteRequired'))));
    //   return;
    // }

    final onSubmit = widget.onSubmit;
    if (onSubmit == null) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await onSubmit(
        PharmacyRequestResponse(
          request: widget.request,
          quantity: _quantity,
          price: price,
          alternativeMedicine: null,
          patientNote: noteText,
          fullPack: true,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Widget _actions() {
    if (!widget.request.canRespond) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF8F4),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, color: AppColors.accent2),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                context.tr('requestAlreadyResponded'),
                textAlign: TextAlign.center,
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(color: AppColors.primary, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      textDirection: .ltr,
      children: [
        Expanded(
          child: ElevatedButton.icon(
            key: ValueKey('submit-response-${widget.request.id}'),
            onPressed: _isSubmitting ? null : _submit,
            icon: const Icon(Icons.check_circle_outline, size: 17),
            label: Text(
              context.tr('confirmResponse'),
              textAlign: TextAlign.center,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00765F),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(44),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _isSubmitting
                ? null
                : () => widget.onUnavailable?.call(widget.request),
            icon: const Icon(Icons.close, size: 17),
            label: Text(context.tr('cancel')),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.grey,
              backgroundColor: const Color(0xFFF0F1FF),
              side: BorderSide.none,
              minimumSize: const Size.fromHeight(44),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.accent2, width: 2),
        borderRadius: BorderRadius.circular(19),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            textDirection: .ltr,
            children: [
              Expanded(child: _RequestStatusRow(request: widget.request)),
              if (widget.onCollapse != null)
                IconButton(
                  key: ValueKey('collapse-request-${widget.request.id}'),
                  tooltip: context.tr('collapseRequest'),
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.onCollapse,
                  icon: const Icon(Icons.expand_less),
                ),
            ],
          ),
          const SizedBox(height: 11),
          _RequestTitle(request: widget.request),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.stroke),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F1FF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    context.tr('availableQuantity'),
                    style: AppTextConstants.subheadingStyle(
                      context,
                    ).copyWith(color: AppColors.primary, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.stroke),
                  ),
                  child: Row(
                    children: [
                      Text(
                        context.tr('numberOfPacks'),
                        style: AppTextConstants.bodyStyle(
                          context,
                        ).copyWith(color: AppColors.grey, fontSize: 12),
                      ),
                      const Spacer(),
                      _stepButton(
                        icon: Icons.add,
                        onPressed: () => setState(() => _quantity++),
                      ),
                      Text(
                        '$_quantity',
                        style: AppTextConstants.bodyStyle(
                          context,
                        ).copyWith(color: AppColors.primary, fontSize: 14),
                      ),
                      _stepButton(
                        icon: Icons.remove,
                        onPressed: _quantity > 1
                            ? () => setState(() => _quantity--)
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 11),
                Row(
                  textDirection: .ltr,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _input(
                      label: context.tr('patientNote'),
                      hintText: context.tr('defaultPharmacyResponseNote'),
                      controller: _noteController,
                    ),
                    const SizedBox(width: 8),
                    _input(
                      label: context.tr('price'),
                      hintText: context.tr('pricePlaceholder'),
                      controller: _priceController,
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          _actions(),
        ],
      ),
    );
  }
}

class _CompactRequestCard extends StatelessWidget {
  const _CompactRequestCard({
    required this.request,
    required this.onUnavailable,
    required this.onExpand,
  });

  final PharmacyRequest request;
  final ValueChanged<PharmacyRequest>? onUnavailable;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('expand-request-${request.id}'),
            onTap: onExpand,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _RequestStatusRow(request: request),
                  const SizedBox(height: 11),
                  _RequestTitle(request: request, showRequestMetadata: false),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (!request.canRespond)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF8F4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, color: AppColors.accent2),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      context.tr('requestAlreadyResponded'),
                      textAlign: TextAlign.center,
                      style: AppTextConstants.bodyStyle(
                        context,
                      ).copyWith(color: AppColors.primary, fontSize: 12),
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              textDirection: .ltr,
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onExpand,
                    icon: const Icon(Icons.edit_note, size: 17),
                    label: Text(
                      context.tr('markAvailable'),
                      textAlign: TextAlign.center,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00765F),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(42),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: OutlinedButton.icon(
                    key: ValueKey('unavailable-request-${request.id}'),
                    onPressed: () => onUnavailable?.call(request),
                    icon: const Icon(Icons.close, size: 17),
                    label: Text(
                      context.tr('notAvailable'),
                      textAlign: TextAlign.center,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.grey,
                      backgroundColor: const Color(0xFFF0F1FF),
                      side: BorderSide.none,
                      minimumSize: const Size.fromHeight(42),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

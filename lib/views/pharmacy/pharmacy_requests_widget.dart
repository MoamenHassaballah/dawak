import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class PharmacyRequest {
  const PharmacyRequest({
    required this.id,
    required this.medicineNameKey,
    required this.detailsKey,
    required this.receivedMinutesAgo,
    required this.responseMinutesRemaining,
    required this.availablePharmacies,
    this.isNew = false,
  });

  final String id;
  final String medicineNameKey;
  final String detailsKey;
  final int receivedMinutesAgo;
  final int responseMinutesRemaining;
  final int availablePharmacies;
  final bool isNew;
}

class PharmacyRequestResponse {
  const PharmacyRequestResponse({
    required this.request,
    required this.quantity,
    required this.price,
    required this.alternativeMedicine,
    required this.patientNote,
  });

  final PharmacyRequest request;
  final int quantity;
  final String price;
  final String? alternativeMedicine;
  final String? patientNote;
}

class PharmacyRequestsWidget extends StatefulWidget {
  const PharmacyRequestsWidget({
    super.key,
    required this.initialRequests,
    this.requestStream,
    this.onSubmitResponse,
    this.onMarkUnavailable,
  });

  final List<PharmacyRequest> initialRequests;
  final Stream<List<PharmacyRequest>>? requestStream;
  final ValueChanged<PharmacyRequestResponse>? onSubmitResponse;
  final ValueChanged<PharmacyRequest>? onMarkUnavailable;

  @override
  State<PharmacyRequestsWidget> createState() => _PharmacyRequestsWidgetState();
}

class _PharmacyRequestsWidgetState extends State<PharmacyRequestsWidget> {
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

        final requests = snapshot.data ?? widget.initialRequests;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${context.tr('recentRequests')} (${context.tr('newRequestsCount', namedArgs: {'count': '${requests.length}'})})',
                      style: AppTextConstants.subheadingStyle(
                        context,
                      ).copyWith(color: AppColors.primary, fontSize: 19),
                    ),
                  ),
                  if (requests.any((request) => request.isNew))
                    Icon(Icons.circle, color: Colors.red.shade700, size: 12),
                ],
              ),
            ),
            for (final request in requests)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                child: request.isNew
                    ? _DetailedRequestCard(
                        request: request,
                        onSubmit: widget.onSubmitResponse,
                        onUnavailable: widget.onMarkUnavailable,
                      )
                    : _CompactRequestCard(
                        request: request,
                        onUnavailable: widget.onMarkUnavailable,
                        onAvailable: widget.onSubmitResponse,
                      ),
              ),
          ],
        );
      },
    );
  }
}

class _DetailedRequestCard extends StatefulWidget {
  const _DetailedRequestCard({
    required this.request,
    required this.onSubmit,
    required this.onUnavailable,
  });

  final PharmacyRequest request;
  final ValueChanged<PharmacyRequestResponse>? onSubmit;
  final ValueChanged<PharmacyRequest>? onUnavailable;

  @override
  State<_DetailedRequestCard> createState() => _DetailedRequestCardState();
}

class _DetailedRequestCardState extends State<_DetailedRequestCard> {
  final _priceController = TextEditingController(text: '48.50');
  final _alternativeController = TextEditingController(text: 'Bystol 5mg');
  final _noteController = TextEditingController();
  int _quantity = 1;
  bool _offerAlternative = false;

  @override
  void dispose() {
    _priceController.dispose();
    _alternativeController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Widget _badge({
    required String text,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTextConstants.bodyStyle(
              context,
            ).copyWith(color: color, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _stepper() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.stroke),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
            icon: const Icon(Icons.remove, size: 18),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFE9EDFF),
              foregroundColor: AppColors.primary,
            ),
          ),
          SizedBox(
            width: 34,
            child: Text(
              '$_quantity',
              textAlign: TextAlign.center,
              style: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: AppColors.primary, fontSize: 14),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            onPressed: () => setState(() => _quantity++),
            icon: const Icon(Icons.add, size: 18),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFE9EDFF),
              foregroundColor: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _input({
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextConstants.bodyStyle(
            context,
          ).copyWith(color: AppColors.primary, fontSize: 12),
        ),
        const SizedBox(height: 7),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textAlign: TextAlign.start,
          style: AppTextConstants.bodyStyle(
            context,
          ).copyWith(color: AppColors.primary, fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 12,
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
    );
  }

  void _submit() {
    widget.onSubmit?.call(
      PharmacyRequestResponse(
        request: widget.request,
        quantity: _quantity,
        price: _priceController.text.trim(),
        alternativeMedicine: _offerAlternative
            ? _alternativeController.text.trim()
            : null,
        patientNote: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.primary, width: 1.5),
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _badge(
                text: context.tr(
                  'receivedAgo',
                  namedArgs: {
                    'minutes': '${widget.request.receivedMinutesAgo}',
                  },
                ),
                color: AppColors.grey,
                icon: Icons.schedule,
              ),
              _badge(
                text: context.tr(
                  'timeRemaining',
                  namedArgs: {
                    'minutes': '${widget.request.responseMinutesRemaining}',
                  },
                ),
                color: Colors.red.shade700,
                icon: Icons.timer_outlined,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(widget.request.medicineNameKey),
                      style: AppTextConstants.subheadingStyle(
                        context,
                      ).copyWith(color: AppColors.primary, fontSize: 17),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr(widget.request.detailsKey),
                      style: AppTextConstants.bodyStyle(
                        context,
                      ).copyWith(color: AppColors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Text(
                '${widget.request.availablePharmacies} ${context.tr('pharmacies')}',
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(color: AppColors.accent2, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F2FF),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr('availableQuantity'),
                  style: AppTextConstants.subheadingStyle(
                    context,
                  ).copyWith(color: AppColors.primary, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('packs'),
                        style: AppTextConstants.bodyStyle(
                          context,
                        ).copyWith(color: AppColors.grey, fontSize: 13),
                      ),
                    ),
                    _stepper(),
                  ],
                ),
                const Divider(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('offerAlternative'),
                        style: AppTextConstants.subheadingStyle(
                          context,
                        ).copyWith(color: AppColors.primary, fontSize: 13),
                      ),
                    ),
                    Switch.adaptive(
                      activeThumbColor: AppColors.accent2,
                      value: _offerAlternative,
                      onChanged: (value) => setState(() {
                        _offerAlternative = value;
                      }),
                    ),
                  ],
                ),
                if (_offerAlternative) ...[
                  const SizedBox(height: 8),
                  _input(
                    label: context.tr('alternativeMedicine'),
                    controller: _alternativeController,
                  ),
                ],
                const SizedBox(height: 10),
                _input(
                  label: context.tr('price'),
                  controller: _priceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 10),
                _input(
                  label: context.tr('patientNote'),
                  controller: _noteController,
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    key: ValueKey('submit-response-${widget.request.id}'),
                    onPressed: _submit,
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(
                      context.tr('confirmAndSendResponse'),
                      textAlign: TextAlign.center,
                      style: AppTextConstants.subheadingStyle(
                        context,
                      ).copyWith(color: Colors.white, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00765F),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => widget.onUnavailable?.call(widget.request),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.grey,
                      backgroundColor: const Color(0xFFE9EDFF),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(context.tr('notAvailable')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactRequestCard extends StatelessWidget {
  const _CompactRequestCard({
    required this.request,
    required this.onUnavailable,
    required this.onAvailable,
  });

  final PharmacyRequest request;
  final ValueChanged<PharmacyRequest>? onUnavailable;
  final ValueChanged<PharmacyRequestResponse>? onAvailable;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.stroke),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(
                    'timeRemaining',
                    namedArgs: {
                      'minutes': '${request.responseMinutesRemaining}',
                    },
                  ),
                  style: AppTextConstants.bodyStyle(
                    context,
                  ).copyWith(color: AppColors.primary, fontSize: 12),
                ),
              ),
              Text(
                context.tr(
                  'receivedAgo',
                  namedArgs: {'minutes': '${request.receivedMinutesAgo}'},
                ),
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(color: AppColors.grey, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            context.tr(request.medicineNameKey),
            textAlign: TextAlign.end,
            style: AppTextConstants.subheadingStyle(
              context,
            ).copyWith(color: AppColors.primary, fontSize: 17),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr(request.detailsKey),
            textAlign: TextAlign.end,
            style: AppTextConstants.bodyStyle(
              context,
            ).copyWith(color: AppColors.grey, fontSize: 13),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => onAvailable?.call(
                    PharmacyRequestResponse(
                      request: request,
                      quantity: 1,
                      price: '',
                      alternativeMedicine: null,
                      patientNote: null,
                    ),
                  ),
                  icon: const Icon(Icons.edit_note),
                  label: Text(
                    context.tr('markAvailable'),
                    textAlign: TextAlign.center,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00765F),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onUnavailable?.call(request),
                  icon: const Icon(Icons.close),
                  label: Text(
                    context.tr('notAvailable'),
                    textAlign: TextAlign.center,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.grey,
                    backgroundColor: const Color(0xFFE9EDFF),
                    side: BorderSide.none,
                    padding: const EdgeInsets.symmetric(vertical: 12),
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

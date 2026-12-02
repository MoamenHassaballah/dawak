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
    this.isCompleted = false,
    this.isAvailable = false,
    this.isResponding = false,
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
  final String price;
  final String? alternativeMedicine;
  final String? patientNote;
  final bool fullPack;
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
        final newCount = requests
            .where((request) => !request.isCompleted)
            .length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 22, 28, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${context.tr('recentRequests')} (${context.tr('newRequestsCount', namedArgs: {'count': '$newCount'})})',
                      textAlign: TextAlign.end,
                      style: AppTextConstants.subheadingStyle(
                        context,
                      ).copyWith(color: AppColors.primary, fontSize: 19),
                    ),
                  ),
                  if (newCount > 0) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.circle, color: Colors.red.shade700, size: 12),
                  ],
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

class _RequestStatusRow extends StatelessWidget {
  const _RequestStatusRow({required this.request});

  final PharmacyRequest request;

  @override
  Widget build(BuildContext context) {
    final statusColor = request.isCompleted
        ? Colors.red.shade700
        : AppColors.accent2;
    return Row(
      textDirection: .ltr,
      children: [
        _StatusBadge(
          label: context.tr(
            request.isCompleted
                ? 'requestStatusExpired'
                : request.isResponding
                ? 'requestStatusInProgress'
                : 'requestStatusActive',
          ),
          color: statusColor,
          icon: request.isCompleted
              ? Icons.warning_amber_rounded
              : Icons.circle,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            context.tr(
              request.isAvailable
                  ? 'requestAvailable'
                  : 'requestNotAvailableYet',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: AppTextConstants.bodyStyle(context).copyWith(
              color: request.isAvailable
                  ? AppColors.accent2
                  : Colors.red.shade700,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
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
  const _RequestTitle({required this.request});

  final PharmacyRequest request;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr(request.medicineNameKey),
          textAlign: TextAlign.end,
          style: AppTextConstants.subheadingStyle(
            context,
          ).copyWith(color: AppColors.primary, fontSize: 17),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              context.tr('requestTimeToday'),
              style: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: AppColors.grey, fontSize: 12),
            ),
            const SizedBox(width: 6),
            Icon(Icons.access_time, size: 16, color: AppColors.grey),
          ],
        ),
      ],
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
  bool _offerAlternative = true;
  bool _fullPack = true;
  bool _hasInitializedNote = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasInitializedNote) {
      _noteController.text = context.tr('samplePatientNote');
      _hasInitializedNote = true;
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    _alternativeController.dispose();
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

  Widget _packOption({required String label, required bool selected}) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _fullPack = selected),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: _fullPack == selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: AppTextConstants.bodyStyle(context).copyWith(
            color: _fullPack == selected ? Colors.white : AppColors.grey,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _input({
    required String label,
    required TextEditingController controller,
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
            textAlign: TextAlign.end,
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
        fullPack: _fullPack,
      ),
    );
  }

  Widget _actions() {
    return Row(
      textDirection: .ltr,
      children: [
        Expanded(
          child: ElevatedButton.icon(
            key: ValueKey('submit-response-${widget.request.id}'),
            onPressed: _submit,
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
            onPressed: () => widget.onUnavailable?.call(widget.request),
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
          _RequestStatusRow(request: widget.request),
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
                Row(
                  textDirection: .ltr,
                  children: [
                    _packOption(label: context.tr('fullPack'), selected: true),
                    _packOption(label: context.tr('byTablet'), selected: false),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        context.tr('availableQuantity'),
                        textAlign: TextAlign.end,
                        style: AppTextConstants.subheadingStyle(
                          context,
                        ).copyWith(color: AppColors.primary, fontSize: 12),
                      ),
                    ),
                  ],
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
                    textDirection: .ltr,
                    children: [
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
                      const Spacer(),
                      Text(
                        context.tr('numberOfPacks'),
                        style: AppTextConstants.bodyStyle(
                          context,
                        ).copyWith(color: AppColors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  textDirection: .ltr,
                  children: [
                    Switch.adaptive(
                      activeThumbColor: AppColors.accent2,
                      value: _offerAlternative,
                      onChanged: (value) => setState(() {
                        _offerAlternative = value;
                      }),
                    ),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        context.tr('offerAlternative'),
                        textAlign: TextAlign.end,
                        style: AppTextConstants.subheadingStyle(
                          context,
                        ).copyWith(color: AppColors.primary, fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(Icons.swap_horiz, color: AppColors.accent2, size: 20),
                  ],
                ),
                if (_offerAlternative) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _alternativeController,
                          textAlign: TextAlign.end,
                          style: AppTextConstants.bodyStyle(
                            context,
                          ).copyWith(color: AppColors.primary, fontSize: 12),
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
                              borderSide: BorderSide(
                                color: AppColors.accent2.withValues(alpha: 0.5),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.check_circle_outline,
                        color: AppColors.accent2,
                        size: 19,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 11),
                Row(
                  textDirection: .ltr,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _input(
                      label: context.tr('patientNote'),
                      controller: _noteController,
                    ),
                    const SizedBox(width: 8),
                    _input(
                      label: context.tr('price'),
                      controller: _priceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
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
    required this.onAvailable,
  });

  final PharmacyRequest request;
  final ValueChanged<PharmacyRequest>? onUnavailable;
  final ValueChanged<PharmacyRequestResponse>? onAvailable;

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
          _RequestStatusRow(request: request),
          const SizedBox(height: 11),
          _RequestTitle(request: request),
          const SizedBox(height: 14),
          Row(
            textDirection: .ltr,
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
                      fullPack: true,
                    ),
                  ),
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

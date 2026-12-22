import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/order.dart';
import '../../providers/return_provider.dart';

class ReturnRequestFormScreen extends ConsumerStatefulWidget {
  final Order order;

  const ReturnRequestFormScreen({super.key, required this.order});

  @override
  ConsumerState<ReturnRequestFormScreen> createState() =>
      _ReturnRequestFormScreenState();
}

class _ReturnRequestFormScreenState
    extends ConsumerState<ReturnRequestFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  String? _orderItemId;
  String _requestType = 'return_refund';
  String? _reasonType;
  String? _returnMethod;
  int _quantity = 1;
  List<PlatformFile> _media = [];
  bool _isSubmitting = false;

  static const _requestTypes = [
    ('Return & Refund', 'return_refund'),
    ('Exchange for Another Product', 'exchange'),
    ('Replacement (Damaged / Defective)', 'replacement'),
  ];

  static const _reasonTypes = [
    ('Damaged', 'damaged'),
    ('Wrong item received', 'wrong_item'),
    ('Not as described', 'not_as_described'),
    ('Quality issue', 'quality_issue'),
    ('Size or fit issue', 'size_fit'),
    ('Changed my mind', 'changed_mind'),
    ('Other', 'other'),
  ];

  static const _allowedExtensions = [
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
    'mp4',
    'mov',
    'avi',
  ];
  static const _maxMediaCount = 10;
  static const _maxFileBytes = 50 * 1024 * 1024;

  List<OrderItem> get _eligibleItems => widget.order.returnEligibleItems;

  OrderItem? get _selectedItem {
    for (final item in _eligibleItems) {
      if (item.id == _orderItemId) return item;
    }
    return _eligibleItems.isEmpty ? null : _eligibleItems.first;
  }

  String get _preferredResolution {
    switch (_requestType) {
      case 'exchange':
        return 'exchange';
      case 'replacement':
        return 'replacement';
      default:
        return 'refund';
    }
  }

  @override
  void initState() {
    super.initState();
    final firstItem = _eligibleItems.isEmpty ? null : _eligibleItems.first;
    _orderItemId = firstItem?.id;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickMedia() async {
    final remaining = _maxMediaCount - _media.length;
    if (remaining <= 0) {
      _showMessage('You can attach up to $_maxMediaCount files.');
      return;
    }

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
        allowMultiple: true,
        withData: false,
      );
      if (result == null || !mounted) return;

      final selected = result.files;
      final oversized = selected.where((file) => file.size > _maxFileBytes);
      final unusable = selected.where(
        (file) => file.path == null && file.bytes == null,
      );
      final valid = selected
          .where(
            (file) =>
                file.size <= _maxFileBytes &&
                (file.path != null || file.bytes != null),
          )
          .take(remaining)
          .toList();

      setState(() => _media = [..._media, ...valid]);
      if (oversized.isNotEmpty) {
        _showMessage('Each attachment must be 50 MB or smaller.');
      } else if (unusable.isNotEmpty) {
        _showMessage('One or more selected files could not be read.');
      } else if (selected.length > remaining) {
        _showMessage('Only $_maxMediaCount files can be attached.');
      }
    } catch (error) {
      _showMessage('Could not select attachments: $error');
    }
  }

  Future<void> _submit() async {
    if (_selectedItem == null ||
        !_formKey.currentState!.validate() ||
        _isSubmitting) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final submission = await ref
          .read(returnServiceProvider)
          .submitReturn(
            orderId: widget.order.id,
            orderItemId: _selectedItem!.id,
            requestType: _requestType,
            reasonType: _reasonType!,
            reason: _reasonController.text.trim(),
            quantity: _quantity,
            preferredResolution: _preferredResolution,
            returnMethod: _returnMethod,
            media: _media,
          );
      if (!mounted) return;
      final createdReturn = submission.request;
      if (createdReturn.id.isEmpty) {
        throw StateError('The return API did not provide a return ID.');
      }
      if (submission.mediaUploadError != null) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Request submitted'),
            content: Text(
              'Your return request was created, but the attachments could not be uploaded: ${submission.mediaUploadError}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Continue'),
              ),
            ],
          ),
        );
        if (!mounted) return;
      }
      context.pop(createdReturn.id);
    } catch (error) {
      if (mounted) _showMessage('Could not submit return request: $error');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final items = _eligibleItems;

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Request a return',
          style: TextStyle(
            color: kNavy,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: items.isEmpty
          ? const _NoEligibleItem()
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _OrderSummary(order: widget.order),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Select item',
                    subtitle: 'Only items marked eligible by the order API can be requested.',
                    child: Column(
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: _selectedItem?.id,
                          isExpanded: true,
                          decoration: _inputDecoration('Product'),
                          items: items
                              .map(
                                (item) => DropdownMenuItem(
                                  value: item.id,
                                  child: Text(
                                    '${item.productName} · Qty ${item.quantity}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: _isSubmitting
                              ? null
                              : (value) {
                                  if (value == null) return;
                                  setState(() {
                                    _orderItemId = value;
                                    _quantity = 1;
                                  });
                                },
                          validator: (value) =>
                              value == null ? 'Select an item' : null,
                        ),
                        if (_selectedItem != null) ...[
                          const SizedBox(height: 12),
                          _QuantitySelector(
                            value: _quantity,
                            max: _selectedItem!.quantity,
                            onChanged: (value) =>
                                setState(() => _quantity = value),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Request type',
                    subtitle: 'Choose what you need for this item.',
                    child: RadioGroup<String>(
                      groupValue: _requestType,
                      onChanged: (value) {
                        if (!_isSubmitting && value != null) {
                          setState(() => _requestType = value);
                        }
                      },
                      child: Column(
                        children: _requestTypes
                            .map(
                              (type) => _RequestTypeOption(
                                label: type.$1,
                                value: type.$2,
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Reason',
                    subtitle: 'Tell us why you are requesting a return.',
                    child: Column(
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: _reasonType,
                          isExpanded: true,
                          decoration: _inputDecoration('Reason category *'),
                          items: _reasonTypes
                              .map(
                                (reason) => DropdownMenuItem(
                                  value: reason.$2,
                                  child: Text(reason.$1),
                                ),
                              )
                              .toList(),
                          onChanged: _isSubmitting
                              ? null
                              : (value) => setState(() => _reasonType = value),
                          validator: (value) =>
                              value == null ? 'Choose a reason category' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _reasonController,
                          enabled: !_isSubmitting,
                          minLines: 3,
                          maxLines: 5,
                          maxLength: 2000,
                          decoration: _inputDecoration('Describe the issue *')
                              .copyWith(
                                alignLabelWithHint: true,
                                helperText: 'Please provide enough detail to help us review.',
                              ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please describe the reason for your request';
                            }
                            if (value.trim().length > 2000) {
                              return 'Maximum 2000 characters';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Resolution and return method',
                    subtitle: 'Your request type sets the preferred resolution. Return method is optional.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF5EA),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Preferred resolution: ${_resolutionLabel(_preferredResolution)}',
                            style: const TextStyle(
                              color: kNavy,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Return method (optional)',
                          style: TextStyle(
                            color: kNavy,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            _MethodChip(
                              label: 'Choose later',
                              selected: _returnMethod == null,
                              enabled: !_isSubmitting,
                              onTap: () => setState(() => _returnMethod = null),
                            ),
                            _MethodChip(
                              label: 'Pickup',
                              selected: _returnMethod == 'pickup',
                              enabled: !_isSubmitting,
                              onTap: () =>
                                  setState(() => _returnMethod = 'pickup'),
                            ),
                            _MethodChip(
                              label: 'Drop-off',
                              selected: _returnMethod == 'drop_off',
                              enabled: !_isSubmitting,
                              onTap: () =>
                                  setState(() => _returnMethod = 'drop_off'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Photos or videos',
                    subtitle: 'Optional · Up to 10 files, 50 MB each. JPG, PNG, WEBP, GIF, MP4, MOV, AVI.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _isSubmitting ? null : _pickMedia,
                          icon: const Icon(Icons.attach_file_rounded),
                          label: Text(
                            _media.isEmpty
                                ? 'Add attachments'
                                : 'Add more (${_media.length}/$_maxMediaCount)',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: kNavy,
                            side: BorderSide(color: Colors.grey.shade300),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                        ),
                        if (_media.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          ..._media.asMap().entries.map(
                            (entry) => _AttachmentRow(
                              file: entry.value,
                              onRemove: _isSubmitting
                                  ? null
                                  : () => setState(
                                      () => _media.removeAt(entry.key),
                                    ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Colors.grey.shade200)),
                ),
                child: SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryOrange,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Submit request',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _OrderSummary extends StatelessWidget {
  final Order order;

  const _OrderSummary({required this.order});

  @override
  Widget build(BuildContext context) {
    final expiry = order.returnWindowExpiresAt;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E9ED)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.local_shipping_outlined,
            color: AppColors.primaryOrange,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delivered order #${order.orderNumber}',
                  style: const TextStyle(
                    color: kNavy,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (expiry != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Return window ends ${DateFormat('MMM d, yyyy').format(expiry.toLocal())}',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  const _FormSection({required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E9ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: kNavy,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _QuantitySelector extends StatelessWidget {
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  const _QuantitySelector({
    required this.value,
    required this.max,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Quantity to return',
            style: TextStyle(
              color: kNavy,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton(
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline_rounded),
          color: AppColors.primaryOrange,
        ),
        Text(
          '$value',
          style: const TextStyle(
            color: kNavy,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        IconButton(
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline_rounded),
          color: AppColors.primaryOrange,
        ),
        Text(
          'of $max',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
        ),
      ],
    );
  }
}

class _RequestTypeOption extends StatelessWidget {
  final String label;
  final String value;

  const _RequestTypeOption({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return RadioListTile<String>(
      value: value,
      activeColor: AppColors.primaryOrange,
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label, style: const TextStyle(color: kNavy, fontSize: 13)),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _MethodChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _MethodChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: enabled ? (_) => onTap() : null,
      showCheckmark: false,
      selectedColor: AppColors.primaryOrange,
      labelStyle: TextStyle(
        color: selected ? Colors.white : kNavy,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _AttachmentRow extends StatelessWidget {
  final PlatformFile file;
  final VoidCallback? onRemove;

  const _AttachmentRow({required this.file, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final sizeMb = file.size / (1024 * 1024);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        file.extension == 'mp4' ||
                file.extension == 'mov' ||
                file.extension == 'avi'
            ? Icons.videocam_outlined
            : Icons.image_outlined,
        color: AppColors.primaryOrange,
      ),
      title: Text(
        file.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: kNavy, fontSize: 12),
      ),
      subtitle: Text('${sizeMb.toStringAsFixed(1)} MB'),
      trailing: IconButton(
        onPressed: onRemove,
        icon: const Icon(Icons.close_rounded, size: 18),
      ),
    );
  }
}

class _NoEligibleItem extends StatelessWidget {
  const _NoEligibleItem();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.assignment_return_outlined,
              size: 56,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 14),
            const Text(
              'No eligible items in this order',
              style: TextStyle(
                color: kNavy,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'The return window may have expired, or a request already exists for each delivered item.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

InputDecoration _inputDecoration(String label) {
  return InputDecoration(
    labelText: label,
    filled: true,
    fillColor: const Color(0xFFF8F9FA),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
  );
}

String _resolutionLabel(String value) {
  switch (value) {
    case 'exchange':
      return 'Exchange';
    case 'replacement':
      return 'Replacement';
    default:
      return 'Refund';
  }
}

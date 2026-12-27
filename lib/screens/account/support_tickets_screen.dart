import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../models/support_ticket.dart';
import '../../services/support_ticket_service.dart';

class SupportTicketsScreen extends StatefulWidget {
  const SupportTicketsScreen({super.key});

  @override
  State<SupportTicketsScreen> createState() => _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends State<SupportTicketsScreen> {
  final SupportTicketService _service = SupportTicketService(ApiClient());
  List<SupportTicket> _tickets = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tickets = await _service.getTickets();
      if (mounted) setState(() => _tickets = tickets);
    } catch (error) {
      if (mounted) setState(() => _error = ApiClient.parseError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createTicket() async {
    final created = await context.push<bool>('/account/support-tickets/new');
    if (created == true && mounted) {
      await _loadTickets();
    }
  }

  Future<void> _openTicket(SupportTicket ticket) async {
    await context.push<void>('/account/support-tickets/${ticket.id}');
    if (mounted) await _loadTickets();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text(
          'Support Tickets',
          style: TextStyle(
            color: AppColors.darkText,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.darkText,
        elevation: 0.5,
        actions: [
          IconButton(
            tooltip: 'Create support ticket',
            onPressed: _createTicket,
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createTicket,
        backgroundColor: AppColors.primaryOrange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Ticket'),
      ),
      body: RefreshIndicator(
        color: AppColors.primaryOrange,
        onRefresh: _loadTickets,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _tickets.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryOrange),
      );
    }
    if (_error != null && _tickets.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(32),
        children: [
          const Icon(Icons.cloud_off_outlined, size: 44, color: Colors.grey),
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: _loadTickets,
              child: const Text('Try again'),
            ),
          ),
        ],
      );
    }
    if (_tickets.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(28, 100, 28, 120),
        children: const [
          Icon(
            Icons.support_agent_rounded,
            size: 58,
            color: AppColors.primaryOrange,
          ),
          SizedBox(height: 16),
          Text(
            'No support tickets yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.darkText,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Need help with an order or your account? Create a ticket and our team will get back to you.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.secondaryText, height: 1.4),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: _tickets.length + (_error == null ? 0 : 1),
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (_error != null && index == 0) {
          return Material(
            color: const Color(0xFFFFF4E5),
            borderRadius: BorderRadius.circular(12),
            child: ListTile(
              leading: const Icon(
                Icons.cloud_off_outlined,
                color: AppColors.primaryOrange,
              ),
              title: const Text('Could not refresh tickets'),
              subtitle: Text(_error!),
              trailing: IconButton(
                tooltip: 'Retry',
                onPressed: _loadTickets,
                icon: const Icon(Icons.refresh),
              ),
            ),
          );
        }
        final ticket = _tickets[index - (_error == null ? 0 : 1)];
        return Material(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => _openTicket(ticket),
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ticket.subject,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.darkText,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      _TicketStatusChip(status: ticket.status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    ticket.ticketNumber.isEmpty
                        ? ticket.category
                        : '${ticket.ticketNumber} · ${ticket.category}',
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    ticket.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.darkText,
                      height: 1.35,
                    ),
                  ),
                  if (ticket.createdAt != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      DateFormat('MMM d, yyyy · h:mm a')
                          .format(ticket.createdAt!.toLocal()),
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class SupportTicketFormScreen extends StatefulWidget {
  const SupportTicketFormScreen({super.key});

  @override
  State<SupportTicketFormScreen> createState() =>
      _SupportTicketFormScreenState();
}

class _SupportTicketFormScreenState extends State<SupportTicketFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _descriptionController = TextEditingController();
  final SupportTicketService _service = SupportTicketService(ApiClient());
  final ImagePicker _imagePicker = ImagePicker();
  final List<Map<String, String>> _attachments = [];
  String _category = 'General Inquiry';
  String _priority = 'normal';
  bool _submitting = false;
  bool _pickingImages = false;

  static const _categories = [
    'General Inquiry',
    'Order & Delivery',
    'Payments & Refund',
    'Return Request',
    'Account & Security',
  ];

  @override
  void dispose() {
    _subjectController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await _service.createTicket(
        subject: _subjectController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        priority: _priority,
        attachments: _attachments,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Support ticket created.')),
        );
        context.pop(true);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(ApiClient.parseError(error))));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickImages() async {
    setState(() => _pickingImages = true);
    try {
      final pickedImages = await _imagePicker.pickMultiImage(imageQuality: 80);
      final attachments = await Future.wait(
        pickedImages.map(SupportTicketService.encodeAttachment),
      );
      if (mounted && attachments.isNotEmpty) {
        setState(() => _attachments.addAll(attachments));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(ApiClient.parseError(error))));
      }
    } finally {
      if (mounted) setState(() => _pickingImages = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: const Text('Create Ticket'),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.darkText,
        elevation: 0.5,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'New Support Ticket',
                style: TextStyle(
                  color: AppColors.darkText,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Create a request for GOSIKA Support.',
                style: TextStyle(color: AppColors.secondaryText),
              ),
              const SizedBox(height: 20),
              const Text(
                'For live product questions, open the store page and choose “Chat with Store”.',
                style: TextStyle(color: AppColors.secondaryText, fontSize: 12),
              ),
              const SizedBox(height: 14),
              _TicketInput(
                inputKey: const ValueKey('support-ticket-subject'),
                controller: _subjectController,
                label: 'Subject *',
                hint: 'How can GOSIKA Support help?',
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Subject is required'
                    : value.trim().length > 250
                    ? 'Subject must be 250 characters or fewer'
                    : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                key: const ValueKey('support-ticket-category'),
                initialValue: _category,
                decoration: _inputDecoration('Category'),
                items: _categories
                    .map(
                      (category) => DropdownMenuItem(
                        value: category,
                        child: Text(category),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                key: const ValueKey('support-ticket-priority'),
                initialValue: _priority,
                decoration: _inputDecoration('Priority'),
                items: const [
                  DropdownMenuItem(value: 'low', child: Text('Low Priority')),
                  DropdownMenuItem(
                    value: 'normal',
                    child: Text('Normal Priority'),
                  ),
                  DropdownMenuItem(value: 'high', child: Text('High Priority')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _priority = value);
                },
              ),
              const SizedBox(height: 14),
              _TicketInput(
                inputKey: const ValueKey('support-ticket-description'),
                controller: _descriptionController,
                label: 'Message / Description *',
                hint: 'Describe your question for GOSIKA Support...',
                maxLines: 5,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Message is required'
                    : null,
              ),
              const SizedBox(height: 20),
              const Text(
                'Attachments / Screenshots (Optional)',
                style: TextStyle(
                  color: AppColors.darkText,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('support-ticket-add-images'),
                    onPressed: _pickingImages ? null : _pickImages,
                    icon: _pickingImages
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.attach_file, size: 16),
                    label: const Text('Add Images'),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Upload screenshots or photos (PNG, JPG)',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              if (_attachments.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(_attachments.length, (index) {
                    final attachment = _attachments[index];
                    final imageData = attachment['url']!.split(',').last;
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            base64Decode(imageData),
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: IconButton(
                            tooltip: 'Remove ${attachment['name']}',
                            onPressed: () {
                              setState(() => _attachments.removeAt(index));
                            },
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(22, 22),
                              padding: EdgeInsets.zero,
                            ),
                            icon: const Icon(Icons.close, size: 14),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                key: const ValueKey('support-ticket-submit'),
                onPressed: _submitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryOrange,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Send Message'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SupportTicketDetailScreen extends StatefulWidget {
  final String ticketId;

  const SupportTicketDetailScreen({super.key, required this.ticketId});

  @override
  State<SupportTicketDetailScreen> createState() =>
      _SupportTicketDetailScreenState();
}

class _SupportTicketDetailScreenState extends State<SupportTicketDetailScreen> {
  final SupportTicketService _service = SupportTicketService(ApiClient());
  final TextEditingController _messageController = TextEditingController();
  SupportTicket? _ticket;
  String? _error;
  bool _loading = true;
  bool _sending = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _loadTicket();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadTicket() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ticket = await _service.getTicket(widget.ticketId);
      if (mounted) setState(() => _ticket = ticket);
    } catch (error) {
      if (mounted) setState(() => _error = ApiClient.parseError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final ticket = await _service.sendMessage(widget.ticketId, message);
      if (mounted) {
        _messageController.clear();
        setState(() => _ticket = ticket);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(ApiClient.parseError(error))));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _closeTicket() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Close ticket?'),
        content: const Text('You can reply later to reopen this conversation.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Close Ticket'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _closing = true);
    try {
      final ticket = await _service.closeTicket(widget.ticketId);
      if (mounted) setState(() => _ticket = ticket);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(ApiClient.parseError(error))));
      }
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = _ticket;
    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        title: Text(
          ticket?.ticketNumber.isNotEmpty == true
              ? ticket!.ticketNumber
              : 'Ticket Details',
        ),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.darkText,
        elevation: 0.5,
        actions: [
          if (ticket != null && ticket.status != 'closed')
            TextButton(
              onPressed: _closing ? null : _closeTicket,
              child: _closing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Close'),
            ),
        ],
      ),
      body: _loading && ticket == null
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryOrange),
            )
          : ticket == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error ?? 'Ticket could not be loaded.'),
                    TextButton(
                      onPressed: _loadTicket,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  color: AppColors.white,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ticket.subject,
                              style: const TextStyle(
                                color: AppColors.darkText,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          _TicketStatusChip(status: ticket.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${ticket.category} · ${ticket.priority.toUpperCase()} priority',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primaryOrange,
                    onRefresh: _loadTicket,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (ticket.messages.isEmpty)
                          _MessageBubble(
                            message: SupportTicketMessage(
                              id: 'description',
                              message: ticket.description,
                              senderName: 'You',
                              isStaff: false,
                              createdAt: ticket.createdAt,
                            ),
                          )
                        else
                          ...ticket.messages.map(
                            (message) => _MessageBubble(message: message),
                          ),
                      ],
                    ),
                  ),
                ),
                if (ticket.status == 'closed')
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 20),
                    child: Text(
                      'This ticket is closed. Send a reply to reopen it.',
                      style: TextStyle(color: AppColors.secondaryText),
                    ),
                  ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _messageController,
                            minLines: 1,
                            maxLines: 4,
                            maxLength: 5000,
                            decoration: const InputDecoration(
                              hintText: 'Write a reply...',
                              counterText: '',
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(22),
                                ),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _sending ? null : _sendMessage,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primaryOrange,
                            foregroundColor: Colors.white,
                          ),
                          icon: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final SupportTicketMessage message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isStaff = message.isStaff;
    return Align(
      alignment: isStaff ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isStaff ? Colors.white : AppColors.paleOrange,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isStaff ? 'Support · ${message.senderName}' : 'You',
              style: const TextStyle(
                color: AppColors.primaryOrange,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              message.message,
              style: const TextStyle(color: AppColors.darkText, height: 1.35),
            ),
            if (message.createdAt != null) ...[
              const SizedBox(height: 6),
              Text(
                DateFormat('MMM d, h:mm a')
                    .format(message.createdAt!.toLocal()),
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 10,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TicketStatusChip extends StatelessWidget {
  final String status;

  const _TicketStatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = switch (status.toLowerCase()) {
      'closed' || 'resolved' => const Color(0xFF299764),
      'pending' => const Color(0xFFF59E0B),
      _ => AppColors.primaryOrange,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.isEmpty ? 'open' : status[0].toUpperCase() + status.substring(1),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TicketInput extends StatelessWidget {
  final Key? inputKey;
  final TextEditingController controller;
  final String label;
  final String hint;
  final int maxLines;
  final String? Function(String?)? validator;

  const _TicketInput({
    this.inputKey,
    required this.controller,
    required this.label,
    required this.hint,
    this.maxLines = 1,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: inputKey,
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      decoration: _inputDecoration(label).copyWith(hintText: hint),
    );
  }
}

InputDecoration _inputDecoration(String label) => InputDecoration(
  labelText: label,
  filled: true,
  fillColor: Colors.white,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide.none,
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: Colors.grey.shade200),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.primaryOrange),
  ),
);

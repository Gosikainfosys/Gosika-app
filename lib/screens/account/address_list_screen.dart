import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/address.dart';
import '../../providers/address_provider.dart';
import '../../providers/auth_provider.dart';

class AddressListScreen extends ConsumerWidget {
  const AddressListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addressesAsync = ref.watch(addressListProvider);
    final authState = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: AppColors.creamBackground,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: AppColors.darkText,
            size: 20,
          ),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        title: const Text(
          'Address Book',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.darkText,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Add address',
            onPressed: () => context.push('/addresses/new'),
            icon: const Icon(Icons.add_location_alt_outlined),
            color: AppColors.primaryOrange,
          ),
        ],
      ),
      body: authState.isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryOrange),
            )
          : !authState.isAuthenticated
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 56,
                      color: AppColors.primaryOrange,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Sign in to manage addresses',
                      style: TextStyle(
                        color: AppColors.darkText,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Save delivery locations and choose a default address for checkout.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.secondaryText),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () => context.push('/login'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryOrange,
                      ),
                      child: const Text('Sign In'),
                    ),
                  ],
                ),
              ),
            )
          : addressesAsync.when(
              data: (list) {
                return RefreshIndicator(
                  color: AppColors.primaryOrange,
                  onRefresh: () =>
                      ref.read(addressListProvider.notifier).fetchAddresses(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.paleOrange,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.lightPeach),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.local_shipping_outlined,
                              color: AppColors.primaryOrange,
                              size: 24,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Choose a default address to speed up checkout. You can save multiple delivery locations.',
                                style: TextStyle(
                                  color: AppColors.darkText,
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Saved addresses',
                              style: AppTextStyles.heading3.copyWith(
                                fontSize: 16,
                                color: AppColors.darkText,
                              ),
                            ),
                          ),
                          Text(
                            '${list.length}',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (list.isEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 28,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.location_off_outlined,
                                size: 48,
                                color: AppColors.primaryOrange,
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'No saved addresses',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.darkText,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Add a delivery address to make checkout quicker.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 18),
                              FilledButton.icon(
                                onPressed: () => context.push('/addresses/new'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primaryOrange,
                                ),
                                icon: const Icon(
                                  Icons.add_location_alt_outlined,
                                ),
                                label: const Text('Add your first address'),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        ...list.map(
                          (address) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _AddressCard(address: address),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
              loading: () => const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primaryOrange,
                ),
              ),
              error: (e, s) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.location_off_outlined,
                      color: AppColors.errorRed,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        'Could not load addresses: $e',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.darkText),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => ref
                          .read(addressListProvider.notifier)
                          .fetchAddresses(),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _AddressCard extends ConsumerWidget {
  final CustomerAddress address;
  const _AddressCard({required this.address});

  Future<void> _handleAction(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    if (action == 'edit') {
      await context.push('/addresses/new', extra: address);
      return;
    }

    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Delete address?'),
          content: const Text(
            'This saved location will be removed from your address book.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.errorRed,
              ),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }

    try {
      if (action == 'default') {
        await ref
            .read(addressListProvider.notifier)
            .setDefaultAddress(address.id);
      } else if (action == 'delete') {
        await ref.read(addressListProvider.notifier).deleteAddress(address.id);
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == 'default'
                  ? 'Default delivery address updated.'
                  : 'Address deleted.',
            ),
            backgroundColor: AppColors.successGreen,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: address.isDefault ? AppColors.primaryOrange : AppColors.border,
          width: address.isDefault ? 1.5 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.paleOrange,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  address.label?.isNotEmpty == true
                      ? address.label!
                      : address.addressType,
                  style: const TextStyle(
                    color: AppColors.primaryOrange,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              if (address.isDefault)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.successGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'DEFAULT',
                    style: TextStyle(
                      color: AppColors.successGreen,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              PopupMenuButton<String>(
                tooltip: 'Address actions',
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: AppColors.secondaryText,
                  size: 20,
                ),
                onSelected: (action) {
                  _handleAction(context, ref, action);
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit address'),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Delete address',
                      style: TextStyle(color: AppColors.errorRed),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (address.fullName?.isNotEmpty == true)
            Text(
              address.fullName!,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: AppColors.darkText,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            address.phone,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            address.fullDisplayAddress,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppColors.darkText,
            ),
          ),
          if (!address.isDefault) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _handleAction(context, ref, 'default'),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                label: const Text('Set as default'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

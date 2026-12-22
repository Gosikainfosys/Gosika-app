import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../models/order.dart';
import '../../providers/order_provider.dart';
import '../../providers/return_provider.dart';

const _deliveredOrdersFilter = OrderFilter(status: 'delivered');

class EligibleReturnOrdersSection extends ConsumerWidget {
  final ReturnFilter returnFilter;

  const EligibleReturnOrdersSection({super.key, required this.returnFilter});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(orderListProvider(_deliveredOrdersFilter));
    final orders = state.orders
        .where((order) => order.returnEligibleItems.isNotEmpty)
        .toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Delivered orders',
                  style: TextStyle(
                    color: kNavy,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (state.hasMore && !state.isLoading)
                TextButton(
                  onPressed: state.isFetchingMore
                      ? null
                      : state.error != null
                      ? () => ref
                            .read(
                              orderListProvider(_deliveredOrdersFilter)
                                  .notifier,
                            )
                            .fetchOrders()
                      : () => ref
                            .read(
                              orderListProvider(_deliveredOrdersFilter)
                                  .notifier,
                            )
                            .fetchNextPage(),
                  child: Text(
                    state.error != null ? 'Retry' : 'Load more',
                    style: const TextStyle(
                      color: AppColors.primaryOrange,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Start a return or exchange for an eligible delivered item.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (state.isLoading && orders.isEmpty)
            const SizedBox(
              height: 118,
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.primaryOrange,
                ),
              ),
            )
          else if (state.error != null && orders.isEmpty)
            _InfoCard(
              icon: Icons.cloud_off_outlined,
              text: 'Could not load delivered orders: ${state.error}',
            )
          else if (orders.isEmpty)
            const _InfoCard(
              icon: Icons.inventory_2_outlined,
              text: 'No delivered orders are currently eligible for a return.',
            )
          else
            SizedBox(
              height: 138,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: orders.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final order = orders[index];
                  return _EligibleOrderCard(
                    order: order,
                    onTap: () => _startRequest(context, ref, order),
                  );
                },
              ),
            ),
          if (state.isFetchingMore)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(
                minHeight: 2,
                color: AppColors.primaryOrange,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _startRequest(
    BuildContext context,
    WidgetRef ref,
    Order order,
  ) async {
    final returnId = await context.push<String>(
      '/account/returns/new',
      extra: order,
    );
    if (returnId == null || !context.mounted) return;

    await ref.read(returnListProvider(returnFilter).notifier).fetchReturns();
    await ref
        .read(orderListProvider(_deliveredOrdersFilter).notifier)
        .fetchOrders();
    if (!context.mounted) return;

    await context.push<void>('/account/returns/$returnId');
  }
}

class _EligibleOrderCard extends StatelessWidget {
  final Order order;
  final VoidCallback onTap;

  const _EligibleOrderCard({required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final item = order.returnEligibleItems.first;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          width: 285,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFFE7E9ED)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: item.image == null || item.image!.isEmpty
                    ? Container(
                        width: 66,
                        height: 66,
                        color: const Color(0xFFF2F3F5),
                        child: const Icon(
                          Icons.inventory_2_outlined,
                          color: Colors.grey,
                        ),
                      )
                    : CachedNetworkImage(
                        imageUrl: item.image!,
                        width: 66,
                        height: 66,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => Container(
                          width: 66,
                          height: 66,
                          color: const Color(0xFFF2F3F5),
                          child: const Icon(
                            Icons.inventory_2_outlined,
                            color: Colors.grey,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order #${order.orderNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: kNavy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${order.returnEligibleItems.length} eligible item${order.returnEligibleItems.length == 1 ? '' : 's'}',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11,
                      ),
                    ),
                    if (order.returnWindowExpiresAt != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        'Return by ${_formatDate(order.returnWindowExpiresAt!)}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 10,
                        ),
                      ),
                    ],
                    const SizedBox(height: 7),
                    const Row(
                      children: [
                        Text(
                          'Request',
                          style: TextStyle(
                            color: AppColors.primaryOrange,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: AppColors.primaryOrange,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoCard({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 70),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7E9ED)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade500),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) =>
    '${date.toLocal().day}/${date.toLocal().month}/${date.toLocal().year}';

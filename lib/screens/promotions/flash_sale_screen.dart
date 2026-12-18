import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/api_client.dart';
import '../../models/deal_product.dart';
import '../../models/product.dart';
import '../../providers/catalog_provider.dart';
import '../home/widgets/modern_product_card.dart';

class FlashSaleScreen extends ConsumerStatefulWidget {
  const FlashSaleScreen({super.key});

  @override
  ConsumerState<FlashSaleScreen> createState() => _FlashSaleScreenState();
}

class _FlashSaleScreenState extends ConsumerState<FlashSaleScreen> {
  late Timer _timer;
  Duration _timeLeft = const Duration(hours: 4, minutes: 28, seconds: 45);
  int _selectedFilterIndex = 0;

  final List<String> _filters = ['All Deals', '-50% OFF', '-30% OFF', '-20% OFF', 'Under Rs 1000'];

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_timeLeft.inSeconds > 0) {
        setState(() {
          _timeLeft = _timeLeft - const Duration(seconds: 1);
        });
      } else {
        _timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _twoDigits(int n) => n.toString().padLeft(2, '0');

  ModernProductData _mapDealProduct(DealProduct deal) {
    final img = ApiClient.apiImage(deal.imageUrl);
    final disc = deal.discountPercentage > 0 ? '-${deal.discountPercentage}%' : '';

    return ModernProductData(
      id: deal.id,
      title: deal.name,
      subtitle: deal.brandName ?? 'Flash Sale',
      imageUrl: img,
      currentPrice: 'Rs. ${deal.price.toStringAsFixed(0)}',
      oldPrice: deal.compareAtPrice != null ? 'Rs. ${deal.compareAtPrice!.toStringAsFixed(0)}' : null,
      discountBadge: disc,
      rating: 4.6,
      reviewsCount: 90,
      originalProduct: Product(
        id: deal.id,
        name: deal.name,
        slug: deal.slug,
        price: deal.price,
        compareAtPrice: deal.compareAtPrice,
        image: img,
        images: [img],
        variants: [],
        ratingAvg: 4.6,
        ratingCount: 90,
        isFeatured: true,
        status: 'published',
        stockStatus: 'in_stock',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dealsAsync = ref.watch(dealsProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          // App Bar with Timer Banner
          SliverAppBar(
            backgroundColor: AppColors.primaryOrange,
            expandedHeight: 180,
            pinned: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
              onPressed: () => context.pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                padding: const EdgeInsets.fromLTRB(16, 60, 16, 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFFF7A00), Color(0xFFFF5500)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.flash_on_rounded, color: Colors.white, size: 24),
                        const SizedBox(width: 8),
                        const Text(
                          'FLASH SALE',
                          style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text('Ending in:', style: TextStyle(color: Colors.white70, fontSize: 13)),
                        const SizedBox(width: 8),
                        _buildTimerBox(_twoDigits(_timeLeft.inHours), 'HRS'),
                        const Text(' : ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        _buildTimerBox(_twoDigits(_timeLeft.inMinutes.remainder(60)), 'MIN'),
                        const Text(' : ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        _buildTimerBox(_twoDigits(_timeLeft.inSeconds.remainder(60)), 'SEC'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Filters Bar
          SliverToBoxAdapter(
            child: Container(
              height: 50,
              margin: const EdgeInsets.symmetric(vertical: 8),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _filters.length,
                itemBuilder: (context, index) {
                  final isSelected = _selectedFilterIndex == index;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_filters[index]),
                      selected: isSelected,
                      selectedColor: AppColors.primaryOrange,
                      backgroundColor: Colors.grey.shade100,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : kNavy,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(
                          color: isSelected ? AppColors.primaryOrange : Colors.grey.shade300,
                        ),
                      ),
                      onSelected: (selected) {
                        if (selected) setState(() => _selectedFilterIndex = index);
                      },
                    ),
                  );
                },
              ),
            ),
          ),

          // Flash Sale Products Grid
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            sliver: dealsAsync.when(
              data: (deals) {
                final list = deals.map(_mapDealProduct).toList();
                if (list.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(40),
                      child: Center(
                        child: Text('No flash sale deals available at the moment.', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                      ),
                    ),
                  );
                }
                return SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.68,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      return ModernProductCard(product: list[index]);
                    },
                    childCount: list.length,
                  ),
                );
              },
              loading: () => const SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(color: AppColors.primaryOrange),
                  ),
                ),
              ),
              error: (err, stack) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Center(
                    child: Text('Failed to load flash deals: $err', style: const TextStyle(color: Colors.red, fontSize: 12)),
                  ),
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  Widget _buildTimerBox(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: AppColors.primaryOrange,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.bold,
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart' hide Banner;
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../models/campaign.dart';
import '../../../models/product.dart';

class PromoBanner extends StatefulWidget {
  final List<Banner>? banners;
  final List<Campaign>? campaigns;

  const PromoBanner({
    super.key,
    this.banners,
    this.campaigns,
  });

  @override
  State<PromoBanner> createState() => _PromoBannerState();
}

class _PromoBannerState extends State<PromoBanner> {
  int _activePage = 0;
  late PageController _pageController;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoPlay();
  }

  int get _itemCount {
    if (widget.campaigns != null && widget.campaigns!.isNotEmpty) {
      return widget.campaigns!.length;
    }
    if (widget.banners != null && widget.banners!.isNotEmpty) {
      return widget.banners!.length;
    }
    return 0;
  }

  void _startAutoPlay() {
    final count = _itemCount;
    _timer?.cancel();
    if (count > 1) {
      _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
        if (!mounted || !_pageController.hasClients) return;
        final nextPage = (_activePage + 1) % count;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
        );
      });
    }
  }

  @override
  void didUpdateWidget(covariant PromoBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.banners != oldWidget.banners || widget.campaigns != oldWidget.campaigns) {
      _startAutoPlay();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _handleBannerTap(String? link) {
    if (link != null && link.isNotEmpty) {
      if (link.startsWith('/')) {
        context.push(link);
      } else {
        context.push('/shop');
      }
    } else {
      context.push('/shop');
    }
  }

  Widget _buildImageErrorWidget(VoidCallback? onRetry) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.campaign_rounded,
              size: 40,
              color: AppColors.primaryOrange,
            ),
            const SizedBox(height: 6),
            if (onRetry != null)
              GestureDetector(
                onTap: onRetry,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.refresh_rounded, size: 12, color: AppColors.secondaryText),
                    SizedBox(width: 4),
                    Text(
                      'Retry Image',
                      style: TextStyle(fontSize: 10, color: AppColors.secondaryText, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final campaigns = widget.campaigns;
    final banners = widget.banners;
    final isMobile = MediaQuery.of(context).size.width < 600;

    // 1. Production Hero Campaigns (GET /api/v1/campaigns)
    if (campaigns != null && campaigns.isNotEmpty) {
      return Column(
        children: [
          SizedBox(
            height: 195,
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) {
                setState(() => _activePage = index);
              },
              itemCount: campaigns.length,
              itemBuilder: (context, index) {
                final c = campaigns[index];
                final imageUrl = c.getImageUrl(isMobile);
                final discText = c.discountText;

                return GestureDetector(
                  onTap: () => context.push('/shop'),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFFFFFFFF),
                          const Color(0xFFF8FAFC),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0C000000),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          // Left Responsive Text Column
                          Expanded(
                            flex: 6,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Container(
                                constraints: const BoxConstraints(maxWidth: 220),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (c.title.isNotEmpty)
                                      Text(
                                        c.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodyMedium.copyWith(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.darkText,
                                          height: 1.2,
                                        ),
                                      ),
                                    const SizedBox(height: 4),

                                    if (discText != null) ...[
                                      Text(
                                        discText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.heading1.copyWith(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                          color: AppColors.primaryOrange,
                                          height: 1.1,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                    ],

                                    if (c.tagline.isNotEmpty || c.description.isNotEmpty) ...[
                                      Text(
                                        c.tagline.isNotEmpty ? c.tagline : c.description,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodySmall.copyWith(
                                          fontSize: 11,
                                          color: AppColors.secondaryText,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                    ],

                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryOrange,
                                        borderRadius: BorderRadius.circular(16),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x30FF5722),
                                            blurRadius: 6,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        'Explore Deals',
                                        style: AppTextStyles.button.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 8),

                          // Right Image Column
                          if (imageUrl.isNotEmpty)
                            Expanded(
                              flex: 5,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: CachedNetworkImage(
                                  imageUrl: imageUrl,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => Container(
                                    color: Colors.grey[100],
                                    child: const Center(
                                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryOrange),
                                    ),
                                  ),
                                  errorWidget: (context, error, stackTrace) {
                                    return _buildImageErrorWidget(() => setState(() {}));
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),

          // Dynamic Indicators
          if (campaigns.length > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                campaigns.length,
                (index) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: index == _activePage ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: index == _activePage
                        ? AppColors.primaryOrange
                        : AppColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    // 2. Separate Banners Feature (GET /api/v1/banners)
    if (banners != null && banners.isNotEmpty) {
      return Column(
        children: [
          SizedBox(
            height: 185,
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) {
                setState(() => _activePage = index);
              },
              itemCount: banners.length,
              itemBuilder: (context, index) {
                final b = banners[index];
                final imageUrl = ApiClient.apiImage(b.imageUrl);

                return GestureDetector(
                  onTap: () => _handleBannerTap(b.link),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      color: Colors.white,
                      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0C000000),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: imageUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            errorWidget: (context, error, stackTrace) =>
                                _buildImageErrorWidget(() => setState(() {})),
                          )
                        : _buildImageErrorWidget(null),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),

          if (banners.length > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                banners.length,
                (index) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: index == _activePage ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: index == _activePage
                        ? AppColors.primaryOrange
                        : AppColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    // 3. Deliberate Neutral Fallback Hero (when no active campaigns or banners exist)
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      height: 170,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFFFF7A00), Color(0xFFFF5500)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x20FF5722),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'WELCOME TO GOSIKA',
                      style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Your Shopping Destination across Nepal',
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900, height: 1.2),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => context.push('/shop'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primaryOrange,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        minimumSize: const Size(90, 32),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 0,
                      ),
                      child: const Text('Shop Now', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
            const Icon(Icons.shopping_bag_outlined, size: 64, color: Colors.white24),
          ],
        ),
      ),
    );
  }
}

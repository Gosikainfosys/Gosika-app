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
        borderRadius: BorderRadius.circular(18),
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

  Widget _buildExploreButton() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primaryOrange,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Explore Deals',
            style: AppTextStyles.button.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 14,
            color: Colors.white,
          ),
        ],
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
            height: 185,
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) {
                setState(() => _activePage = index);
              },
              itemCount: campaigns.length,
              itemBuilder: (context, index) {
                final c = campaigns[index];
                final imageUrl = c.getImageUrl(isMobile);

                return GestureDetector(
                  onTap: () => context.push('/shop'),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: AppColors.white,
                      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0C000000),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        // Full Background Hero Image
                        Positioned.fill(
                          child: imageUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: imageUrl,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => Container(
                                    color: Colors.grey[100],
                                    child: const Center(
                                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryOrange),
                                    ),
                                  ),
                                  errorWidget: (context, error, stackTrace) =>
                                      _buildImageErrorWidget(() => setState(() {})),
                                )
                              : _buildImageErrorWidget(null),
                        ),

                        // Bottom-Left ONLY Button on Hero (No Texts)
                        Positioned(
                          left: 16,
                          bottom: 16,
                          child: _buildExploreButton(),
                        ),
                      ],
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
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.white,
                      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0C000000),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        // Full Background Hero Image
                        Positioned.fill(
                          child: imageUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: imageUrl,
                                  fit: BoxFit.cover,
                                  errorWidget: (context, error, stackTrace) =>
                                      _buildImageErrorWidget(() => setState(() {})),
                                )
                              : _buildImageErrorWidget(null),
                        ),

                        // Bottom-Left ONLY Button on Hero (No Texts)
                        Positioned(
                          left: 16,
                          bottom: 16,
                          child: _buildExploreButton(),
                        ),
                      ],
                    ),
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

    // 3. Fallback Hero (when no active campaigns or banners exist)
    return GestureDetector(
      onTap: () => context.push('/shop'),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        height: 170,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: AppColors.paleOrange,
          border: Border.all(color: AppColors.lightPeach),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            const Positioned(
              right: 20,
              bottom: 20,
              child: Icon(Icons.shopping_bag_outlined, size: 80, color: AppColors.lightPeach),
            ),
            Positioned(
              left: 16,
              bottom: 16,
              child: _buildExploreButton(),
            ),
          ],
        ),
      ),
    );
  }
}

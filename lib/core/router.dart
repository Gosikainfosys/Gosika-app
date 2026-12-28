import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_provider.dart';
import '../models/product.dart';
import '../models/order.dart';
import '../models/address.dart';
import '../models/review.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/welcome_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/verify_email_screen.dart';
import '../screens/location/location_permission_screen.dart';
import '../screens/catalog/product_detail_screen.dart';
import '../screens/catalog/product_list_screen.dart';
import '../screens/catalog/search_screen.dart';
import '../screens/cart/cart_screen.dart';
import '../screens/checkout/checkout_screen.dart';
import '../screens/checkout/address_form_screen.dart';
import '../screens/checkout/order_success_screen.dart';
import '../screens/orders/order_list_screen.dart';
import '../screens/orders/order_detail_screen.dart';
import '../screens/orders/returns_screen.dart';
import '../screens/orders/return_detail_screen.dart';
import '../screens/orders/return_request_form_screen.dart';
import '../screens/account/account_screen.dart';
import '../screens/account/profile_screen.dart';
import '../screens/account/address_list_screen.dart';
import '../screens/account/my_reviews_screen.dart';
import '../screens/account/review_detail_screen.dart';
import '../screens/account/write_review_screen.dart';
import '../screens/account/wishlist_screen.dart';
import '../screens/account/support_tickets_screen.dart';
import '../screens/message/message_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/main_navigation_screen.dart';
import '../screens/checkout/payment_webview_screen.dart';
import '../screens/promotions/flash_sale_screen.dart';
import '../screens/orders/order_tracking_screen.dart';
import '../screens/auth/verify_phone_screen.dart';
import '../screens/auth/google_auth_webview_screen.dart';

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(authProvider, (previous, next) {
      if (previous?.isAuthenticated != next.isAuthenticated) {
        notifyListeners();
      }
    });
  }
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});

final routerProvider = Provider<GoRouter>((ref) {
  final routerNotifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: routerNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isAuthenticated = authState.isAuthenticated;
      final isSplash = state.matchedLocation == '/splash';
      final isLoggingIn = state.matchedLocation == '/login';
      final isRegistering = state.matchedLocation == '/register';
      final isWelcome = state.matchedLocation == '/welcome';

      if (isSplash) return null;

      if (isAuthenticated && (isLoggingIn || isRegistering || isWelcome)) {
        return '/';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/location-permission',
        builder: (context, state) => const LocationPermissionScreen(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => const MainNavigationScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/auth/google-webview',
        builder: (context, state) => const GoogleAuthWebViewScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) {
          final email = state.extra as String? ?? '';
          return VerifyEmailScreen(email: email);
        },
      ),
      GoRoute(
        path: '/verify-phone',
        builder: (context, state) {
          final phone = state.extra as String? ?? '';
          return VerifyPhoneScreen(phone: phone);
        },
      ),
      GoRoute(
        path: '/shop',
        builder: (context, state) {
          final category = state.uri.queryParameters['category'];
          final brand = state.uri.queryParameters['brand'];
          final query = state.uri.queryParameters['q'];
          final lat = double.tryParse(state.uri.queryParameters['lat'] ?? '');
          final lng = double.tryParse(state.uri.queryParameters['lng'] ?? '');
          final radius = double.tryParse(
            state.uri.queryParameters['radius'] ?? '',
          );

          return ProductListScreen(
            title: query != null
                ? 'Search: "$query"'
                : (category != null ? 'Category: $category' : 'Shop'),
            categoryId: category,
            brandId: brand,
            search: query,
            lat: lat,
            lng: lng,
            radius: radius,
          );
        },
      ),
      GoRoute(
        path: '/categories/:uuid',
        builder: (context, state) {
          final uuid = state.pathParameters['uuid']!;
          final title = state.uri.queryParameters['name'];
          return ProductListScreen(
            title: title ?? 'Category',
            categoryId: uuid,
          );
        },
      ),
      GoRoute(
        path: '/brands/:uuid',
        builder: (context, state) {
          final uuid = state.pathParameters['uuid']!;
          final title = state.uri.queryParameters['name'];
          return ProductListScreen(title: title ?? 'Brand', brandId: uuid);
        },
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) {
          final query = state.uri.queryParameters['q'];
          if (query == null || query.isEmpty) {
            return const SearchScreen();
          }
          return ProductListScreen(title: 'Search: "$query"', search: query);
        },
      ),
      GoRoute(
        path: '/products/:uuid',
        builder: (context, state) {
          final uuid = state.pathParameters['uuid']!;
          final product = state.extra as Product?;
          return ProductDetailScreen(productId: uuid, initialProduct: product);
        },
      ),
      GoRoute(path: '/cart', builder: (context, state) => const CartScreen()),
      GoRoute(
        path: '/checkout',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final selectedIds = (extra?['selectedItemIds'] as List?)
              ?.cast<String>();
          return CheckoutScreen(selectedItemIds: selectedIds);
        },
      ),
      GoRoute(
        path: '/checkout/address/new',
        builder: (context, state) => const AddressFormScreen(),
      ),
      GoRoute(
        path: '/addresses',
        builder: (context, state) => const AddressListScreen(),
      ),
      GoRoute(
        path: '/addresses/new',
        builder: (context, state) {
          final address = state.extra;
          return AddressFormScreen(
            address: address is CustomerAddress ? address : null,
          );
        },
      ),
      GoRoute(
        path: '/checkout/payment',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>;
          return PaymentWebViewScreen(
            orderId: extra['orderId'],
            method: extra['method'],
            paymentUrl: extra['paymentUrl'],
          );
        },
      ),
      GoRoute(
        path: '/checkout/success',
        builder: (context, state) {
          if (state.extra is Order) {
            final order = state.extra as Order;
            return OrderSuccessScreen(
              orderNumber: order.orderNumber,
              orderId: order.id,
              deliveryOtp: order.deliveryOtp,
            );
          } else if (state.extra is Map<String, dynamic>) {
            final map = state.extra as Map<String, dynamic>;
            return OrderSuccessScreen(
              orderNumber: map['orderNumber']?.toString() ?? '',
              orderId: map['orderId']?.toString(),
              deliveryOtp: map['deliveryOtp']?.toString(),
            );
          }
          final orderNo = state.extra as String? ?? '';
          return OrderSuccessScreen(orderNumber: orderNo);
        },
      ),
      GoRoute(
        path: '/flash-sale',
        builder: (context, state) => const FlashSaleScreen(),
      ),
      GoRoute(
        path: '/orders',
        builder: (context, state) => const OrderListScreen(),
      ),
      GoRoute(
        path: '/orders/:uuid/tracking',
        builder: (context, state) {
          final uuid = state.pathParameters['uuid']!;
          return OrderTrackingScreen(orderId: uuid);
        },
      ),
      GoRoute(
        path: '/orders/:uuid',
        builder: (context, state) {
          final uuid = state.pathParameters['uuid']!;
          return OrderDetailScreen(orderId: uuid);
        },
      ),
      GoRoute(
        path: '/account',
        builder: (context, state) => const AccountScreen(),
      ),
      GoRoute(
        path: '/messages',
        builder: (context, state) => const MessageScreen(),
      ),
      GoRoute(
        path: '/messages/conversations/:conversationId',
        builder: (context, state) => MessageScreen(
          initialConversationId: state.pathParameters['conversationId'],
        ),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const MessageScreen(initialTab: 1),
      ),
      GoRoute(
        path: '/account/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/account/addresses',
        builder: (context, state) => const AddressListScreen(),
      ),
      GoRoute(
        path: '/account/reviews',
        builder: (context, state) => const MyReviewsScreen(),
      ),
      GoRoute(
        path: '/account/reviews/write',
        builder: (context, state) => state.extra is PendingReviewItem
            ? WriteReviewScreen(item: state.extra as PendingReviewItem)
            : const MyReviewsScreen(),
      ),
      GoRoute(
        path: '/account/reviews/:reviewId',
        builder: (context, state) => state.extra is CustomerReview
            ? ReviewDetailScreen(review: state.extra as CustomerReview)
            : const MyReviewsScreen(),
      ),
      GoRoute(
        path: '/account/returns',
        builder: (context, state) => const ReturnsScreen(),
      ),
      GoRoute(
        path: '/account/returns/new',
        builder: (context, state) => state.extra is Order
            ? ReturnRequestFormScreen(order: state.extra as Order)
            : const ReturnsScreen(),
      ),
      GoRoute(
        path: '/account/returns/:returnId',
        builder: (context, state) =>
            ReturnDetailScreen(returnId: state.pathParameters['returnId']!),
      ),
      GoRoute(
        path: '/account/support-tickets',
        builder: (context, state) => const SupportTicketsScreen(),
      ),
      GoRoute(
        path: '/account/support-tickets/new',
        builder: (context, state) => const SupportTicketFormScreen(),
      ),
      GoRoute(
        path: '/account/support-tickets/:ticketId',
        builder: (context, state) => SupportTicketDetailScreen(
          ticketId: state.pathParameters['ticketId']!,
        ),
      ),
      GoRoute(
        path: '/wishlist',
        builder: (context, state) => const WishlistScreen(),
      ),
    ],
  );
});

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/booking/presentation/bookings_list_screen.dart';
import '../../features/chat/presentation/chat_list_screen.dart';
import '../../features/discovery/presentation/professional_profile_screen.dart';
import '../../features/loyalty/presentation/loyalty_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/payments/presentation/wallet_screen.dart';
import '../../features/professional/presentation/availability_screen.dart';
import '../../features/professional/presentation/boost_analytics_screen.dart';
import '../../features/professional/presentation/boost_profile_screen.dart';
import '../../features/professional/presentation/coupons_screen.dart';
import '../../features/professional/presentation/portfolio_screen.dart';
import '../../features/professional/presentation/promotions_screen.dart';
import '../../features/professional/presentation/refer_customers_screen.dart';
import '../../features/professional/presentation/service_management_screen.dart';
import '../../features/professional/presentation/subscription_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../utils/responsive_helper.dart';
import 'booking_detail_slide_out.dart';
import 'page_slide_out.dart';

({String title, Widget child})? _slideOutPageFor(String route) {
  switch (route) {
    case '/bookings':
      return (title: 'Bookings', child: const BookingsListScreen());
    case '/services':
    case '/service-management':
      return (title: 'Services', child: const ServiceManagementScreen());
    case '/portfolio':
      return (title: 'Portfolio', child: const PortfolioScreen());
    case '/wallet':
      return (title: 'Wallet', child: const WalletScreen());
    case '/loyalty':
    case '/rewards':
      return (title: 'Rewards', child: const LoyaltyScreen());
    case '/settings':
      return (title: 'Settings', child: const SettingsScreen());
    case '/notifications':
      return (title: 'Notifications', child: const NotificationsScreen());
    case '/subscription':
      return (title: 'Subscription', child: const SubscriptionScreen());
    case '/promotions':
      return (title: 'Promotions', child: const PromotionsScreen());
    case '/availability':
      return (title: 'Availability', child: const AvailabilityScreen());
    case '/coupons':
      return (title: 'Coupons', child: const CouponsScreen());
    case '/refer':
      return (title: 'Refer Customers', child: const ReferCustomersScreen());
    case '/boost':
      return (title: 'Boost Profile', child: const BoostProfileScreen());
    case '/boost/analytics':
      return (
        title: 'Boost Analytics',
        child: const BoostAnalyticsScreen(),
      );
    case '/chat/list':
      return (title: 'Messages', child: const ChatListScreen());
  }

  if (route.startsWith('/professional/')) {
    final id = route.substring('/professional/'.length);
    if (id.isNotEmpty && !id.contains('/')) {
      return (
        title: 'Professional',
        child: ProfessionalProfileScreen(professionalId: id),
      );
    }
  }

  return null;
}

void _closeSlideOutThenPush(BuildContext context, String route) {
  final scope = SlideOutScope.maybeOf(context);
  if (scope == null) {
    context.push(route);
    return;
  }

  final router = GoRouter.of(context);
  scope.close();
  Future.delayed(const Duration(milliseconds: 300), () {
    router.push(route);
  });
}

/// Desktop-aware navigation helper.
///
/// Known app pages open inside the slide-out panel (pushing onto the current
/// slide-out stack when one is already open). Unknown routes close any open
/// slide-out first, then navigate so overlays never stack.
Future<void> openSlideOutAwareRoute(BuildContext context, String route) async {
  final path = route.split('?').first;

  if (path.startsWith('/bookings/') &&
      path.length > '/bookings/'.length) {
    await openBookingDetails(
      context,
      path.substring('/bookings/'.length),
    );
    return;
  }

  final page = _slideOutPageFor(path);
  final scope = SlideOutScope.maybeOf(context);

  if (page != null) {
    if (scope != null) {
      scope.push(page.title, page.child);
      return;
    }
    if (ResponsiveHelper.isDesktop(context)) {
      await showPageSlideOut(context, title: page.title, child: page.child);
      return;
    }
  }

  if (scope != null) {
    _closeSlideOutThenPush(context, route);
    return;
  }

  if (context.mounted) {
    context.push(route);
  }
}

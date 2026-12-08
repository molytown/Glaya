import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/booking/presentation/booking_detail_screen.dart';
import '../utils/responsive_helper.dart';
import '../theme/colors.dart';
import 'page_slide_out.dart';

/// Opens booking details as a right-side slide-out panel instead of
/// navigating to the full booking details page.
Future<void> showBookingDetailSlideOut(BuildContext context, String bookingId) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close booking details',
    barrierColor: Color(0xFF000000).withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (context, animation, secondaryAnimation) =>
        BookingDetailSlideOut(bookingId: bookingId),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

/// Opens booking details in the most appropriate surface:
/// - inside an existing page slide-out: pushes a new slide-out page
/// - desktop outside a slide-out: opens the booking slide-out panel
/// - mobile: navigates to the booking details route
Future<void> openBookingDetails(BuildContext context, String bookingId) async {
  final scope = SlideOutScope.maybeOf(context);
  if (scope != null) {
    scope.push(
      'Booking Details',
      BookingDetailScreen(bookingId: bookingId, embedded: true),
    );
    return;
  }

  if (ResponsiveHelper.isDesktop(context)) {
    await showBookingDetailSlideOut(context, bookingId);
    return;
  }

  if (context.mounted) {
    context.push('/bookings/$bookingId');
  }
}

class BookingDetailSlideOut extends StatelessWidget {
  final String bookingId;

  const BookingDetailSlideOut({super.key, required this.bookingId});

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveHelper.isDesktop(context);
    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: isDesktop ? 560.0 : double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            color: GlayaColors.pinkBg,
            boxShadow: [
              BoxShadow(
                color: Color(0xFF000000),
                blurRadius: 30,
                offset: Offset(-8, 0),
              ),
            ],
          ),
          child: BookingDetailScreen(
            bookingId: bookingId,
            embedded: true,
          ),
        ),
      ),
    );
  }
}

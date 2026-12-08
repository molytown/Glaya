import 'package:flutter/material.dart';
import '../../features/chat/presentation/chat_screen.dart';
import '../utils/responsive_helper.dart';
import 'floating_chat_overlay.dart';
import 'page_slide_out.dart';

/// Opens the booking chat. On tablet/desktop it floats above the page as a
/// non-modal panel (page stays interactive); on phones it's a modal dialog.
Future<void> showBookingChatDialog(BuildContext context, String bookingId) {
  final width = MediaQuery.of(context).size.width;
  if (width >= 600) {
    PageSlideOut.closeAll();
    FloatingChatOverlay.show(bookingId);
    return Future.value();
  }
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close chat',
    barrierColor: Color(0xFF000000),
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (context, animation, secondaryAnimation) =>
        BookingChatDialog(bookingId: bookingId),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: ResponsiveHelper.isDesktop(context)
              ? const Offset(0.2, 0.2)
              : const Offset(0, 0.15),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

class BookingChatDialog extends StatelessWidget {
  final String bookingId;

  const BookingChatDialog({super.key, required this.bookingId});

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveHelper.isDesktop(context);
    final screen = MediaQuery.of(context).size;

    if (isDesktop) {
      // Bottom-right positioned dialog on desktop
      return Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 315,
              height: screen.height * 0.49,
              constraints: const BoxConstraints(
                minWidth: 245,
                maxWidth: 350,
                minHeight: 280,
                maxHeight: 500,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xFF000000).withValues(alpha: 0.2),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ChatScreen(
                  bookingId: bookingId,
                  embedded: true,
                  onClose: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Centered dialog on mobile/tablet
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 40),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: screen.height * 0.82,
          child: ChatScreen(
            bookingId: bookingId,
            embedded: true,
            onClose: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }
}

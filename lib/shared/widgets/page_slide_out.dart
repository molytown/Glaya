import 'package:flutter/material.dart';
import '../utils/responsive_helper.dart';

class _SlideOutPage {
  final String title;
  final Widget child;

  const _SlideOutPage({required this.title, required this.child});
}

/// Scope exposed to content hosted inside [PageSlideOut]. It lets embedded
/// screens push additional pages into the same slide-out panel or pop back
/// to the previous page without stacking another dialog.
class SlideOutScope extends InheritedWidget {
  final bool canPopPage;
  final void Function(String title, Widget child) pushPage;
  final VoidCallback popPage;
  final VoidCallback dismiss;

  const SlideOutScope({
    super.key,
    required this.canPopPage,
    required this.pushPage,
    required this.popPage,
    required this.dismiss,
    required super.child,
  });

  static SlideOutScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<SlideOutScope>();
  }

  static SlideOutScope of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'SlideOutScope not found in context');
    return scope!;
  }

  void push(String title, Widget child) => pushPage(title, child);
  void pop() => popPage();
  void close() => dismiss();

  @override
  bool updateShouldNotify(SlideOutScope oldWidget) {
    return canPopPage != oldWidget.canPopPage;
  }
}

/// Opens any page content as a right-side slide-out panel instead of
/// navigating to a full page. Desktop: ~760px panel; mobile: full width.
Future<void> showPageSlideOut(
  BuildContext context, {
  required String title,
  required Widget child,
}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close $title',
    barrierColor: Color(0xFF000000).withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (context, animation, secondaryAnimation) =>
        PageSlideOut(title: title, child: child),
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

class PageSlideOut extends StatefulWidget {
  final String title;
  final Widget child;

  const PageSlideOut({super.key, required this.title, required this.child});

  static final List<VoidCallback> _closers = [];

  static bool get isOpen => _closers.isNotEmpty;

  /// Closes every open page slide-out. Used before opening non-slide-out
  /// features (for example the floating chat) so panels never overlap.
  static void closeAll() {
    for (final close in List<VoidCallback>.of(_closers)) {
      close();
    }
  }

  static void _registerClose(VoidCallback closer) => _closers.add(closer);

  static void _unregisterClose(VoidCallback closer) =>
      _closers.remove(closer);

  @override
  State<PageSlideOut> createState() => _PageSlideOutState();
}

class _PageSlideOutState extends State<PageSlideOut> {
  late final List<_SlideOutPage> _pages;
  late final VoidCallback _closeRoute;

  @override
  void initState() {
    super.initState();
    _pages = [
      _SlideOutPage(title: widget.title, child: widget.child),
    ];
    _closeRoute = _popRoute;
    PageSlideOut._registerClose(_closeRoute);
  }

  @override
  void dispose() {
    PageSlideOut._unregisterClose(_closeRoute);
    super.dispose();
  }

  void _popRoute() {
    PageSlideOut._unregisterClose(_closeRoute);
    if (mounted) Navigator.of(context).pop();
  }

  void _pushPage(String title, Widget child) {
    setState(() {
      _pages.add(_SlideOutPage(title: title, child: child));
    });
  }

  void _popPage() {
    if (_pages.length > 1) {
      setState(() => _pages.removeLast());
    } else {
      _popRoute();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveHelper.isDesktop(context);
    final current = _pages.last;
    return SlideOutScope(
      canPopPage: _pages.length > 1,
      pushPage: _pushPage,
      popPage: _popPage,
      dismiss: _popRoute,
      child: Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: isDesktop ? 780.0 : double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF000000),
                  blurRadius: 30,
                  offset: Offset(-8, 0),
                ),
              ],
            ),
            child: Column(
              children: [
                _SlideOutHeader(
                  title: current.title,
                  canGoBack: _pages.length > 1,
                  onBack: _popPage,
                ),
                Expanded(
                  child: IndexedStack(
                    index: _pages.length - 1,
                    children: [
                      for (final page in _pages) page.child,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlideOutHeader extends StatelessWidget {
  final String title;
  final bool canGoBack;
  final VoidCallback onBack;

  const _SlideOutHeader({
    required this.title,
    required this.canGoBack,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(canGoBack ? Icons.arrow_back : Icons.close,
                color: const Color(0xFF1A1A1A)),
            onPressed: onBack,
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1A1A1A),
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

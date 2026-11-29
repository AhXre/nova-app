import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_spacing.dart';
import 'nova_breakpoints.dart';
import 'nova_bottom_nav.dart';
import 'nova_destination.dart';
import 'nova_nav_rail.dart';
import 'nova_top_bar.dart';

class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationChanged,
    required this.child,
    required this.onOpenAccount,
    this.actions = const <Widget>[],
    super.key,
  });

  final List<NovaDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationChanged;
  final Widget child;
  final List<Widget> actions;
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final width = constraints.maxWidth;
        final isMobile = NovaBreakpoints.isMobile(width);
        final railWidth = isMobile ? 0.0 : NovaSpacing.railWidth;

        return Scaffold(
          backgroundColor: NovaColors.background,
          body: SafeArea(
            top: true,
            bottom: true,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  left: railWidth,
                  top: NovaSpacing.headerHeight,
                  bottom: isMobile ? NovaSpacing.navHeight : 0,
                  child: _content(width, isMobile),
                ),
                if (!isMobile)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: NovaSpacing.railWidth,
                    child: NovaNavRail(
                      destinations: destinations,
                      selectedIndex: selectedIndex,
                      onDestinationChanged: onDestinationChanged,
                    ),
                  ),
                Positioned(
                  left: railWidth,
                  right: 0,
                  top: 0,
                  child: NovaTopBar(
                    actions: actions,
                    onOpenAccount: onOpenAccount,
                  ),
                ),
                if (isMobile)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: NovaBottomNav(
                      destinations: destinations,
                      selectedIndex: selectedIndex,
                      onDestinationChanged: onDestinationChanged,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _content(double width, bool isMobile) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: NovaBreakpoints.contentMaxWidth(width),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: NovaSpacing.margin),
          child: _scrollView(isMobile),
        ),
      ),
    );
  }

  Widget _scrollView(bool isMobile) {
    final view = SingleChildScrollView(
      padding: const EdgeInsets.only(
        top: NovaSpacing.lg,
        bottom: NovaSpacing.xl,
      ),
      child: child,
    );

    return isMobile ? view : Scrollbar(child: view);
  }
}

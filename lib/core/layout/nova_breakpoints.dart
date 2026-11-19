abstract final class NovaBreakpoints {
  static const double mobile = 600;
  static const double desktop = 1024;
  static const double tabletContent = 760;
  static const double desktopContent = 1040;

  static bool isMobile(double width) => width < mobile;

  static bool isDesktop(double width) => width >= desktop;

  static double contentMaxWidth(double width) {
    if (isDesktop(width)) return desktopContent;
    if (width >= mobile) return tabletContent;
    return double.infinity;
  }
}

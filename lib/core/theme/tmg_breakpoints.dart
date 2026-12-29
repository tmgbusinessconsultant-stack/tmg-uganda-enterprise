enum TmgWindowClass { compact, medium, expanded, large, extraLarge }

abstract final class TmgBreakpoints {
  static const double medium = 600;
  static const double expanded = 840;
  static const double large = 1200;
  static const double extraLarge = 1600;
  static const double shortHeight = 480;
  static const double fixedPaneExpanded = 360;
  static const double fixedPaneLarge = 412;
  static TmgWindowClass ofWidth(double w) => w >= extraLarge
      ? TmgWindowClass.extraLarge
      : w >= large
      ? TmgWindowClass.large
      : w >= expanded
      ? TmgWindowClass.expanded
      : w >= medium
      ? TmgWindowClass.medium
      : TmgWindowClass.compact;
  static bool isCompact(double w) => w < medium;
  static bool isMediumUp(double w) => w >= medium;
  static bool isExpandedUp(double w) => w >= expanded;
  static double pageMargin(double w) => w < medium ? 16 : 24;
  static double fixedPaneWidth(double w) =>
      w >= large ? fixedPaneLarge : fixedPaneExpanded;
}

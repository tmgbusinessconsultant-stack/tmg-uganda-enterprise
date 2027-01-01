import 'package:flutter/widgets.dart';

/// M3 window & container size classes (TMG-EP04).
abstract final class TmgBreakpoints {
  static const double compactMax = 600;
  static const double mediumMax = 840;
  static const double expandedMax = 1200;

  // Container-width helpers for LayoutBuilder
  static bool isCompactWidth(double width) => width < compactMax;
  static bool isMediumWidth(double width) =>
      width >= compactMax && width < mediumMax;
  static bool isExpandedWidth(double width) => width >= mediumMax;
  static bool isDesktopWideWidth(double width) => width >= expandedMax;

  // Viewport helpers (preserved for backward compatibility)
  static bool isCompact(BuildContext c) =>
      isCompactWidth(MediaQuery.sizeOf(c).width);
  static bool isMedium(BuildContext c) =>
      isMediumWidth(MediaQuery.sizeOf(c).width);
  static bool isExpanded(BuildContext c) =>
      isExpandedWidth(MediaQuery.sizeOf(c).width);
  static bool isDesktopWide(BuildContext c) =>
      isDesktopWideWidth(MediaQuery.sizeOf(c).width);

  static double pageMargin(BuildContext c) => isCompact(c) ? 16 : 24;
  static int gridColumns(BuildContext c) {
    final w = MediaQuery.sizeOf(c).width;
    return w < compactMax
        ? 2
        : w < mediumMax
        ? 3
        : w < expandedMax
        ? 4
        : 5;
  }
}

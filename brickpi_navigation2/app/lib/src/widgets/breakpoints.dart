import 'package:flutter/widgets.dart';

/// How much room the window gives.
enum WindowClass {
  /// A phone, upright or on its side (shorter side below 600).
  compact,

  /// A tablet, or a small browser window.
  medium,

  /// A large tablet on its side, or a desktop browser.
  expanded,
}

/// The sizes at which the layouts of the app change. Every screen asks here
/// instead of comparing numbers of its own.
///
/// The verdicts are about the whole window ([MediaQuery.sizeOf]), not about
/// the room a single widget happens to get: all parts of a screen then change
/// together when the device is turned.
class WindowLayout {
  const WindowLayout(this.size);

  /// The layout for the window [context] is in. The widget is rebuilt when
  /// the size of the window changes.
  factory WindowLayout.of(BuildContext context) => WindowLayout(MediaQuery.sizeOf(context));

  /// From this shorter side on a window is no longer a phone.
  static const double mediumShortestSide = 600;

  /// From this width on a window that is not a phone is "expanded".
  static const double expandedWidth = 1200;

  /// From this width on two things fit side by side, whatever the height.
  static const double twoPaneWidth = 840;

  /// From this width on two things fit side by side when the window is wider
  /// than high (a phone on its side).
  static const double landscapeTwoPaneWidth = 600;

  /// From this width on the buttons of a title bar have room for their words.
  static const double labelledActionsWidth = 720;

  /// Below this height every pixel counts (a phone on its side): bars get
  /// lower and panels scroll as a whole.
  static const double shortHeight = 480;

  final Size size;

  WindowClass get windowClass {
    if (size.shortestSide < mediumShortestSide) return WindowClass.compact;
    return size.width >= expandedWidth ? WindowClass.expanded : WindowClass.medium;
  }

  bool get compact => windowClass == WindowClass.compact;

  /// Wider than high.
  bool get landscape => size.width > size.height;

  /// See [shortHeight].
  bool get short => size.height < shortHeight;

  /// Whether two things lie side by side: a map and its panel, the state
  /// and the menu of the first screen. Otherwise one is below the other.
  bool get sideBySide => size.width >= twoPaneWidth || (landscape && size.width >= landscapeTwoPaneWidth);

  /// Whether the actions of a title bar are shown with their words.
  bool get labelledActions => size.width >= labelledActionsWidth;

  /// Width of the narrower of two things that lie side by side (the panel
  /// beside a map).
  double get sidePanelWidth => switch (windowClass) {
    WindowClass.compact => (size.width * 0.42).clamp(260.0, 340.0),
    WindowClass.medium => 360,
    WindowClass.expanded => 400,
  };
}

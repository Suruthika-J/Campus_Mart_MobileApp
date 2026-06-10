import 'package:flutter/material.dart';

class ResponsiveUI {
  // Get responsive font size based on screen width
  static double fontSize(BuildContext context, double size) {
    final screenWidth = MediaQuery.of(context).size.width;
    final scale = screenWidth / 375; // Base width (iPhone SE)
    return size * scale.clamp(0.8, 1.2);
  }

  // Get responsive padding
  static EdgeInsets padding(BuildContext context, {
    double horizontal = 16.0,
    double vertical = 16.0,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final scale = screenWidth / 375;
    return EdgeInsets.symmetric(
      horizontal: horizontal * scale.clamp(0.8, 1.2),
      vertical: vertical * scale.clamp(0.8, 1.2),
    );
  }

  // Get responsive size
  static double size(BuildContext context, double baseSize) {
    final screenWidth = MediaQuery.of(context).size.width;
    final scale = screenWidth / 375;
    return baseSize * scale.clamp(0.8, 1.2);
  }

  // Get safe area bottom padding
  static double bottomPadding(BuildContext context) {
    return MediaQuery.of(context).padding.bottom;
  }

  // Get safe area top padding
  static double topPadding(BuildContext context) {
    return MediaQuery.of(context).padding.top;
  }

  // Check if device is tablet
  static bool isTablet(BuildContext context) {
    return MediaQuery.of(context).size.shortestSide >= 600;
  }

  // Get grid column count based on screen width
  static int getGridColumnCount(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    if (screenWidth >= 900) return 4;
    if (screenWidth >= 600) return 3;
    return 2;
  }
}

// Custom theme colors
class AppColors {
  static const Color primary = Colors.blue;
  static const Color secondary = Colors.blueAccent;
  static const Color success = Colors.green;
  static const Color warning = Colors.orange;
  static const Color danger = Colors.red;
  static const Color admin = Colors.deepPurple;

  static Color get lightGrey => Colors.grey.shade200;
  static Color get darkGrey => Colors.grey.shade700;
}

// Custom text styles
class AppTextStyles {
  static TextStyle heading1(BuildContext context) => TextStyle(
    fontSize: ResponsiveUI.fontSize(context, 28),
    fontWeight: FontWeight.bold,
  );

  static TextStyle heading2(BuildContext context) => TextStyle(
    fontSize: ResponsiveUI.fontSize(context, 24),
    fontWeight: FontWeight.bold,
  );

  static TextStyle heading3(BuildContext context) => TextStyle(
    fontSize: ResponsiveUI.fontSize(context, 20),
    fontWeight: FontWeight.bold,
  );

  static TextStyle body(BuildContext context) => TextStyle(
    fontSize: ResponsiveUI.fontSize(context, 16),
  );

  static TextStyle caption(BuildContext context) => TextStyle(
    fontSize: ResponsiveUI.fontSize(context, 14),
    color: Colors.grey.shade600,
  );
}

// Custom spacing
class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
}
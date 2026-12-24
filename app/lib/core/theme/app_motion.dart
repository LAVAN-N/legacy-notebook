import 'package:flutter/material.dart';

/// Single source of truth for motion durations and easing curves across the app.
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration tab = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration emphasized = Duration(milliseconds: 240);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve standardCurve = Curves.easeInOutCubic;

  /// Returns [Duration.zero] when the OS/user requests reduced motion.
  static Duration resolve(BuildContext context, Duration duration) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
  }
}

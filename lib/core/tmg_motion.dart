import 'package:flutter/animation.dart';

abstract final class TmgMotion {
  static const micro = Duration(milliseconds: 100);
  static const small = Duration(milliseconds: 200);
  static const medium = Duration(milliseconds: 300);
  static const large = Duration(milliseconds: 400);
  static const page = Duration(milliseconds: 450);
  static const standard = Cubic(0.2, 0, 0, 1);
  static const enter = Cubic(0.05, 0.7, 0.1, 1);
  static const exit = Cubic(0.3, 0, 0.8, 0.15);
}

import 'package:intl/intl.dart';

/// Small formatting helpers used across ClutterX screens and cards.
abstract final class AppFormatters {
  static String date(DateTime date) => DateFormat.yMMMd().format(date);

  static String itemCount(int count) {
    if (count == 1) return '1 item';
    return '$count items';
  }

  static String bytes(int value) {
    if (value <= 0) return '0 B';
    const double kb = 1024;
    const double mb = kb * 1024;
    const double gb = mb * 1024;
    if (value >= gb) return '${(value / gb).toStringAsFixed(1)} GB';
    if (value >= mb) return '${(value / mb).toStringAsFixed(1)} MB';
    if (value >= kb) return '${(value / kb).toStringAsFixed(1)} KB';
    return '$value B';
  }
}

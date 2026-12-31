import 'package:intl/intl.dart';

/// Small formatting helpers used across ClutterX screens and cards.
abstract final class AppFormatters {
  static String date(DateTime date) => DateFormat.yMMMd().format(date);

  static String itemCount(int count) {
    if (count == 1) return '1 item';
    return '$count items';
  }
}

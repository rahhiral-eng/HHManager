import 'package:intl/intl.dart';

class Fmt {
  static final NumberFormat _money = NumberFormat('#,##0.##', 'en_IN');

  static String money(num value) => '\u20B9${_money.format(value)}';

  /// PDF-safe money (built-in PDF fonts don't include the rupee glyph).
  static String moneyRs(num value) => 'Rs. ${_money.format(value)}';

  static String date(DateTime d) => DateFormat('dd MMM yyyy').format(d);

  static String monthKey(DateTime d) => DateFormat('yyyy-MM').format(d);

  static String monthLabel(String monthKey) {
    final parts = monthKey.split('-');
    final d = DateTime(int.parse(parts[0]), int.parse(parts[1]));
    return DateFormat('MMMM yyyy').format(d);
  }

  /// Trim trailing .0 from meter readings.
  static String reading(num value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toString();
  }
}

/// Accept decimal input and correctly grouped rupee values. A malformed
/// number must never turn into a free charge or a zero rate.
abstract final class BillNumbers {
  static final _decimal = RegExp(
    r'^(?:(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+|[0-9]{1,2}(?:,[0-9]{2})+,[0-9]{3})(?:\.[0-9]*)?|\.[0-9]+)$',
  );

  static double? parse(String text) {
    final value = text
        .trim()
        .replaceAll('٫', '.')
        .replaceAll('٬', ',')
        .replaceAllMapped(
            RegExp('[۰-۹٠-٩]'), (m) => (m[0]!.codeUnitAt(0) % 16).toString());
    if (!_decimal.hasMatch(value)) return null;
    final number = double.tryParse(value.replaceAll(',', ''));
    return number != null && number.isFinite ? number : null;
  }

  static String format(double value) {
    if (value == 0) return '0';
    final parts = value.toString().split('e');
    if (parts.length == 1) return parts.first.replaceFirst(RegExp(r'\.0$'), '');
    final digits = parts.first.replaceAll('.', '');
    final point = int.parse(parts.last) + 1;
    if (point <= 0) return '0.${'0' * -point}$digits';
    if (point >= digits.length) return digits.padRight(point, '0');
    return '${digits.substring(0, point)}.${digits.substring(point)}';
  }
}

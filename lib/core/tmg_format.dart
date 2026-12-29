/// Single source for number display. Do not use toStringAsFixed in UI.
abstract final class TmgFormat {
  static String _group(String intPart) {
    final neg = intPart.startsWith('-');
    var s = neg ? intPart.substring(1) : intPart;
    final buf = StringBuffer();
    while (s.length > 3) {
      buf.write(',${s.substring(s.length - 3)}');
      s = s.substring(0, s.length - 3);
    }
    return '${neg ? '-' : ''}$s$buf';
  }

  static String number(num v, {int decimals = 0}) {
    final parts = v.toStringAsFixed(decimals).split('.');
    return decimals == 0 ? _group(parts[0]) : '${_group(parts[0])}.${parts[1]}';
  }

  static String money(num v, String currency) =>
      '$currency ${number(v, decimals: 2)}';

  static String compact(num v) {
    final a = v.abs();
    if (a >= 1e9) return '${(v / 1e9).toStringAsFixed(1)}B';
    if (a >= 1e6) return '${(v / 1e6).toStringAsFixed(1)}M';
    if (a >= 1e3) return '${(v / 1e3).toStringAsFixed(1)}K';
    return number(v);
  }

  static String percent(num v) => '${v.toStringAsFixed(1)}%';
}

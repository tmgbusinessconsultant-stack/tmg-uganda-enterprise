import 'package:bidi/bidi.dart' as bidi;
import 'package:pdf/widgets.dart' as pw;

/// pdf package: no Arabic shaping, no bidi.
/// Shape to presentation forms, then reorder to visual order.
/// Apply ONLY to PDF text, never to stored/searchable text.
class TmgPdfShaper {
  // isolated, final, initial, medial (0 = form does not exist)
  static const Map<int, List<int>> _forms = {
    0x621: [0xFE80, 0, 0, 0],
    0x622: [0xFE81, 0xFE82, 0, 0],
    0x623: [0xFE83, 0xFE84, 0, 0],
    0x624: [0xFE85, 0xFE86, 0, 0],
    0x625: [0xFE87, 0xFE88, 0, 0],
    0x626: [0xFE89, 0xFE8A, 0xFE8B, 0xFE8C],
    0x627: [0xFE8D, 0xFE8E, 0, 0],
    0x628: [0xFE8F, 0xFE90, 0xFE91, 0xFE92],
    0x629: [0xFE93, 0xFE94, 0, 0],
    0x62A: [0xFE95, 0xFE96, 0xFE97, 0xFE98],
    0x62B: [0xFE99, 0xFE9A, 0xFE9B, 0xFE9C],
    0x62C: [0xFE9D, 0xFE9E, 0xFE9F, 0xFEA0],
    0x62D: [0xFEA1, 0xFEA2, 0xFEA3, 0xFEA4],
    0x62E: [0xFEA5, 0xFEA6, 0xFEA7, 0xFEA8],
    0x62F: [0xFEA9, 0xFEAA, 0, 0],
    0x630: [0xFEAB, 0xFEAC, 0, 0],
    0x631: [0xFEAD, 0xFEAE, 0, 0],
    0x632: [0xFEAF, 0xFEB0, 0, 0],
    0x633: [0xFEB1, 0xFEB2, 0xFEB3, 0xFEB4],
    0x634: [0xFEB5, 0xFEB6, 0xFEB7, 0xFEB8],
    0x635: [0xFEB9, 0xFEBA, 0xFEBB, 0xFEBC],
    0x636: [0xFEBD, 0xFEBE, 0xFEBF, 0xFEC0],
    0x637: [0xFEC1, 0xFEC2, 0xFEC3, 0xFEC4],
    0x638: [0xFEC5, 0xFEC6, 0xFEC7, 0xFEC8],
    0x639: [0xFEC9, 0xFECA, 0xFECB, 0xFECC],
    0x63A: [0xFECD, 0xFECE, 0xFECF, 0xFED0],
    0x641: [0xFED1, 0xFED2, 0xFED3, 0xFED4],
    0x642: [0xFED5, 0xFED6, 0xFED7, 0xFED8],
    0x643: [0xFED9, 0xFEDA, 0xFEDB, 0xFEDC],
    0x644: [0xFEDD, 0xFEDE, 0xFEDF, 0xFEE0],
    0x645: [0xFEE1, 0xFEE2, 0xFEE3, 0xFEE4],
    0x646: [0xFEE5, 0xFEE6, 0xFEE7, 0xFEE8],
    0x647: [0xFEE9, 0xFEEA, 0xFEEB, 0xFEEC],
    0x648: [0xFEED, 0xFEEE, 0, 0],
    0x649: [0xFEEF, 0xFEF0, 0, 0],
    0x64A: [0xFEF1, 0xFEF2, 0xFEF3, 0xFEF4],
  };
  static const Map<int, List<int>> _lamAlef = {
    0x622: [0xFEF5, 0xFEF6],
    0x623: [0xFEF7, 0xFEF8],
    0x625: [0xFEF9, 0xFEFA],
    0x627: [0xFEFB, 0xFEFC],
  };

  static bool _joinsForward(int c) =>
      _forms.containsKey(c) && _forms[c]![2] != 0;
  static bool _joinsBackward(int c) => _forms.containsKey(c) && c != 0x621;

  static String shape(String input) {
    if (!input.runes.any((c) => c >= 0x600 && c <= 0x6FF)) return input;
    final chars = input.runes.toList();
    final out = <int>[];
    for (var i = 0; i < chars.length; i++) {
      final c = chars[i];
      // Lam-Alef ligature
      if (c == 0x644 &&
          i + 1 < chars.length &&
          _lamAlef.containsKey(chars[i + 1])) {
        final prevJoins = i > 0 && _joinsForward(chars[i - 1]);
        out.add(_lamAlef[chars[i + 1]]![prevJoins ? 1 : 0]);
        i++;
        continue;
      }
      final forms = _forms[c];
      if (forms == null) {
        out.add(c);
        continue;
      }
      final prevJoins = i > 0 && _joinsForward(chars[i - 1]);
      final nextJoins = i + 1 < chars.length && _joinsBackward(chars[i + 1]);
      final form = prevJoins && nextJoins && forms[3] != 0
          ? forms[3]
          : prevJoins && forms[1] != 0
          ? forms[1]
          : nextJoins && forms[2] != 0
          ? forms[2]
          : forms[0];
      out.add(form);
    }
    return String.fromCharCodes(
      bidi.logicalToVisual(String.fromCharCodes(out)),
    );
  }
}

/// Drop-in pw.Text that shapes Arabic. Use everywhere in PDF code.
class TmgText extends pw.Text {
  TmgText(
    String text, {
    super.style,
    super.textAlign,
    super.textDirection,
    super.softWrap,
    super.tightBounds,
    super.textScaleFactor,
    super.maxLines,
    super.overflow,
  }) : super(
         TmgPdfShaper.shape(text),
       );
}

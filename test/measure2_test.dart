import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/mushaf.dart';

void main() {
  testWidgets('line width distribution', (tester) async {
    PageData.debugLoad(jsonDecode(File('assets/mushaf.json').readAsStringSync()) as Map);
    final l = FontLoader('AmiriQuran')..addFont(Future.value(ByteData.view(File('assets/fonts/AmiriQuran-Regular.ttf').readAsBytesSync().buffer)));
    await l.load();
    const base = 10.0;
    final ratios = <double>[];
    for (var p = 1; p <= 604; p++) {
      for (final line in PageData.linesOf(p)) {
        var w = 0.0;
        for (final seg in (line as List)) {
          final t = seg[0] as String;
          if (t == 'W') {
            for (final word in (seg[1] as String).split(' ')) {
              final tp = TextPainter(text: TextSpan(text: word, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: base, height: 1.45)), textDirection: TextDirection.rtl)..layout();
              w += tp.width + base * .22;
              tp.dispose();
            }
          } else if (t == 'E') {
            w += base * .95 * 1.25 + base * .22;
          }
        }
        if (w > 0) ratios.add(w / base); // العرض اللازم لكل وحدة fs
      }
    }
    ratios.sort();
    double q(double f) => ratios[(ratios.length * f).clamp(0, ratios.length - 1).toInt()];
    // ignore: avoid_print
    print('n=${ratios.length} min=${ratios.first.toStringAsFixed(1)} p50=${q(.5).toStringAsFixed(1)} p75=${q(.75).toStringAsFixed(1)} p90=${q(.9).toStringAsFixed(1)} p95=${q(.95).toStringAsFixed(1)} p99=${q(.99).toStringAsFixed(1)} max=${ratios.last.toStringAsFixed(1)}');
  });
}

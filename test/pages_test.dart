import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/mushaf.dart';

void main() {
  setUpAll(() {
    PageData.debugLoad(jsonDecode(File('assets/mushaf.json').readAsStringSync()) as Map);
  });

  test('page boundaries match the printed mushaf', () {
    expect(PageData.count, 604);
    expect(PageData.pageOf(1, 1), 1);
    expect(PageData.pageOf(2, 1), 2);
    expect(PageData.pageOf(3, 1), 50);
    expect(PageData.pageOf(18, 1), 293);
    expect(PageData.pageOf(36, 1), 440);
    expect(PageData.pageOf(114, 1), 604);
    expect(PageData.juzOf(1), 1);
    expect(PageData.juzOf(604), 30);
    expect(PageData.ayahsOf(1, const []).length, 7);
    expect(PageData.ayahsOf(604, const []).length, 15);
  });

  test('every ayah of the Quran appears on exactly one page, in order', () {
    final seen = <int>[];
    for (var p = 1; p <= 604; p++) {
      for (final (s, a) in PageData.ayahsOf(p, const [])) {
        seen.add(s * 1000 + a);
      }
    }
    expect(seen.length, 6236, reason: 'the Quran has 6236 ayat');
    expect(seen.toSet().length, 6236, reason: 'no ayah may repeat across pages');
    var lastS = 0, lastA = 0;
    for (final k in seen) {
      final s = k ~/ 1000, a = k % 1000;
      final ok = s > lastS || (s == lastS && a == lastA + 1);
      expect(ok, isTrue, reason: 'ayah order broken at $s:$a');
      lastS = s;
      lastA = a;
    }
  });

  test('every page fills its printed lines and holds no foreign ayah', () {
    for (var p = 1; p <= 604; p++) {
      final lines = PageData.linesOf(p);
      expect(lines.length, 15, reason: 'page $p must have 15 printed lines');
      final ayahs = PageData.ayahsOf(p, const []);
      expect(ayahs, isNotEmpty, reason: 'page $p is empty');
      // كل آية على الصفحة يجب أن تكون صفحتها هي هذه الصفحة
      for (final (s, a) in ayahs) {
        expect(PageData.pageOf(s, a), p, reason: 'page $p carries $s:$a from page ${PageData.pageOf(s, a)}');
      }
    }
  });
}

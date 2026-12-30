// يرسم صفحات من المصحف إلى صور PNG حتى تُقارن بصريا بالمصحف المطبوع.
// flutter test test/mushaf_render_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/mushaf.dart';
import 'package:quran_app/mushaf_theme.dart';

const pages = [3, 500, 604];

Future<void> loadFont(String family, String path) async {
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(File(path).readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  setUpAll(() async {
    PageData.debugLoad(jsonDecode(File('assets/mushaf.json').readAsStringSync()) as Map);
    await loadFont('AmiriQuran', 'assets/fonts/AmiriQuran-Regular.ttf');
    await loadFont('Amiri', 'assets/fonts/Amiri-Regular.ttf');
  });

  testWidgets('render mushaf pages to png', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    for (final p in pages) {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: MushafPageFace(page: p, theme: MushafTheme.byId('gold')),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 50));
      final bound = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final img = await bound.toImage(pixelRatio: 2.0);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        final out = Directory('/tmp/pages_out')..createSync(recursive: true);
        File('${out.path}/page_$p.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        img.dispose();
      });
    }
    expect(Directory('/tmp/pages_out').listSync().length, pages.length);
  });
}

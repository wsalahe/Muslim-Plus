import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_app/main.dart';
import 'package:quran_app/prayer.dart';
import 'package:quran_app/tasbih_garden.dart';

void main() {
  setUpAll(() async {
    final b = File('assets/fonts/Amiri-Regular.ttf').readAsBytesSync();
    await ui.loadFontFromList(b, fontFamily: 'Amiri');
    await ui.loadFontFromList(b, fontFamily: 'Roboto');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'tz_lifetime': 900});
    Store.prefs = await SharedPreferences.getInstance();
  });

  testWidgets('tap counts and plays the drop sound call', (tester) async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('mp/native'), (c) async {
      calls.add(c.method);
      return true;
    });
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(true), home: const TasbihPage()));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(TasbihGarden), findsOneWidget);
    await tester.tap(find.text('٠'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('١'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('٢'), findsOneWidget);
    expect(calls.where((m) => m == 'tasbihDrop').length, 2);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('garden never paints above its box (cannot cover the total)', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: TasbihGarden(lifetime: 900, debugDrops: [0.3])))));
    await tester.pump(const Duration(seconds: 1));
    expect(find.descendant(of: find.byType(TasbihGarden), matching: find.byType(ClipRect)), findsWidgets);
  });
}

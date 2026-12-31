import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/build_info.dart';

/// يمنع تكرار العطل الذي أخفى التحديثات: رقم البناء داخل التطبيق لازم يطابق pubspec.
void main() {
  test('kAppBuild and kAppVersion match pubspec', () {
    final pub = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*([0-9][^\s+]*)\+(\d+)', multiLine: true).firstMatch(pub);
    expect(m, isNotNull, reason: 'pubspec version must be x.y.z+N');
    expect(kAppVersion, m!.group(1));
    expect(kAppBuild, int.parse(m.group(2)!));
  });
}

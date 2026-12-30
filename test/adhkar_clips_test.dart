import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every adhkar clip in the manifest has its raw sound file', () {
    final clips = jsonDecode(File('assets/adhkar_clips.json').readAsStringSync()) as List;
    expect(clips.length, 12, reason: 'twelve recorded adhkar');
    for (final c in clips) {
      final raw = (c as Map)['raw'] as String;
      final text = c['text'] as String;
      expect(raw.isNotEmpty, isTrue, reason: 'clip "$text" has no sound');
      final f = File('android/app/src/main/res/raw/$raw.mp3');
      expect(f.existsSync(), isTrue, reason: 'missing $raw.mp3 for "$text"');
      expect(f.lengthSync(), greaterThan(5000), reason: '$raw.mp3 looks empty');
    }
  });
}

import 'package:flutter/services.dart';

/// إشعارات الأذكار كل نصف ساعة: الواجهة إلى منبّه النظام في التطبيق
/// (AlarmManager + قناة إشعار لكل مقطع صوتي) فيعمل والتطبيق مغلق وبعد إعادة التشغيل.
class AdhkarNotify {
  static const _ch = MethodChannel('mp/native');

  static Future<Map> state() async {
    try {
      final r = await _ch.invokeMethod('adhkarState');
      return Map<String, dynamic>.from(r as Map);
    } catch (_) {
      return {'on': false, 'clips': 0, 'notif': true, 'exact': true, 'next': 0};
    }
  }

  /// يشغّل/يوقف الإشعارات ويعيد وقت الإشعار القادم (0 عند الإيقاف).
  static Future<int> enable(bool on) async {
    try {
      final r = await _ch.invokeMethod('adhkarEnable', {'on': on});
      return (r as int?) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// يطلق ذكرا الآن (للتجربة) ويعيد 'ok' أو سبب الفشل.
  static Future<String> fireNow() async {
    try {
      return (await _ch.invokeMethod('adhkarFireNow') as String?) ?? 'ok';
    } catch (e) {
      return 'err';
    }
  }

  static Future<bool> takeLaunch() async {
    try {
      return (await _ch.invokeMethod('adhkarTakeLaunch') as bool?) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openSettings(String kind) async {
    try {
      await _ch.invokeMethod('openSettings', {'kind': kind});
    } catch (_) {}
  }
}

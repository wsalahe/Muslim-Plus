import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const gold = Color(0xFFD4AF37);
const teal = Color(0xFF0C5C5E);
const mint = Color(0xFF13A78F);
const goal = 3000000000;

const kinds = <String>[
  'أستغفر الله',
  'أستغفر الله العظيم',
  'أستغفر الله العظيم وأتوب إليه',
  'أستغفر الله العظيم الذي لا إله إلا هو الحي القيوم وأتوب إليه',
  'أستغفر الله الذي لا إله إلا هو وأتوب إليه',
  'أستغفر الله العظيم من كل ذنب وأتوب إليه',
  'رب اغفر لي وتب علي إنك أنت التواب الرحيم',
  'رب اغفر لي وارحمني وأنت خير الراحمين',
  'اللهم اغفر لي ذنبي كله دقه وجله وأوله وآخره وعلانيته وسره',
  'اللهم اغفر لي ولوالدي وللمؤمنين والمؤمنات',
  'أستغفر الله من كل ذنب أذنبته عمداً أو خطأً سراً أو علانية',
  'اللهم إنك عفو تحب العفو فاعف عني',
  'لا إله إلا أنت سبحانك إني كنت من الظالمين',
  'ربنا اغفر لنا ذنوبنا وإسرافنا في أمرنا',
  'سيد الاستغفار: اللهم أنت ربي لا إله إلا أنت خلقتني وأنا عبدك وأنا على عهدك ووعدك ما استطعت، أعوذ بك من شر ما صنعت، أبوء لك بنعمتك علي وأبوء بذنبي فاغفر لي فإنه لا يغفر الذنوب إلا أنت',
];

String ad(int n) => n.toString().split('').map((d) => String.fromCharCode(0x660 + int.parse(d))).join();
String adg(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('٬');
    b.write(String.fromCharCode(0x660 + int.parse(s[i])));
  }
  return b.toString();
}

String todayKey() => DateTime.now().toIso8601String().substring(0, 10);

final plugin = FlutterLocalNotificationsPlugin();
late SharedPreferences prefs;

Future<void> initNotif() async {
  tzdata.initializeTimeZones();
  try {
    tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
  } catch (_) {}
  await plugin.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
}

Future<bool> scheduleHourly() async {
  final a = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  for (var h = 0; h < 24; h++) {
    await plugin.cancel(100 + h);
  }
  if (!(prefs.getBool('notif') ?? true)) return false;
  await a?.requestNotificationsPermission();
  final hours = (prefs.getStringList('hours') ?? [for (var h = 7; h <= 23; h++) '$h']).map(int.parse);
  bool exact = false;
  try {
    exact = await a?.canScheduleExactNotifications() ?? false;
  } catch (_) {}
  final now = tz.TZDateTime.now(tz.local);
  for (final h in hours) {
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day, h);
    if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
    await plugin.zonedSchedule(
      100 + h,
      'سبحة',
      'حان وقت الاستغفار: أستغفر الله العظيم وأتوب إليه',
      t,
      const NotificationDetails(
        android: AndroidNotificationDetails('sibha_istighfar_v1', 'تذكير الاستغفار كل ساعة',
            channelDescription: 'صوت الاستغفار كل ساعة',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('istighfar'),
            audioAttributesUsage: AudioAttributesUsage.notification),
      ),
      androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
  return exact;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  try {
    await initNotif();
    await scheduleHourly();
  } catch (_) {}
  runApp(const SibhaApp());
}

class SibhaApp extends StatelessWidget {
  const SibhaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'سبحة',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(seedColor: teal, brightness: Brightness.dark),
          fontFamily: 'Amiri',
        ),
        home: const SibhaPage(),
      );
}

class SibhaPage extends StatefulWidget {
  const SibhaPage({super.key});
  @override
  State<SibhaPage> createState() => _SibhaPageState();
}

class _SibhaPageState extends State<SibhaPage> {
  int kind = 0, target = 100, round = 0, lifetime = 0, today = 0;
  List<int> perKind = List.filled(kinds.length, 0);
  Map<String, dynamic> days = {};
  bool pulse = false;

  @override
  void initState() {
    super.initState();
    final p = prefs;
    kind = (p.getInt('kind') ?? 0).clamp(0, kinds.length - 1);
    target = p.getInt('target') ?? 100;
    round = p.getInt('round') ?? 0;
    lifetime = p.getInt('lifetime') ?? 0;
    try {
      days = jsonDecode(p.getString('days') ?? '{}') as Map<String, dynamic>;
      final pk = (jsonDecode(p.getString('perkind') ?? '[]') as List).cast<int>();
      for (var i = 0; i < pk.length && i < perKind.length; i++) {
        perKind[i] = pk[i];
      }
    } catch (_) {}
    today = (days[todayKey()] as int?) ?? 0;
  }

  void save() {
    days[todayKey()] = today;
    prefs.setInt('kind', kind);
    prefs.setInt('target', target);
    prefs.setInt('round', round);
    prefs.setInt('lifetime', lifetime);
    prefs.setString('days', jsonEncode(days));
    prefs.setString('perkind', jsonEncode(perKind));
  }

  void tap() {
    setState(() {
      today = (days[todayKey()] as int?) ?? 0;
      lifetime++;
      today++;
      round++;
      perKind[kind]++;
      pulse = !pulse;
    });
    if (target > 0 && round >= target) {
      HapticFeedback.heavyImpact();
      setState(() => round = 0);
    } else {
      HapticFeedback.lightImpact();
    }
    save();
  }

  @override
  Widget build(BuildContext context) {
    final roundProg = target == 0 ? 1.0 : round / target;
    final goalProg = (lifetime / goal).clamp(0.0, 1.0);
    return Scaffold(
      body: Stack(fit: StackFit.expand, children: [
        ForestBg(lifetime: lifetime),
        Container(color: const Color(0x55061A20)),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                const Text('سبحة', style: TextStyle(fontSize: 30, color: gold, fontWeight: FontWeight.bold)),
                const Spacer(),
                IconButton(icon: const Icon(Icons.menu_book, color: gold), tooltip: 'السجل', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LogPage(days: days, perKind: perKind, lifetime: lifetime)))),
                IconButton(icon: const Icon(Icons.notifications_active, color: gold), tooltip: 'التذكير', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotifPage()))),
                PopupMenuButton<int>(
                  icon: const Icon(Icons.more_vert, color: gold),
                  onSelected: (v) async {
                    if (v == 1) {
                      setState(() => round = 0);
                      save();
                    }
                  },
                  itemBuilder: (_) => const [PopupMenuItem(value: 1, child: Text('تصفير الدورة الحالية'))],
                ),
              ]),
            ),
            SizedBox(
              height: 52,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: kinds.length,
                itemBuilder: (c, i) {
                  final label = kinds[i].length > 22 ? '${kinds[i].substring(0, 20)}…' : kinds[i];
                  return Padding(
                    padding: const EdgeInsets.only(left: 6, top: 6, bottom: 6),
                    child: ChoiceChip(
                      label: Text(label, style: const TextStyle(fontSize: 15)),
                      selected: i == kind,
                      selectedColor: gold.withValues(alpha: .35),
                      onSelected: (_) {
                        setState(() {
                          kind = i;
                          round = 0;
                        });
                        save();
                      },
                    ),
                  );
                },
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final t in const [33, 100, 1000, 0])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(t == 0 ? 'مفتوح' : ad(t)),
                    selected: t == target,
                    selectedColor: gold.withValues(alpha: .35),
                    onSelected: (_) {
                      setState(() {
                        target = t;
                        round = 0;
                      });
                      save();
                    },
                  ),
                ),
            ]),
            Expanded(
              child: SingleChildScrollView(
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                    child: Text(kinds[kind], textAlign: TextAlign.center, style: TextStyle(fontSize: kinds[kind].length > 60 ? 18 : 26, color: Colors.white, height: 1.5, fontWeight: FontWeight.bold)),
                  ),
                  GestureDetector(
                    onTap: tap,
                    child: SizedBox(
                      width: 280,
                      height: 280,
                      child: CustomPaint(
                        painter: RingsPainter(goalProg, roundProg),
                        child: Center(
                          child: AnimatedScale(
                            scale: pulse ? 1.05 : 1.0,
                            duration: const Duration(milliseconds: 90),
                            child: SizedBox(
                              width: 210,
                              height: 210,
                              child: CustomPaint(
                                painter: WellPainter(roundProg),
                                child: Align(
                                  alignment: const Alignment(0, 0.55),
                                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                                    Text(ad(round), style: const TextStyle(fontSize: 44, color: Colors.white, fontWeight: FontWeight.bold, shadows: [Shadow(color: Colors.black87, blurRadius: 6)])),
                                    Text(target == 0 ? 'دورة مفتوحة' : 'من ${ad(target)}', style: const TextStyle(fontSize: 14, color: Colors.white, shadows: [Shadow(color: Colors.black87, blurRadius: 4)])),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: double.infinity, height: 70, child: CustomPaint(painter: StreamsPainter(growthOf(lifetime), lifetime > 0, roundProg))),
                  Text('اليوم: ${adg(today)}', style: const TextStyle(fontSize: 22, color: gold, fontWeight: FontWeight.bold)),
                  Text('الأرض: ${stageOf(growthOf(lifetime))}', style: const TextStyle(fontSize: 14, color: Colors.white70)),
                  Text('الإجمالي: ${adg(lifetime)} من ${adg(goal)}', style: const TextStyle(fontSize: 16, color: Colors.white)),
                  Text('(${(lifetime * 100 / goal).toStringAsFixed(lifetime * 100 / goal < 0.01 ? 6 : 3).split('').map((c) => c == '.' ? '٫' : String.fromCharCode(0x660 + int.parse(c))).join()}٪)', style: const TextStyle(fontSize: 14, color: Colors.white60)),
                ]),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// الحلقة الخارجية الرفيعة: التقدم نحو ٣ مليار. الحلقة الأكبر: الدورة الحالية.
class RingsPainter extends CustomPainter {
  final double goalProg, roundProg;
  RingsPainter(this.goalProg, this.roundProg);
  @override
  void paint(Canvas c, Size s) {
    final ctr = s.center(Offset.zero);
    final r1 = s.width / 2 - 6;
    final r2 = s.width / 2 - 24;
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white12;
    c.drawCircle(ctr, r1, bg..strokeWidth = 5);
    c.drawCircle(ctr, r2, bg..strokeWidth = 14);
    final g = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5
      ..color = const Color(0xFFFFE08A);
    final sweepG = math.max(goalProg * 2 * math.pi, 0.04);
    c.drawArc(Rect.fromCircle(center: ctr, radius: r1), -math.pi / 2, sweepG, false, g);
    final r = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 14
      ..color = gold;
    if (roundProg > 0) c.drawArc(Rect.fromCircle(center: ctr, radius: r2), -math.pi / 2, roundProg.clamp(0.0, 1.0) * 2 * math.pi, false, r);
    // خرزات صغيرة على الحلقة الكبيرة
    final dot = Paint()..color = Colors.white24;
    for (var i = 0; i < 40; i++) {
      final a = i * 2 * math.pi / 40;
      c.drawCircle(ctr + Offset(math.cos(a), math.sin(a)) * (r2 - 14), 2, dot);
    }
  }

  @override
  bool shouldRepaint(RingsPainter o) => o.goalProg != goalProg || o.roundProg != roundProg;
}

class LogPage extends StatelessWidget {
  final Map<String, dynamic> days;
  final List<int> perKind;
  final int lifetime;
  const LogPage({super.key, required this.days, required this.perKind, required this.lifetime});
  @override
  Widget build(BuildContext context) {
    final keys = days.keys.toList()..sort((a, b) => b.compareTo(a));
    int week = 0;
    final now = DateTime.now();
    for (var i = 0; i < 7; i++) {
      final k = now.subtract(Duration(days: i)).toIso8601String().substring(0, 10);
      week += (days[k] as int?) ?? 0;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('سجل الاستغفار')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Card(child: ListTile(title: const Text('الإجمالي'), trailing: Text(adg(lifetime), style: const TextStyle(fontSize: 20, color: gold)))),
        Card(child: ListTile(title: const Text('آخر ٧ أيام'), trailing: Text(adg(week), style: const TextStyle(fontSize: 20, color: gold)))),
        const Padding(padding: EdgeInsets.all(8), child: Text('حسب النوع', style: TextStyle(fontSize: 20, color: gold))),
        for (var i = 0; i < kinds.length; i++)
          if (perKind[i] > 0) ListTile(dense: true, title: Text(kinds[i], maxLines: 2, overflow: TextOverflow.ellipsis), trailing: Text(adg(perKind[i]))),
        const Padding(padding: EdgeInsets.all(8), child: Text('كل يوم', style: TextStyle(fontSize: 20, color: gold))),
        if (keys.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لا يوجد سجل بعد')),
        for (final k in keys) ListTile(dense: true, title: Text(k.split('-').reversed.map((x) => ad(int.parse(x))).join('/')), trailing: Text(adg(days[k] as int))),
      ]),
    );
  }
}

class NotifPage extends StatefulWidget {
  const NotifPage({super.key});
  @override
  State<NotifPage> createState() => _NotifPageState();
}

class _NotifPageState extends State<NotifPage> {
  bool on = true;
  Set<int> hours = {};
  String note = '';

  @override
  void initState() {
    super.initState();
    on = prefs.getBool('notif') ?? true;
    hours = (prefs.getStringList('hours') ?? [for (var h = 7; h <= 23; h++) '$h']).map(int.parse).toSet();
  }

  Future<void> apply() async {
    await prefs.setBool('notif', on);
    await prefs.setStringList('hours', hours.map((e) => '$e').toList());
    bool exact = false;
    try {
      exact = await scheduleHourly();
    } catch (_) {}
    setState(() => note = on ? (exact ? 'تم الجدولة بدقة.' : 'تم الجدولة. قد يتأخر الإشعار دقائق ما لم تسمح بالمنبّهات الدقيقة.') : 'التذكير متوقف.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تذكير الاستغفار')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        SwitchListTile(title: const Text('تذكير بالصوت كل ساعة'), value: on, onChanged: (v) {
          on = v;
          apply();
        }),
        const Padding(padding: EdgeInsets.all(8), child: Text('الساعات التي يصلك فيها التذكير', style: TextStyle(fontSize: 18, color: gold))),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var h = 0; h < 24; h++)
            FilterChip(
              label: Text('${ad(h)}:٠٠'),
              selected: hours.contains(h),
              selectedColor: gold.withValues(alpha: .35),
              onSelected: (s) {
                setState(() => s ? hours.add(h) : hours.remove(h));
                apply();
              },
            ),
        ]),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          icon: const Icon(Icons.alarm_on),
          label: const Text('السماح بالمنبّهات الدقيقة'),
          onPressed: () async {
            final a = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
            await a?.requestExactAlarmsPermission();
            await apply();
          },
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.volume_up),
          label: const Text('تجربة الإشعار الآن'),
          onPressed: () async {
            final a = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
            await a?.requestNotificationsPermission();
            await plugin.show(
              99,
              'سبحة',
              'تجربة صوت الاستغفار',
              const NotificationDetails(
                android: AndroidNotificationDetails('sibha_istighfar_v1', 'تذكير الاستغفار كل ساعة',
                    importance: Importance.max, priority: Priority.high, playSound: true, sound: RawResourceAndroidNotificationSound('istighfar'), audioAttributesUsage: AudioAttributesUsage.notification),
              ),
            );
          },
        ),
        Padding(padding: const EdgeInsets.all(8), child: Text(note)),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('لو الصوت لا يصل: اسمح للتطبيق بالإشعارات و«التنبيهات والتذكيرات»، وأوقف توفير البطارية للتطبيق، وتأكد أن الهاتف ليس صامتاً.', style: TextStyle(color: Colors.white70, height: 1.5)),
        ),
      ]),
    );
  }
}


/// ٠..١ حسب العدد الكلي (لوغاريتمي حتى ٣ مليار) فتتغير الخلفية تدريجياً من صحراء إلى غابة مثمرة.
double growthOf(int n) => (math.log(1 + n) / math.log(1 + goal)).clamp(0.0, 1.0);

String stageOf(double f) => f < 0.25 ? 'صحراء' : f < 0.5 ? 'أرض تخضرّ' : f < 0.75 ? 'واحة' : 'غابة مثمرة';

class ForestBg extends StatelessWidget {
  final int lifetime;
  const ForestBg({super.key, required this.lifetime});
  @override
  Widget build(BuildContext context) {
    final f = growthOf(lifetime);
    final dawn = (f / 0.5).clamp(0.0, 1.0);
    final garden = ((f - 0.35) / 0.5).clamp(0.0, 1.0);
    return Stack(fit: StackFit.expand, children: [
      Image.asset('assets/bg_desert.png', fit: BoxFit.cover),
      AnimatedOpacity(opacity: dawn, duration: const Duration(seconds: 1), child: Image.asset('assets/bg_dawn.png', fit: BoxFit.cover)),
      AnimatedOpacity(opacity: garden, duration: const Duration(seconds: 1), child: Image.asset('assets/bg_garden.png', fit: BoxFit.cover)),
      CustomPaint(painter: TreesPainter(f)),
    ]);
  }
}

class TreesPainter extends CustomPainter {
  final double f;
  TreesPainter(this.f);
  @override
  void paint(Canvas c, Size s) {
    // أشجار مسطحة بأسلوب ستايل ٤، كل شجرة تظهر وتكبر عند عتبة معينة
    const n = 16;
    final rnd = math.Random(7);
    final ground = s.height * 0.78;
    for (var i = 0; i < n; i++) {
      final x = (0.04 + 0.92 * ((i * 0.618) % 1.0)) * s.width;
      final y = ground + rnd.nextDouble() * s.height * 0.2;
      final start = 0.30 + 0.60 * i / n;
      final g = ((f - start) / 0.12).clamp(0.0, 1.0);
      if (g <= 0) continue;
      final h = (50 + rnd.nextDouble() * 40) * g * (0.7 + (y - ground) / s.height * 2);
      final trunk = Paint()..color = const Color(0xFF7A4B2A);
      c.drawRect(Rect.fromLTWH(x - h * 0.06, y - h, h * 0.12, h), trunk);
      final crown = Paint()..color = Color.lerp(const Color(0xFF6BAA55), const Color(0xFF3F8F4A), (i % 4) / 3)!;
      c.drawCircle(Offset(x, y - h), h * 0.42, crown);
      c.drawCircle(Offset(x - h * 0.25, y - h * 0.8), h * 0.28, crown);
      c.drawCircle(Offset(x + h * 0.25, y - h * 0.8), h * 0.28, crown);
      if (f > 0.7 && g >= 1) {
        final fruit = Paint()..color = const Color(0xFFE85D4A);
        for (var k = 0; k < 4; k++) {
          c.drawCircle(Offset(x + (k - 1.5) * h * 0.16, y - h * (0.95 + (k % 2) * 0.12)), h * 0.05, fruit);
        }
      }
    }
  }

  @override
  bool shouldRepaint(TreesPainter o) => o.f != f;
}


/// بئر حجري مرسوم: يرتفع الماء داخله مع تقدم الدورة.
class WellPainter extends CustomPainter {
  final double prog;
  WellPainter(this.prog);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final body = Rect.fromLTWH(w * 0.12, h * 0.38, w * 0.76, h * 0.52);
    final stone = Paint()..color = const Color(0xFF9A8F80);
    final dark = Paint()..color = const Color(0xFF6E655A);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(10)), stone);
    // صفوف الحجارة
    final line = Paint()
      ..color = const Color(0xFF6E655A)
      ..strokeWidth = 2;
    for (var r = 1; r < 4; r++) {
      final y = body.top + body.height * r / 4;
      c.drawLine(Offset(body.left, y), Offset(body.right, y), line);
      for (var k = 0; k < 4; k++) {
        final x = body.left + body.width * (k + (r.isEven ? 0.5 : 0.0)) / 4;
        if (x > body.left && x < body.right) c.drawLine(Offset(x, y - body.height / 4), Offset(x, y), line);
      }
    }
    // فوهة البئر
    final rim = Rect.fromLTWH(w * 0.08, h * 0.28, w * 0.84, h * 0.2);
    c.drawOval(rim, Paint()..color = const Color(0xFFB8AD9C));
    final hole = rim.deflate(8);
    c.drawOval(hole, dark);
    // الماء داخل الفوهة يرتفع
    final lvl = 0.25 + 0.75 * prog.clamp(0.0, 1.0);
    c.save();
    c.clipPath(Path()..addOval(hole));
    c.drawRect(Rect.fromLTWH(hole.left, hole.bottom - hole.height * lvl, hole.width, hole.height * lvl), Paint()..color = const Color(0xFF3FA9F5));
    c.restore();
    c.drawOval(hole, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF8A7F70));
    // سقف صغير وبكرة
    final post = Paint()..color = const Color(0xFF7A4B2A);
    c.drawRect(Rect.fromLTWH(w * 0.14, h * 0.05, w * 0.05, h * 0.3), post);
    c.drawRect(Rect.fromLTWH(w * 0.81, h * 0.05, w * 0.05, h * 0.3), post);
    c.drawRect(Rect.fromLTWH(w * 0.10, h * 0.02, w * 0.80, h * 0.06), Paint()..color = const Color(0xFFA0622D));
  }

  @override
  bool shouldRepaint(WellPainter o) => o.prog != prog;
}

/// الماء يخرج من شقوق الأرض تحت البئر ويجري يميناً ويساراً، وكلما زاد الاستغفار طال المجرى واخضرّت الأرض حوله.
class StreamsPainter extends CustomPainter {
  final double f, started, round;
  StreamsPainter(double growth, bool st, this.round)
      : f = growth,
        started = st ? 1 : 0;
  @override
  void paint(Canvas c, Size s) {
    final cx = s.width / 2, y0 = 8.0;
    final crack = Paint()
      ..color = const Color(0xFF5A3E26)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final dir in [-1.0, 1.0]) {
      final path = Path()..moveTo(cx + dir * 30, y0);
      var x = cx + dir * 30, y = y0;
      final pts = <Offset>[Offset(x, y)];
      final half = s.width / 2 - 30;
      final len = started == 0 ? 0.0 : (half * (0.12 + 0.88 * f) + round * 18).clamp(0.0, half);
      var d = 0.0;
      var i = 0;
      while (d < len) {
        final dx = dir * (14 + (i % 3) * 6.0);
        final dy = (i % 2 == 0 ? 7.0 : -3.0) + 2;
        x += dx;
        y = (y + dy).clamp(y0, s.height - 30);
        d += dx.abs();
        pts.add(Offset(x, y));
        i++;
      }
      // أرض خضراء حول المجرى
      final green = Paint()..color = const Color(0xFF5DA34F).withValues(alpha: .85);
      for (var k = 0; k < pts.length; k++) {
        final gr = (6 + (k % 3) * 3) * (0.3 + f);
        c.drawOval(Rect.fromCenter(center: pts[k] + const Offset(0, -2), width: gr * 3, height: gr * 1.4), green);
        if (f > 0.35 && k % 2 == 0) {
          final tuft = Paint()
            ..color = const Color(0xFF3F8F4A)
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round;
          c.drawLine(pts[k] + const Offset(0, -2), pts[k] + Offset(-2, -10 - 6 * f), tuft);
          c.drawLine(pts[k] + const Offset(0, -2), pts[k] + Offset(3, -9 - 6 * f), tuft);
        }
      }
      if (pts.length > 1) {
        path.reset();
        path.moveTo(pts.first.dx, pts.first.dy);
        for (final p in pts.skip(1)) {
          path.lineTo(p.dx, p.dy);
        }
        c.drawPath(path, crack..strokeWidth = 7);
        c.drawPath(path, Paint()
          ..color = const Color(0xFF3FA9F5)
          ..strokeWidth = 4
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
        c.drawPath(path, Paint()
          ..color = Colors.white54
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke);
      }
    }
    // شقوق صغيرة قبل خروج الماء
    final base = Paint()
      ..color = const Color(0xFF5A3E26)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final dir in [-1.0, 1.0]) {
      c.drawLine(Offset(cx + dir * 8, y0 - 2), Offset(cx + dir * 22, y0 + 4), base);
      c.drawLine(Offset(cx + dir * 22, y0 + 4), Offset(cx + dir * 30, y0), base);
    }
  }

  @override
  bool shouldRepaint(StreamsPainter o) => o.f != f || o.started != started || o.round != round;
}

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'main.dart';
import 'mushaf_theme.dart';
import 'l10n.dart';
import 'features.dart';


/// بيانات المصحف: شبكة الأسطر المطبوعة (١٥ سطرا لكل صفحة) مأخوذة من بيانات
/// quran.com للمصحف (رقم السطر لكل كلمة) ومقابَلة صفحة بصفحة مع مصدر ثانٍ
/// (alquran.cloud) للتأكد من أن كل صفحة تحمل آياتها كاملة ولا آية من التالية.
class PageData {
  static List<dynamic>? _pages;
  static final Map<int, int> _versePage = {};

  static Future<void> load() async {
    if (_pages != null) return;
    final j = jsonDecode(await rootBundle.loadString('assets/mushaf.json')) as Map;
    _index(j);
  }

  static void debugLoad(Map j) => _index(j);

  static void _index(Map j) {
    _pages = j["pages"] as List;
    _versePage.clear();
    for (var p = 0; p < _pages!.length; p++) {
      for (final line in (_pages![p]["l"] as List)) {
        for (final seg in (line as List)) {
          final t = seg[0] as String;
          if (t == 'W') {
            _versePage.putIfAbsent((seg[2] as int) * 1000 + (seg[3] as int), () => p + 1);
          } else if (t == 'E') {
            _versePage.putIfAbsent((seg[1] as int) * 1000 + (seg[2] as int), () => p + 1);
          }
        }
      }
    }
  }

  static int get count => 604;

  /// أسطر الصفحة: كل سطر قائمة مقاطع.
  /// ['W', نص الكلمات, سورة, آية] · ['E', سورة, آية] علامة نهاية آية ·
  /// ['B', سورة] رأس سورة · ['b', سورة] سطر البسملة · ['i', سورة] بسملة في أول السطر.
  static List linesOf(int page) => (_pages![page.clamp(1, count) - 1]["l"] as List);

  static int juzOf(int page) => (_pages![page.clamp(1, count) - 1]["j"] as int?) ?? 1;

  static int surahOf(int page) => (_pages![page.clamp(1, count) - 1]["s"] as int?) ?? 1;

  /// رقم الصفحة (١..٦٠٤) التي تحتوي الآية.
  static int pageOf(int s, int ay) {
    if (_versePage.isEmpty) return 1;
    final k = s * 1000 + ay;
    final v = _versePage[k];
    if (v != null) return v;
    // آية غير موجودة (رقم أكبر من آيات السورة): ارجع لأقرب آية قبلها.
    for (var a = ay - 1; a >= 1; a--) {
      final x = _versePage[s * 1000 + a];
      if (x != null) return x;
    }
    return 1;
  }

  /// آيات الصفحة مرتبة: قائمة (سورة، آية).
  static List<(int, int)> ayahsOf(int page, List quran) {
    final out = <(int, int)>[];
    final seen = <int>{};
    for (final line in linesOf(page)) {
      for (final seg in (line as List)) {
        final t = seg[0] as String;
        final int s2, a2;
        if (t == 'W') {
          s2 = seg[2] as int; a2 = seg[3] as int;
        } else if (t == 'E') {
          s2 = seg[1] as int; a2 = seg[2] as int;
        } else {
          continue;
        }
        final k = s2 * 1000 + a2;
        if (seen.add(k)) out.add((s2, a2));
      }
    }
    return out;
  }
}

/// وجه صفحة المصحف كما في المصحف المطبوع: شبكة ١٥ سطرا، كل سطر مبرور إلى
/// حافتي الصفحة بكلماته المطبوعة نفسها، ورأس السورة والبسملة في موضعهما.
class MushafPageFace extends StatelessWidget {
  final int page;
  final List quran; // لم يعد مستعملا: نص الصفحة يأتي من assets/mushaf.json
  final double fontSize;
  final (int, int)? highlight;
  final void Function((int, int))? onTapAyah;
  final MushafTheme? theme;
  const MushafPageFace({super.key, required this.page, this.quran = const [], this.fontSize = 40, this.highlight, this.onTapAyah, this.theme});

  static double lastFit = 20;

  static const _lh = 1.95;

  String _basmala() => 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

  /// عرض السطر الطبيعي عند حجم خط معين (بلا تبرير).
  double _natural(List segs, double fs) {
    var w = 0.0;
    for (final seg in segs) {
      final t = seg[0] as String;
      if (t == 'W') {
        final words = (seg[1] as String).split(' ');
        for (var i = 0; i < words.length; i++) {
          final tp = TextPainter(
            text: TextSpan(text: words[i], style: TextStyle(fontFamily: 'AmiriQuran', fontFamilyFallback: const ['Amiri'], fontSize: fs, height: _lh)),
            textDirection: TextDirection.rtl,
          )..layout();
          w += tp.width + fs * .20;
          tp.dispose();
        }
      } else if (t == 'E') {
        w += fs * .95 * 1.35 + fs * .20;
      } else if (t == 'i') {
        final tp = TextPainter(
          text: TextSpan(text: _basmala(), style: TextStyle(fontFamily: 'Amiri', fontSize: fs * .8, height: _lh)),
          textDirection: TextDirection.rtl,
        )..layout();
        w += tp.width + fs * .5;
        tp.dispose();
      }
    }
    return w;
  }

  List<Widget> _tokens(List segs, double fs, Color ink, MushafTheme th) {
    final out = <Widget>[];
    for (final seg in segs) {
      final t = seg[0] as String;
      if (t == 'W') {
        final s = seg[2] as int, a = seg[3] as int;
        final hl = highlight == (s, a);
        final words = (seg[1] as String).split(' ');
        for (final word in words) {
          out.add(GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTapAyah == null ? null : () => onTapAyah!((s, a)),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: fs * .10),
              child: Text(
              word,
              style: TextStyle(
                fontFamily: 'AmiriQuran',
                fontFamilyFallback: const ['Amiri'],
                fontSize: fs,
                height: _lh,
                color: ink,
                backgroundColor: hl ? th.accent.withValues(alpha: .30) : null,
              ),
            ),
            ),
          ));
        }
      } else if (t == 'E') {
        out.add(GestureDetector(
          onTap: onTapAyah == null ? null : () => onTapAyah!((seg[1] as int, seg[2] as int)),
          child: AyahMark(n: seg[2] as int, ink: ink, size: fs * .95, accent: th.accent),
        ));
      } else if (t == 'i') {
        out.add(Text(
          _basmala(),
          style: TextStyle(fontFamily: 'Amiri', fontSize: fs * .8, height: _lh, color: ink),
        ));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final th = (theme ?? MushafTheme.byId(MushafTheme.currentId)).resolve(context);
    final paper = th.paper;
    final ink = th.ink;
    final plain = th.kind == FrameKind.plain;
    final juz = PageData.juzOf(page);
    final firstSurah = PageData.surahOf(page);

    final hdr = TextStyle(fontFamily: 'Amiri', fontSize: 14, color: plain ? th.accent : ink.withValues(alpha: .75), fontWeight: plain ? FontWeight.bold : FontWeight.normal);
    return Container(
      color: paper,
      child: MushafFrame(
        th: th,
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(tr('الجزء ${arabicDigits(juz)}'), style: hdr),
            Text(tr('سورة ${trs(surahs[firstSurah - 1])}'), style: hdr),
          ]),
          Divider(color: th.accent.withValues(alpha: plain ? .9 : .5), height: 10, thickness: plain ? 2 : 1),
          Expanded(
            child: LayoutBuilder(builder: (c, box) {
              final all = PageData.linesOf(page);
              final filled = <List>[];
              for (final line in all) {
                if ((line as List).isNotEmpty) filled.add(line);
              }
              // شبكة واحدة ثابتة: ١٥ سطرا بارتفاع واحد يملأ الصفحة، وحجم خط واحد
              // للصفحة كلها. لا سطر يتكبّر أو يتصغّر عن غيره، والفراغ الزائد يقع
              // في أسفل الصفحة كما في المطبوع، والصفحات القصيرة توسَّط رأسيا.
              const slots = 15;
              final lineH = box.maxHeight / slots;
              var fs = box.maxWidth / 21.5;   // أعرض سطر مطبوع + هامش أمان
              if (fs * 1.45 > lineH) fs = lineH / 1.45;
              // الصفحات القصيرة (١ و٢ ومثلها) تُطبع في المصحف بخط أكبر يملأ الصفحة،
              // فنكبّر الخط هنا حتى لا يبقى شريط فراغ كبير في أسفلها.
              if (filled.length < slots) {
                final fill = (slots / filled.length) * 0.82;
                final cap = box.maxWidth / 12.0; // لا يتجاوز عرض أعرض سطر
                var want = fs * fill;
                if (want > cap) want = cap;
                if (want * 1.45 > lineH) want = lineH / 1.45;
                if (want > fs) fs = want;
              }
              if (fs > fontSize * 1.8) fs = fontSize * 1.8;
              lastFit = fs;
              final blocks = <Widget>[];
              final padTop = filled.length < slots ? (slots - filled.length) ~/ 2 : 0; // الصفحات القصيرة توسَّط كصفحة الفاتحة في المطبوع
              var fi = 0;
              for (var i = 0; i < slots; i++) {
                final has = i >= padTop && fi < filled.length;
                final segs = has ? filled[fi++] : const [];
                if (segs.isEmpty) {
                  blocks.add(SizedBox(height: lineH));
                  continue;
                }
                final kind = segs.first[0] as String;
                if (kind == 'B') {
                  blocks.add(SizedBox(
                    height: lineH,
                    child: Center(child: SurahBanner(name: trs(surahs[(segs.first[1] as int) - 1]), ink: ink, th: th)),
                  ));
                  continue;
                }
                if (kind == 'b') {
                  blocks.add(SizedBox(
                    height: lineH,
                    child: Center(child: Text(_basmala(), style: TextStyle(fontFamily: 'Amiri', fontSize: fs * .8, color: ink, height: 1.2))),
                  ));
                  continue;
                }
                // سطر مطبوع: مبرور للحافتين. لو تجاوز العرض (سطر نادر كثيف) يُصغَّر
                // هو وحده بنسبة صغيرة، لا يتغيّر مقاس بقية الصفحة.
                var lfs = fs;
                final nat = _natural(segs, lfs);
                if (nat > box.maxWidth) lfs = lfs * (box.maxWidth / nat) * 0.95;
                final stretch = _natural(segs, lfs) >= box.maxWidth * .55;
                blocks.add(SizedBox(
                  height: lineH,
                  child: Row(
                    textDirection: TextDirection.rtl,
                    mainAxisAlignment: stretch ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: _tokens(segs, lfs, ink, th),
                  ),
                ));
              }
              return Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.max,
                children: blocks,
              );
            }),
          ),
          if (!plain) Divider(color: th.accent.withValues(alpha: .5), height: 10),
          Text(arabicDigits(page), style: TextStyle(fontFamily: 'Amiri', fontSize: 15, color: ink.withValues(alpha: .8))),
        ]),
      ),
    );
  }
}

/// علامة رقم الآية: وردة مزخرفة كما في المصحف المطبوع، الرقم في قلبها.
class AyahMark extends StatelessWidget {
  final int n;
  final Color ink;
  final double size;
  final Color accent;
  const AyahMark({super.key, required this.n, required this.ink, required this.size, this.accent = gold});
  @override
  Widget build(BuildContext context) {
    final d = size * 1.35;
    return SizedBox(
      width: d,
      height: d,
      child: CustomPaint(
        painter: _RosettePainter(accent),
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(top: d * .04),
            child: Text(
              arabicDigits(n),
              style: TextStyle(fontFamily: 'Amiri', fontSize: size * (n > 99 ? .42 : .55), color: ink, height: 1.0),
            ),
          ),
        ),
      ),
    );
  }
}

/// وردة ثمانية البتلات حول دائرة، بإطارين رقيقين.
class _RosettePainter extends CustomPainter {
  final Color c;
  _RosettePainter(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    final ctr = Offset(s.width / 2, s.height / 2);
    final r = s.width / 2;
    final stroke = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s.width * .045).clamp(.8, 2.2);
    final fill = Paint()..color = c.withValues(alpha: .10);
    // بتلات
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final p = Offset(ctr.dx + math.cos(a) * r * .62, ctr.dy + math.sin(a) * r * .62);
      canvas.drawCircle(p, r * .30, fill);
      canvas.drawCircle(p, r * .30, stroke);
    }
    canvas.drawCircle(ctr, r * .52, fill);
    canvas.drawCircle(ctr, r * .52, stroke);
    canvas.drawCircle(ctr, r * .44, stroke..strokeWidth = stroke.strokeWidth * .6);
  }

  @override
  bool shouldRepaint(covariant _RosettePainter old) => old.c != c;
}

class SurahBanner extends StatelessWidget {
  final String name;
  final Color ink;
  final MushafTheme th;
  const SurahBanner({super.key, required this.name, required this.ink, required this.th});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: CustomPaint(
        painter: _BannerPainter(th),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          child: Text(tr('سورة $name'), style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold, fontSize: 24, color: th.solidBanner ? th.bannerInk : ink)),
        ),
      ),
    );
  }
}

class _BannerPainter extends CustomPainter {
  final MushafTheme th;
  _BannerPainter(this.th);
  @override
  void paint(Canvas c, Size s) {
    final gold = th.accent;
    final band = Rect.fromLTWH(2, s.height * .18, s.width - 4, s.height * .64);
    c.drawRRect(RRect.fromRectAndRadius(band, const Radius.circular(3)), Paint()..color = gold.withValues(alpha: .10));
    c.drawRRect(RRect.fromRectAndRadius(band, const Radius.circular(3)), Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = 1.8);
    c.drawRRect(RRect.fromRectAndRadius(band.deflate(3), const Radius.circular(2)), Paint()..color = gold.withValues(alpha: .7)..style = PaintingStyle.stroke..strokeWidth = .8);
    // زخرفة طرفية: وردة صغيرة وخط أفقي رفيع على كل جانب
    for (final left in [true, false]) {
      final cx = left ? band.left + 14 : band.right - 14;
      final cy = s.height / 2;
      c.drawCircle(Offset(cx, cy), 6.5, Paint()..color = gold.withValues(alpha: .18));
      c.drawCircle(Offset(cx, cy), 6.5, Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = 1.2);
      c.drawCircle(Offset(cx, cy), 2.0, Paint()..color = gold);
      final x0 = left ? cx + 11 : band.right - 11;
      final x1 = left ? band.left + 44 : band.right - 44;
      c.drawLine(Offset(x0, cy), Offset(x1, cy), Paint()..color = gold.withValues(alpha: .55)..strokeWidth = .9);
    }
  }

  @override
  bool shouldRepaint(covariant _BannerPainter old) => old.th.id != th.id;
}

/// قلب الصفحة: صفحة تدور حول حافتها اليمنى مع ظل، والصفحة التالية تظهر تحتها.
class PageFlip extends StatelessWidget {
  final Widget leaving, under;
  final double q; // 0 = الصفحة مفتوحة، 1 = مقلوبة تماما
  const PageFlip({super.key, required this.leaving, required this.under, required this.q});
  @override
  Widget build(BuildContext context) {
    final a = q * math.pi / 2;
    final m = Matrix4.identity()
      ..setEntry(3, 2, 0.0012)
      ..rotateY(a);
    return Stack(fit: StackFit.expand, children: [
      under,
      Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Colors.black.withValues(alpha: (q * 0.28).clamp(0, 1))))),
      if (q < 0.999)
        Transform(
          transform: m,
          alignment: Alignment.centerRight,
          child: Stack(fit: StackFit.expand, children: [
            leaving,
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, colors: [Colors.black.withValues(alpha: 0), Colors.black.withValues(alpha: .08 + .35 * q)]),
                ),
              ),
            ),
          ]),
        ),
    ]);
  }
}

class PageReader extends StatefulWidget {
  final int initialPage;
  const PageReader({super.key, this.initialPage = 1});
  @override
  State<PageReader> createState() => _PageReaderState();
}

class _PageReaderState extends State<PageReader> with SingleTickerProviderStateMixin {
  List? quran;
  int page = 1;
  double t = 0; // -1..1
  late AnimationController anim;
  double size = 40;
  final player = AudioPlayer();
  int reciter = 0;
  bool playing = false;
  (int, int)? cur;
  String? err;
  List<(int, int)> queue = [];
  StreamSubscription? s1, s2;

  @override
  void initState() {
    super.initState();
    page = widget.initialPage.clamp(1, 604);
    size = Store.prefs.getDouble('mushaf_pg_size2') ?? 40;
    reciter = Store.prefs.getInt('mushaf_reciter') ?? 0;
    if (reciter >= kAyahReciters.length) reciter = 0;
    anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 380))..addListener(() => setState(() {}));
    () async {
      await PageData.load();
      quran = await QuranText.load();
      if (mounted) setState(() {});
      save();
    }();
    s1 = player.currentIndexStream.listen((i) {
      if (i == null || !mounted || i >= queue.length) return;
      setState(() => cur = queue[i]);
      Store.prefs.setInt('mushaf_last', queue[i].$1);
      Store.prefs.setInt('mushaf_ayah', queue[i].$2 - 1);
    });
    s2 = player.playerStateStream.listen((st) {
      if (!mounted) return;
      setState(() => playing = st.playing && st.processingState != ProcessingState.completed);
      if (st.processingState == ProcessingState.completed) {
        if (page < 604 && queue.isNotEmpty) {
          flipTo(1, then: () => startPage(0));
        } else {
          player.pause();
        }
      }
    });
  }

  @override
  void dispose() {
    s1?.cancel();
    s2?.cancel();
    anim.dispose();
    player.dispose();
    super.dispose();
  }

  void save() {
    Store.prefs.setInt('mushaf_page', page);
    if (quran == null) return;
    final a = PageData.ayahsOf(page, quran!);
    if (a.isNotEmpty) {
      Store.prefs.setInt('mushaf_last', a.first.$1);
      Store.prefs.setInt('mushaf_ayah', a.first.$2 - 1);
    }
  }

  /// يقلب صفحة (dir=1 للأمام، -1 للخلف) بحركة.
  void flipTo(int dir, {VoidCallback? then}) {
    if (anim.isAnimating) return;
    if (page + dir < 1 || page + dir > 604) return;
    final from = t;
    final to = dir.toDouble();
    anim.stop();
    anim.reset();
    final tw = Tween<double>(begin: from, end: to).animate(CurvedAnimation(parent: anim, curve: Curves.easeInOut));
    void l() => t = tw.value;
    anim.addListener(l);
    anim.forward().whenComplete(() {
      anim.removeListener(l);
      if (!mounted) return;
      setState(() {
        page += dir;
        t = 0;
      });
      save();
      then?.call();
    });
  }

  void settle(double velocity) {
    if (anim.isAnimating) return;
    var dir = 0;
    if (t > 0.3 || (t > 0.05 && velocity > 600)) dir = 1;
    if (t < -0.3 || (t < -0.05 && velocity < -600)) dir = -1;
    if (page + dir < 1 || page + dir > 604) dir = 0;
    final from = t;
    final to = dir.toDouble();
    anim.stop();
    anim.reset();
    final tw = Tween<double>(begin: from, end: to).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut));
    void l() => t = tw.value;
    anim.addListener(l);
    anim.forward().whenComplete(() {
      anim.removeListener(l);
      if (!mounted) return;
      setState(() {
        page += dir;
        t = 0;
      });
      if (dir != 0) save();
    });
  }

  Future<void> startPage(int fromIdx) async {
    final q = quran;
    if (q == null) return;
    final (name, folder) = kAyahReciters[reciter];
    setState(() => err = null);
    try {
      queue = PageData.ayahsOf(page, q);
      final items = <AudioSource>[
        for (final (s, a) in queue)
          AudioSource.uri(
            Uri.parse('https://everyayah.com/data/$folder/${s.toString().padLeft(3, '0')}${a.toString().padLeft(3, '0')}.mp3'),
            tag: MediaItem(id: '$folder-$s-$a', title: tr('سورة ${trs(surahs[s - 1])} · آية $a'), album: name),
          )
      ];
      await player.setAudioSource(ConcatenatingAudioSource(children: items), initialIndex: fromIdx.clamp(0, items.length - 1));
      player.play();
    } catch (e) {
      if (mounted) setState(() => err = tr('تعذّر التشغيل، تأكد من الإنترنت'));
    }
  }

  Future<void> pickReciter() async {
    final r = await showModalBottomSheet<int>(
      context: context,
      builder: (c) => ListView(children: [
        Padding(padding: EdgeInsets.all(14), child: Text(tr('اختر القارئ'), style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold))),
        for (var i = 0; i < kAyahReciters.length; i++)
          ListTile(title: Text(tr(kAyahReciters[i].$1)), trailing: i == reciter ? const Icon(Icons.check, color: gold) : null, onTap: () => Navigator.pop(c, i)),
      ]),
    );
    if (r == null || r == reciter) return;
    await Store.prefs.setInt('mushaf_reciter', r);
    setState(() => reciter = r);
    if (playing) await startPage(0);
  }

  Future<void> goTo() async {
    final r = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SizedBox(
        height: MediaQuery.of(c).size.height * .7,
        child: ListView(children: [
          Padding(padding: EdgeInsets.all(14), child: Text(tr('اذهب إلى سورة'), style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold))),
          for (var i = 0; i < 114; i++)
            ListTile(
              leading: Text(arabicDigits(i + 1)),
              title: Text(tr('سورة ${trs(surahs[i])}')),
              trailing: Text(tr('ص ${arabicDigits(PageData.pageOf(i + 1, 1))}')),
              onTap: () => Navigator.pop(c, PageData.pageOf(i + 1, 1)),
            ),
        ]),
      ),
    );
    if (r != null) {
      await player.pause();
      setState(() { page = r; t = 0; });
      save();
    }
  }

  Widget face(int p) => MushafPageFace(page: p.clamp(1, 604), quran: quran!, fontSize: size, highlight: cur, onTapAyah: t == 0 && p == page ? tapAyah : null);

  /// الضغط على آية: تظليلها وتشغيل القارئ منها ثم المتابعة.
  void tapAyah((int, int) ay) {
    final list = PageData.ayahsOf(page, quran!);
    final idx = list.indexOf(ay);
    if (idx < 0) return;
    setState(() => cur = ay);
    startPage(idx);
  }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: _body(context));

  Widget _body(BuildContext context) {
    final q = quran;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('صفحة ${arabicDigits(page)}')),
        actions: [
          IconButton(icon: const Icon(Icons.list), tooltip: tr('السور'), onPressed: q == null ? null : goTo),
          IconButton(icon: const Icon(Icons.palette_outlined), tooltip: tr('مظهر المصحف'), onPressed: q == null ? null : () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => MushafThemePage(quran: q))); if (mounted) setState(() => size = Store.prefs.getDouble('mushaf_pg_size2') ?? 40); }),
          IconButton(icon: const Icon(Icons.text_decrease), onPressed: () { setState(() => size = math.max(14, math.min(size, MushafPageFace.lastFit) - 2)); Store.prefs.setDouble('mushaf_pg_size2', size); }),
          IconButton(icon: const Icon(Icons.text_increase), onPressed: () { setState(() => size = math.min(40, math.min(size, MushafPageFace.lastFit) + 2)); Store.prefs.setDouble('mushaf_pg_size2', size); }),
        ],
      ),
      body: q == null
          ? const Center(child: CircularProgressIndicator(color: gold))
          : LayoutBuilder(builder: (c, box) {
              Widget view;
              if (t > 0) {
                view = PageFlip(leaving: face(page), under: face(page + 1), q: t.clamp(0, 1));
              } else if (t < 0) {
                view = PageFlip(leaving: face(page - 1), under: face(page), q: (1 + t).clamp(0, 1));
              } else {
                view = face(page);
              }
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (d) {
                  if (anim.isAnimating) return;
                  setState(() {
                    t = (t + d.delta.dx / box.maxWidth * 1.15).clamp(page > 1 ? -1.0 : 0.0, page < 604 ? 1.0 : 0.0);
                  });
                },
                onHorizontalDragEnd: (d) => settle(d.primaryVelocity ?? 0),
                child: view,
              );
            }),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Theme.of(context).colorScheme.surface,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (err != null) Text(err!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
            Row(children: [
              Expanded(child: TextButton.icon(onPressed: pickReciter, icon: const Icon(Icons.person, color: gold), label: Text(tr(kAyahReciters[reciter].$1), overflow: TextOverflow.ellipsis))),
              IconButton(icon: const Icon(Icons.chevron_right), tooltip: tr('الصفحة السابقة'), onPressed: page > 1 ? () => flipTo(-1) : null),
              IconButton(
                iconSize: 44,
                color: gold,
                icon: Icon(playing ? Icons.pause_circle : Icons.play_circle),
                onPressed: q == null
                    ? null
                    : () {
                        if (playing) {
                          player.pause();
                        } else if (queue.isEmpty || player.audioSource == null || !PageData.ayahsOf(page, q).contains(cur)) {
                          startPage(0);
                        } else {
                          player.play();
                        }
                      },
              ),
              IconButton(icon: const Icon(Icons.chevron_left), tooltip: tr('الصفحة التالية'), onPressed: page < 604 ? () => flipTo(1) : null),
            ]),
          ]),
        ),
      ),
    );
  }
}

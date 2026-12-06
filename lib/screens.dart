import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'engine.dart';
import 'main.dart';

// ================= أدوات مساعدة =================

Color tempColor(double t) =>
    t < 38 ? kGood : (t < 42 ? kWarn : (t < 45 ? kOrange : kBad));

String gb(int b) => (b / 1073741824).toStringAsFixed(1);

void toast(BuildContext c, String s, {bool good = false}) {
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(
      backgroundColor: kCard,
      behavior: SnackBarBehavior.floating,
      content: Text(s,
          style: TextStyle(color: good ? kGood : kText, fontSize: 12))));
}

class Sec extends StatelessWidget {
  final String t;
  final Widget? trailing;
  const Sec(this.t, {super.key, this.trailing});
  @override
  Widget build(BuildContext c) {
    final tr = trailing;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
      child: Row(children: [
        Container(
            width: 3,
            height: 15,
            decoration: BoxDecoration(
                gradient: kGrad, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 9),
        Expanded(
            child: Text(t,
                style: const TextStyle(
                    color: kText, fontSize: 13, fontWeight: FontWeight.w800))),
        if (tr != null) tr,
      ]),
    );
  }
}

// ================= أيقونة تطبيق حقيقية =================

class AppIcon extends StatefulWidget {
  final String pkg, name;
  final double size;
  const AppIcon(this.pkg, this.name, {super.key, this.size = 48});
  @override
  State<AppIcon> createState() => _AppIconState();
}

class _AppIconState extends State<AppIcon> {
  static final Map<String, Uint8List?> _cache = <String, Uint8List?>{};
  Uint8List? _b;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AppIcon o) {
    super.didUpdateWidget(o);
    if (o.pkg != widget.pkg) _load();
  }

  Future<void> _load() async {
    final pkg = widget.pkg;
    if (_cache.containsKey(pkg)) {
      _b = _cache[pkg];
      return;
    }
    final r = await Bridge.icon(pkg);
    _cache[pkg] = r;
    if (mounted && widget.pkg == pkg) setState(() => _b = r);
  }

  @override
  Widget build(BuildContext c) {
    final s = widget.size;
    final b = _b;
    return ClipRRect(
      borderRadius: BorderRadius.circular(s * 0.24),
      child: b != null
          ? Image.memory(b,
              width: s, height: s, fit: BoxFit.cover, gaplessPlayback: true)
          : Container(
              width: s,
              height: s,
              decoration: const BoxDecoration(gradient: kGrad),
              alignment: Alignment.center,
              child: Text(
                  widget.name.isEmpty ? '?' : widget.name.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: s * 0.42,
                      fontWeight: FontWeight.w900))),
    );
  }
}

// ================= دائرة قياس =================

class Ring extends StatelessWidget {
  final double v;
  final String big, small;
  final Color color;
  final IconData icon;
  final double size;
  const Ring(this.v, this.big, this.small, this.color, this.icon,
      {super.key, this.size = 96});
  @override
  Widget build(BuildContext c) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: v.clamp(0.0, 1.0).toDouble()),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, val, __) => SizedBox(
          width: size,
          height: size,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(size: Size(size, size), painter: _RingP(val, color)),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(height: 1),
              Text(big,
                  style: const TextStyle(
                      color: kText, fontSize: 16, fontWeight: FontWeight.w900)),
              Text(small, style: const TextStyle(color: kDim, fontSize: 9)),
            ]),
          ]),
        ),
      );
}

class _RingP extends CustomPainter {
  final double v;
  final Color color;
  _RingP(this.v, this.color);
  @override
  void paint(Canvas cv, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final r = s.width / 2 - 7;
    final rect = Rect.fromCircle(center: c, radius: r);
    cv.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = const Color(0x227C93B8));
    cv.drawArc(
        rect,
        -pi / 2,
        2 * pi * v,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round
          ..color = color.withOpacity(0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    cv.drawArc(
        rect,
        -pi / 2,
        2 * pi * v,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..color = color);
  }

  @override
  bool shouldRepaint(covariant _RingP o) => o.v != v || o.color != color;
}

// ================= رسم بياني =================

class Spark extends StatelessWidget {
  final String label, value;
  final List<double> data;
  final Color color;
  final double? minY, maxY;
  const Spark(this.label, this.value, this.data, this.color,
      {super.key, this.minY, this.maxY});
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card2(
            child: Column(children: [
          Row(children: [
            Expanded(
                child: Text(label,
                    style: const TextStyle(color: kDim, fontSize: 11))),
            Text(value,
                style: TextStyle(
                    color: color, fontSize: 15, fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 10),
          SizedBox(
              height: 78,
              width: double.infinity,
              child: CustomPaint(painter: _SparkP(data, color, minY, maxY))),
        ])),
      );
}

class _SparkP extends CustomPainter {
  final List<double> d;
  final Color color;
  final double? minY, maxY;
  _SparkP(this.d, this.color, this.minY, this.maxY);
  @override
  void paint(Canvas cv, Size s) {
    final grid = Paint()
      ..color = const Color(0x1A7C93B8)
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = s.height * i / 2;
      cv.drawLine(Offset(0, y), Offset(s.width, y), grid);
    }
    if (d.length < 2) return;
    var lo = minY ?? d.reduce(min);
    var hi = maxY ?? d.reduce(max);
    if (hi - lo < 1) {
      hi = lo + 1;
    }
    final path = Path();
    final fill = Path();
    for (var i = 0; i < d.length; i++) {
      final x = s.width * i / (d.length - 1);
      final y = s.height - ((d[i] - lo) / (hi - lo)).clamp(0.0, 1.0).toDouble() * s.height;
      if (i == 0) {
        path.moveTo(x, y);
        fill.moveTo(x, s.height);
        fill.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fill.lineTo(x, y);
      }
    }
    fill.lineTo(s.width, s.height);
    fill.close();
    cv.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withOpacity(0.28),
                color.withOpacity(0.0)
              ]).createShader(Offset.zero & s));
    cv.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round
          ..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparkP o) => true;
}

// ================= عناصر تحكم =================

class Tile extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color color;
  const Tile(this.icon, this.label, this.value, this.color, {super.key});
  @override
  Widget build(BuildContext c) => Card2(
          child: Row(children: [
        Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
                color: color.withOpacity(0.14),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: color)),
        const SizedBox(width: 10),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: kText, fontSize: 14, fontWeight: FontWeight.w800)),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kDim, fontSize: 10)),
        ])),
      ]));
}

class Tog extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final bool on;
  final ValueChanged<bool> onChanged;
  const Tog(this.icon, this.title, this.sub, this.on, this.onChanged, {super.key});
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: GestureDetector(
            onTap: () {
              Sfx.toggle();
              Sfx.tick();
              onChanged(!on);
            },
            child: Card2(
                child: Row(children: [
              Icon(icon, size: 18, color: on ? kCyan : kDim),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        style: const TextStyle(
                            color: kText,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(sub, style: const TextStyle(color: kDim, fontSize: 9.5)),
                  ])),
              Container(
                width: 42,
                height: 24,
                decoration: BoxDecoration(
                    color: on ? kGood.withOpacity(0.25) : Colors.black45,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: on ? kGood : kLine)),
                child: AnimatedAlign(
                    duration: const Duration(milliseconds: 200),
                    alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                    child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                                color: on ? kGood : kDim,
                                shape: BoxShape.circle)))),
              ),
            ]))),
      );
}

class SliderRow extends StatelessWidget {
  final IconData icon;
  final String title, value, hint;
  final double v, min, max;
  final int div;
  final ValueChanged<double> onChanged;
  const SliderRow(this.icon, this.title, this.value, this.hint, this.v, this.min,
      this.max, this.div, this.onChanged,
      {super.key});
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card2(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: kCyan),
            const SizedBox(width: 10),
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        color: kText, fontSize: 12, fontWeight: FontWeight.w700))),
            Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    gradient: kGrad, borderRadius: BorderRadius.circular(8)),
                child: Text(value,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900))),
          ]),
          SliderTheme(
              data: SliderTheme.of(c).copyWith(
                  trackHeight: 4,
                  activeTrackColor: kCyan,
                  inactiveTrackColor: const Color(0x334D9CFF),
                  thumbColor: Colors.white,
                  overlayColor: kCyan.withOpacity(0.15),
                  activeTickMarkColor: Colors.transparent,
                  inactiveTickMarkColor: Colors.transparent),
              child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Slider(
                      value: v.clamp(min, max).toDouble(),
                      min: min,
                      max: max,
                      divisions: div,
                      onChanged: onChanged))),
          Text(hint, style: const TextStyle(color: kDim, fontSize: 9.5, height: 1.4)),
        ])),
      );
}

class PlayBtn extends StatefulWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool fire;
  const PlayBtn(this.label, this.icon, this.onTap, {super.key, this.fire = true});
  @override
  State<PlayBtn> createState() => _PlayBtnState();
}

class _PlayBtnState extends State<PlayBtn> {
  double _s = 1;
  @override
  Widget build(BuildContext c) => GestureDetector(
        onTapDown: (_) => setState(() => _s = 0.97),
        onTapUp: (_) => setState(() => _s = 1),
        onTapCancel: () => setState(() => _s = 1),
        onTap: () {
          Sfx.boost();
          Sfx.tick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _s,
          duration: const Duration(milliseconds: 110),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
                gradient: widget.fire ? kFire : kGrad,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                      color: (widget.fire ? kOrange : kBlue).withOpacity(0.45),
                      blurRadius: 24,
                      spreadRadius: 1)
                ]),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(widget.icon, color: Colors.white, size: 24),
              const SizedBox(width: 8),
              Text(widget.label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900)),
            ]),
          ),
        ),
      );
}

// ================= الهيكل الرئيسي =================

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _i = 0;
  static const _labels = ['الرئيسية', 'الألعاب', 'الأداء', 'المراقبة'];
  static const _icons = [
    Icons.dashboard_rounded,
    Icons.sports_esports_rounded,
    Icons.tune_rounded,
    Icons.monitor_heart_rounded
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Live.i.start();
    _detect();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Live.i.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      Live.i.start();
      Live.i.refresh();
    } else if (s == AppLifecycleState.paused) {
      Live.i.stop();
    }
  }

  Future<void> _detect() async {
    if (Tune.i.detected) return;
    final apps = await Bridge.apps();
    Tune.i.autoDetect(apps);
  }

  void _go(int k) => setState(() => _i = k);

  void _settings() => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));

  Widget _page() {
    switch (_i) {
      case 0:
        return HomePage(go: _go);
      case 1:
        return const GamesPage();
      case 2:
        return const TunePage();
      default:
        return const MonitorPage();
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        body: Back(
            child: SafeArea(
                bottom: false,
                child: Column(children: [
                  Hdr(onGear: _settings),
                  Expanded(
                      child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: KeyedSubtree(
                              key: ValueKey<int>(_i), child: _page()))),
                ]))),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
              color: kCard.withOpacity(0.97),
              border: const Border(top: BorderSide(color: kLine))),
          child: SafeArea(
              top: false,
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(children: [
                    for (var k = 0; k < 4; k++) Expanded(child: _item(k)),
                  ]))),
        ),
      );

  Widget _item(int k) {
    final on = _i == k;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Sfx.tap();
        Sfx.tick();
        _go(k);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
            color: on ? kBlue.withOpacity(0.18) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: on ? kCyan.withOpacity(0.35) : Colors.transparent)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(_icons[k], size: 22, color: on ? kCyan : kDim),
          const SizedBox(height: 3),
          Text(_labels[k],
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: on ? kText : kDim)),
        ]),
      ),
    );
  }
}

class Hdr extends StatelessWidget {
  final VoidCallback onGear;
  const Hdr({super.key, required this.onGear});
  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
        child: Row(children: [
          const LogoMark(size: 36),
          const SizedBox(width: 10),
          ShaderMask(
              shaderCallback: (r) => kGrad.createShader(r),
              child: const Text('Infinex',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 0.5))),
          const Spacer(),
          AnimatedBuilder(
              animation: Live.i,
              builder: (_, __) {
                final s = Live.i.sh;
                final col = s.ready ? kGood : (s.running ? kWarn : kBad);
                final txt = s.ready ? 'Shizuku ✓' : (s.running ? 'بدون صلاحية' : 'غير متصل');
                return GestureDetector(
                  onTap: onGear,
                  child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: col.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: col.withOpacity(0.5))),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                            width: 7,
                            height: 7,
                            decoration:
                                BoxDecoration(color: col, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Text(txt,
                            style: TextStyle(
                                color: col,
                                fontSize: 10,
                                fontWeight: FontWeight.w800)),
                      ])),
                );
              }),
          const SizedBox(width: 8),
          GestureDetector(
              onTap: () {
                Sfx.tap();
                onGear();
              },
              child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                      color: kCard.withOpacity(0.8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: kLine)),
                  child: const Icon(Icons.settings_rounded, color: kCyan, size: 20))),
        ]),
      );
}

// ================= بطاقة حالة Shizuku =================

class ShizukuCard extends StatefulWidget {
  const ShizukuCard({super.key});
  @override
  State<ShizukuCard> createState() => _ShizukuCardState();
}

class _ShizukuCardState extends State<ShizukuCard> {
  bool _busy = false;

  Future<void> _grant() async {
    setState(() => _busy = true);
    final ok = await Bridge.reqShizuku()
        .timeout(const Duration(seconds: 25), onTimeout: () => false);
    await Live.i.refresh();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Sfx.success();
      toast(context, 'تم منح الصلاحية ✓', good: true);
    } else {
      Sfx.error();
      toast(context,
          'لم تُمنح الصلاحية — افتح Shizuku ← التطبيقات المصرّح لها ← فعّل Infinex');
    }
  }

  Future<void> _open() async {
    final ok = await Bridge.launch('moe.shizuku.privileged.api');
    if (!ok && mounted) toast(context, 'تطبيق Shizuku غير مثبّت على الجهاز');
  }

  @override
  Widget build(BuildContext c) => AnimatedBuilder(
        animation: Live.i,
        builder: (_, __) {
          final s = Live.i.sh;
          late Color col;
          late String title, sub;
          if (s.ready) {
            col = kGood;
            title = 'متصل بـ Shizuku ✓';
            sub = 'الوضع: ${s.who} · الإصدار ${s.version} — كل التحسينات الحقيقية متاحة';
          } else if (s.running) {
            col = kWarn;
            title = 'Shizuku شغّال — الصلاحية لم تُمنح بعد';
            sub = 'اضغط "منح الصلاحية" ثم اختر "السماح دائماً"';
          } else if (s.installed) {
            col = kOrange;
            title = 'Shizuku غير شغّال';
            sub = 'افتح Shizuku واضغط Start (تصحيح لاسلكي أو adb)';
          } else {
            col = kBad;
            title = 'Shizuku غير مثبّت';
            sub = 'ثبّت تطبيق Shizuku ثم شغّله لتفعيل التحسينات الحقيقية';
          }
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: col.withOpacity(0.08),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: col.withOpacity(0.45))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(s.ready ? Icons.verified_rounded : Icons.link_off_rounded,
                    color: col, size: 22),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(title,
                        style: TextStyle(
                            color: col, fontSize: 13, fontWeight: FontWeight.w900))),
                GestureDetector(
                    onTap: () {
                      Sfx.tap();
                      Live.i.refresh();
                    },
                    child: const Icon(Icons.refresh_rounded, color: kDim, size: 20)),
              ]),
              const SizedBox(height: 6),
              Text(sub, style: const TextStyle(color: kDim, fontSize: 10.5, height: 1.5)),
              if (!s.ready) ...[
                const SizedBox(height: 12),
                Row(children: [
                  if (s.running)
                    Expanded(
                        child: _busy
                            ? const Center(
                                child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: kCyan)))
                            : Btn('منح الصلاحية', _grant, primary: true)),
                  if (s.running) const SizedBox(width: 8),
                  Expanded(child: Btn('فتح Shizuku', _open)),
                ]),
              ],
            ]),
          );
        },
      );
}

// ================= الرئيسية =================

class HomePage extends StatelessWidget {
  final void Function(int) go;
  const HomePage({super.key, required this.go});

  void _run(BuildContext c, GameApp? g, bool launch) {
    Navigator.of(c).push(MaterialPageRoute<void>(
        builder: (_) => RunPage(g: g, launch: launch)));
  }

  @override
  Widget build(BuildContext c) => AnimatedBuilder(
        animation: Listenable.merge([Live.i, Tune.i]),
        builder: (ctx, _) {
          final d = Live.i.dev;
          final g = Tune.i.cur;
          final batCol = d.battery >= 0 && d.battery < 20
              ? kBad
              : (d.charging ? kGood : kCyan);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            children: [
              const ShizukuCard(),
              const SizedBox(height: 14),
              Card2(
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                Ring(d.battery < 0 ? 0.0 : d.battery / 100,
                    d.battery < 0 ? '—' : '${d.battery}%',
                    d.charging ? '⚡ ${d.currentMa}mA' : 'البطارية',
                    batCol,
                    d.charging ? Icons.bolt_rounded : Icons.battery_std_rounded),
                Ring((d.temp - 20) / 40, '${d.temp.toStringAsFixed(1)}°',
                    'الحرارة', tempColor(d.temp), Icons.thermostat_rounded),
                Ring(d.ramUsed, '${(d.ramUsed * 100).round()}%', 'الذاكرة',
                    d.ramUsed > 0.85 ? kWarn : kBlue, Icons.memory_rounded),
              ])),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: Tile(Icons.speed_rounded, 'التحديث الفعلي',
                        d.hz > 0 ? '${d.hz.round()} Hz' : '—', kCyan)),
                const SizedBox(width: 10),
                Expanded(
                    child: Tile(
                        Icons.network_ping_rounded,
                        'زمن الاستجابة',
                        Live.i.ping < 0 ? '—' : '${Live.i.ping} ms',
                        Live.i.ping < 0
                            ? kDim
                            : (Live.i.ping < 60 ? kGood : (Live.i.ping < 120 ? kWarn : kBad)))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: Tile(Icons.sd_storage_rounded, 'مساحة فارغة',
                        d.storTotal > 0 ? '${gb(d.storFree)} GB' : '—', kBlue)),
                const SizedBox(width: 10),
                Expanded(
                    child: Tile(
                        Icons.developer_board_rounded,
                        d.cpuTemp > 0 ? 'حرارة المعالج' : 'الأنوية',
                        d.cpuTemp > 0
                            ? '${d.cpuTemp.toStringAsFixed(0)}°C'
                            : (d.cores > 0 ? '${d.cores} أنوية' : '—'),
                        d.cpuTemp > 0 ? tempColor(d.cpuTemp) : kCyan)),
              ]),
              const SizedBox(height: 16),
              const Sec('اللعبة الحالية'),
              if (g == null)
                Card2(
                    child: Column(children: [
                  const Text('لم تُضف أي لعبة بعد',
                      style: TextStyle(color: kDim, fontSize: 12)),
                  const SizedBox(height: 12),
                  Btn('إضافة لعبة', () => go(1), primary: true),
                ]))
              else
                Card2(
                    child: Column(children: [
                  Row(children: [
                    AppIcon(g.pkg, g.name, size: 54),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(g.name,
                              style: const TextStyle(
                                  color: kText,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900)),
                          const SizedBox(height: 3),
                          Text(
                              'ملف: ${Tune.i.presetId >= 0 ? presetNames[Tune.i.presetId] : 'مخصّص'}',
                              style: const TextStyle(color: kDim, fontSize: 10.5)),
                        ])),
                  ]),
                  const SizedBox(height: 14),
                  PlayBtn('ابدأ اللعب', Icons.play_arrow_rounded,
                      () => _run(ctx, g, true)),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: Btn('تحسين فقط', () => _run(ctx, g, false))),
                    const SizedBox(width: 8),
                    Expanded(child: Btn('الإعدادات', () => go(2))),
                  ]),
                ])),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () {
                  Sfx.boost();
                  _run(ctx, null, false);
                },
                child: Card2(
                    child: Row(children: [
                  const Icon(Icons.rocket_launch_rounded, color: kOrange, size: 22),
                  const SizedBox(width: 12),
                  const Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('تسريع فوري للجهاز',
                            style: TextStyle(
                                color: kText,
                                fontSize: 13,
                                fontWeight: FontWeight.w800)),
                        SizedBox(height: 2),
                        Text('تنظيف الذاكرة والكاش وتطبيق ضبطك الحالي',
                            style: TextStyle(color: kDim, fontSize: 10)),
                      ])),
                  const Icon(Icons.chevron_left_rounded, color: kDim),
                ])),
              ),
            ],
          );
        },
      );
}

// ================= الألعاب =================

class GamesPage extends StatelessWidget {
  const GamesPage({super.key});

  Future<void> _add(BuildContext c) async {
    final r = await showModalBottomSheet<GameApp>(
        context: c,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const _Picker());
    if (r != null) {
      Tune.i.addGame(r);
      Sfx.success();
    }
  }

  Future<void> _rescan(BuildContext c) async {
    final apps = await Bridge.apps();
    Tune.i.autoDetect(apps);
    if (c.mounted) toast(c, 'تم البحث عن الألعاب المثبّتة', good: true);
  }

  Future<void> _remove(BuildContext c, GameApp g) async {
    final ok = await showDialog<bool>(
        context: c,
        builder: (d) => AlertDialog(
              backgroundColor: kCard,
              title: Text('إزالة ${g.name}؟',
                  style: const TextStyle(color: kText, fontSize: 15)),
              content: const Text('تُزال من القائمة فقط، ولا تُحذف اللعبة.',
                  style: TextStyle(color: kDim, fontSize: 12)),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(d, false),
                    child: const Text('إلغاء')),
                TextButton(
                    onPressed: () => Navigator.pop(d, true),
                    child: const Text('إزالة')),
              ],
            ));
    if (ok == true) Tune.i.removeGame(g.pkg);
  }

  @override
  Widget build(BuildContext c) => AnimatedBuilder(
        animation: Tune.i,
        builder: (ctx, _) {
          final gs = Tune.i.games;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            children: [
              Row(children: [
                Expanded(child: Btn('إضافة لعبة', () => _add(ctx), primary: true)),
                const SizedBox(width: 8),
                Expanded(child: Btn('اكتشاف تلقائي', () => _rescan(ctx))),
              ]),
              const SizedBox(height: 16),
              Sec('مكتبتك (${gs.length})'),
              if (gs.isEmpty)
                const Card2(
                    child: Text(
                        'لا توجد ألعاب بعد. اضغط "إضافة لعبة" واختر من تطبيقاتك المثبّتة.',
                        style: TextStyle(color: kDim, fontSize: 12, height: 1.6)))
              else
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.86,
                  children: [
                    for (final g in gs)
                      GestureDetector(
                        onTap: () {
                          Sfx.open();
                          Tune.i.setCurrent(g.pkg);
                          Navigator.of(ctx).push(MaterialPageRoute<void>(
                              builder: (_) => GamePage(g)));
                        },
                        onLongPress: () => _remove(ctx, g),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              color: kCard.withOpacity(0.7),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: Tune.i.current == g.pkg
                                      ? kCyan.withOpacity(0.6)
                                      : kLine)),
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppIcon(g.pkg, g.name, size: 52),
                                const SizedBox(height: 8),
                                Text(g.name,
                                    maxLines: 2,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: kText,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700)),
                              ]),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 14),
              const Text('اضغط مطوّلاً على لعبة لإزالتها من القائمة.',
                  style: TextStyle(color: kDim, fontSize: 10)),
            ],
          );
        },
      );
}

class _Picker extends StatefulWidget {
  const _Picker();
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  List<AppRef> _all = <AppRef>[];
  String _q = '';
  bool _ld = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = await Bridge.apps();
    a.sort((x, y) {
      final kx = knownGames.containsKey(x.pkg) ? 0 : 1;
      final ky = knownGames.containsKey(y.pkg) ? 0 : 1;
      if (kx != ky) return kx - ky;
      return x.name.toLowerCase().compareTo(y.name.toLowerCase());
    });
    if (!mounted) return;
    setState(() {
      _all = a;
      _ld = false;
    });
  }

  @override
  Widget build(BuildContext c) {
    final q = _q.toLowerCase();
    final list = _all.where((a) => q.isEmpty || a.name.toLowerCase().contains(q)).toList();
    return Container(
      height: MediaQuery.of(c).size.height * 0.82,
      decoration: const BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(children: [
        Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: kLine, borderRadius: BorderRadius.circular(4))),
        const SizedBox(height: 14),
        const Text('اختر اللعبة من تطبيقاتك',
            style: TextStyle(color: kText, fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        TextField(
            style: const TextStyle(color: kText, fontSize: 13),
            onChanged: (v) => setState(() => _q = v),
            decoration: InputDecoration(
                hintText: 'بحث…',
                hintStyle: const TextStyle(color: kDim),
                prefixIcon: const Icon(Icons.search_rounded, color: kDim),
                filled: true,
                fillColor: kBg,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none))),
        const SizedBox(height: 8),
        Expanded(
            child: _ld
                ? const Center(child: CircularProgressIndicator(color: kCyan))
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final a = list[i];
                      final known = knownGames.containsKey(a.pkg);
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Sfx.tap();
                          Navigator.pop(context, GameApp(a.pkg, a.name));
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(children: [
                            AppIcon(a.pkg, a.name, size: 42),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                              Text(a.name,
                                  style: const TextStyle(
                                      color: kText,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                              Text(a.pkg,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: kDim, fontSize: 9)),
                            ])),
                            if (known)
                              Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                      color: kGood.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(6)),
                                  child: const Text('لعبة',
                                      style: TextStyle(
                                          color: kGood,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900))),
                          ]),
                        ),
                      );
                    })),
      ]),
    );
  }
}

// ================= صفحة اللعبة =================

class GamePage extends StatelessWidget {
  final GameApp g;
  const GamePage(this.g, {super.key});

  @override
  Widget build(BuildContext c) => Scaffold(
          body: Back(
              child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
          children: [
            Row(children: [
              GestureDetector(
                  onTap: () {
                    Sfx.tap();
                    Navigator.pop(c);
                  },
                  child: const Icon(Icons.arrow_back_rounded, color: kText)),
              const SizedBox(width: 14),
              AppIcon(g.pkg, g.name, size: 46),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(g.name,
                      style: const TextStyle(
                          color: kText, fontSize: 16, fontWeight: FontWeight.w900))),
            ]),
            const SizedBox(height: 18),
            PlayBtn('ابدأ اللعب', Icons.play_arrow_rounded, () {
              Tune.i.setCurrent(g.pkg);
              Navigator.of(c).push(MaterialPageRoute<void>(
                  builder: (_) => RunPage(g: g, launch: true)));
            }),
            const SizedBox(height: 10),
            Btn('تحسين فقط (بدون تشغيل)', () {
              Navigator.of(c).push(MaterialPageRoute<void>(
                  builder: (_) => RunPage(g: g, launch: false)));
            }),
            const SizedBox(height: 18),
            const Sec('ضبط الأداء'),
            const Tuner(),
          ],
        ),
      )));
}

// ================= الأداء =================

class TunePage extends StatelessWidget {
  const TunePage({super.key});
  @override
  Widget build(BuildContext c) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        children: [
          const Tuner(),
          const SizedBox(height: 6),
          Btn('تطبيق الآن', () {
            Navigator.of(c).push(MaterialPageRoute<void>(
                builder: (_) => RunPage(g: Tune.i.cur, launch: false)));
          }, primary: true),
          const SizedBox(height: 8),
          Btn('استعادة الإعدادات الأصلية', () async {
            final r = await Tune.i.restore(Tune.i.cur?.pkg ?? '');
            if (!c.mounted) return;
            final ok = r.where((e) => e.ok).length;
            toast(c, 'تمت الاستعادة: $ok من ${r.length}', good: ok > 0);
          }),
        ],
      );
}

class Tuner extends StatelessWidget {
  const Tuner({super.key});
  @override
  Widget build(BuildContext c) => AnimatedBuilder(
      animation: Listenable.merge([Tune.i, Live.i]),
      builder: (ctx, _) {
        final t = Tune.i;
        final rates = Live.i.dev.rates.isEmpty ? <int>[60, 90, 120] : Live.i.dev.rates;
        final hzOpts = <int>[0, ...rates];
        var hzIdx = hzOpts.indexOf(t.hz);
        if (hzIdx < 0) hzIdx = 0;
        const fpsOpts = [30, 45, 60, 90, 120];
        var fIdx = fpsOpts.indexOf(t.fps);
        if (fIdx < 0) fIdx = 2;
        const animOpts = [0.0, 0.25, 0.5, 1.0];
        var aIdx = animOpts.indexOf(t.anim);
        if (aIdx < 0) aIdx = 2;
        final live = Live.i.dev.hz;

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Card2(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('وضع جاهز',
                style: TextStyle(color: kDim, fontSize: 11)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var k = 0; k < 4; k++)
                Chip2(presetNames[k], t.presetId == k, () => t.applyPreset(k, rates)),
            ]),
          ])),
          const SizedBox(height: 10),
          SliderRow(
              Icons.speed_rounded,
              'تردد الشاشة',
              t.hz == 0 ? 'تلقائي' : '${t.hz} Hz',
              'الفعلي الآن: ${live > 0 ? live.round() : '—'} Hz — يُثبَّت عبر إعدادات النظام (min/peak refresh).',
              hzIdx.toDouble(),
              0,
              (hzOpts.length - 1).toDouble(),
              hzOpts.length - 1, (v) {
            final k = v.round();
            if (k != hzIdx) {
              Sfx.tick();
              t.update(() => t.hz = hzOpts[k]);
            }
          }),
          SliderRow(
              Icons.videogame_asset_rounded,
              'الإطارات المستهدفة (FPS)',
              '${t.fps} FPS',
              'تُطبَّق عبر Game Mode في أندرويد 13+ وتؤثر على الألعاب التي تدعمه.',
              fIdx.toDouble(),
              0,
              (fpsOpts.length - 1).toDouble(),
              fpsOpts.length - 1, (v) {
            final k = v.round();
            if (k != fIdx) {
              Sfx.tick();
              t.update(() => t.fps = fpsOpts[k]);
            }
          }),
          SliderRow(
              Icons.hd_rounded,
              'دقة العرض',
              '${(t.scale * 100).round()}%',
              'خفضها لرفع الإطارات وتقليل الحرارة (تُطبَّق على اللعبة عبر Game Mode).',
              t.scale,
              0.5,
              1.0,
              10, (v) {
            final s = (v * 20).round() / 20;
            if (s != t.scale) {
              Sfx.tick();
              t.update(() => t.scale = s);
            }
          }),
          SliderRow(
              Icons.animation_rounded,
              'سرعة أنيميشن النظام',
              animOpts[aIdx] == 0 ? 'إيقاف' : '${animOpts[aIdx]}x',
              'تقليلها يجعل الواجهة أسرع وأخف على المعالج.',
              aIdx.toDouble(),
              0,
              (animOpts.length - 1).toDouble(),
              animOpts.length - 1, (v) {
            final k = v.round();
            if (k != aIdx) {
              Sfx.tick();
              t.update(() => t.anim = animOpts[k]);
            }
          }),
          const SizedBox(height: 6),
          const Sec('خيارات التسريع'),
          Tog(Icons.cleaning_services_rounded, 'إيقاف التطبيقات الخلفية',
              'يغلق التطبيقات المخبّأة ويحرّر الذاكرة', t.kill,
              (v) => t.update(() => t.kill = v)),
          Tog(Icons.delete_sweep_rounded, 'تنظيف الكاش',
              'يمسح ملفات الكاش المؤقتة لكل التطبيقات', t.trim,
              (v) => t.update(() => t.trim = v)),
          Tog(Icons.do_not_disturb_on_rounded, 'عدم الإزعاج أثناء اللعب',
              'يمنع الإشعارات من مقاطعتك', t.dnd,
              (v) => t.update(() => t.dnd = v)),
          Tog(Icons.bolt_rounded, 'وضع الأداء الثابت',
              'يعطّل توفير الطاقة ويثبّت الأداء إن كان جهازك يدعمه', t.perf,
              (v) => t.update(() => t.perf = v)),
          Tog(Icons.wifi_tethering_rounded, 'تسريع الـ DNS',
              'يستخدم DNS خاص سريع (Cloudflare) لتقليل زمن الاستجابة', t.dns,
              (v) => t.update(() => t.dns = v)),
          Tog(Icons.priority_high_rounded, 'رفع أولوية اللعبة',
              'يستثني اللعبة من توفير الطاقة (Doze) ويجعلها نشطة', t.prio,
              (v) => t.update(() => t.prio = v)),
          Tog(Icons.memory_rounded, 'ترجمة اللعبة (أبطأ)',
              'يترجم اللعبة مسبقاً لإقلاع أسرع — قد يستغرق دقائق', t.compile,
              (v) => t.update(() => t.compile = v)),
        ]);
      });
}

// ================= المراقبة =================

class MonitorPage extends StatelessWidget {
  const MonitorPage({super.key});
  @override
  Widget build(BuildContext c) => AnimatedBuilder(
        animation: Live.i,
        builder: (_, __) {
          final l = Live.i;
          final d = l.dev;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
            children: [
              Spark('حرارة البطارية', '${d.temp.toStringAsFixed(1)} °C',
                  l.tempH, tempColor(d.temp), minY: 20, maxY: 55),
              Spark('مستوى البطارية', d.battery < 0 ? '—' : '${d.battery}%',
                  l.batH, d.charging ? kGood : kCyan, minY: 0, maxY: 100),
              Spark('استهلاك الذاكرة', '${(d.ramUsed * 100).round()}%', l.ramH,
                  kBlue, minY: 0, maxY: 100),
              Spark('زمن الاستجابة', l.ping < 0 ? '—' : '${l.ping} ms', l.pingH,
                  kOrange, minY: 0),
              const Sec('معلومات الجهاز'),
              Card2(
                  child: Column(children: [
                _kv('الطراز', d.model.isEmpty ? '—' : d.model),
                _kv('أندرويد', d.android.isEmpty ? '—' : '${d.android} (SDK ${d.sdk})'),
                _kv('الأنوية', d.cores > 0 ? '${d.cores}' : '—'),
                _kv('الذاكرة',
                    d.ramTotal > 0 ? '${gb(d.ramTotal - d.ramFree)} / ${gb(d.ramTotal)} GB' : '—'),
                _kv('التخزين',
                    d.storTotal > 0 ? '${gb(d.storFree)} GB فارغة من ${gb(d.storTotal)}' : '—'),
                _kv('جهد البطارية', d.voltage > 0 ? '${d.voltage} mV' : '—'),
                _kv('الشحن', d.charging ? 'يشحن ${d.currentMa} mA' : 'لا يشحن'),
                _kv('معدلات التحديث المدعومة',
                    d.rates.isEmpty ? '—' : d.rates.map((e) => '$e').join(' / ')),
              ])),
            ],
          );
        },
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Text(k, style: const TextStyle(color: kDim, fontSize: 11)),
          const Spacer(),
          Flexible(
              child: Text(v,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                      color: kText, fontSize: 11, fontWeight: FontWeight.w700))),
        ]),
      );
}

// ================= شاشة التنفيذ =================

class RunPage extends StatefulWidget {
  final GameApp? g;
  final bool launch;
  const RunPage({super.key, this.g, this.launch = false});
  @override
  State<RunPage> createState() => _RunPageState();
}

class _RunPageState extends State<RunPage> with SingleTickerProviderStateMixin {
  final List<StepRes> _res = <StepRes>[];
  String _cur = '';
  bool _done = false;
  int _l = 0; // 0 لم يُشغَّل، 1 تم، 2 فشل
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400))
      ..repeat(reverse: true);
    _run();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    Sfx.boost();
    final pkg = widget.g?.pkg ?? '';
    await Tune.i.run(pkg, Live.i.dev.rates, (t) {
      if (mounted) setState(() => _cur = t);
    }, (r) {
      if (mounted) {
        setState(() {
          _res.add(r);
          _cur = '';
        });
      }
    });
    if (!mounted) return;
    setState(() => _done = true);
    final good = _res.where((r) => r.ok).length;
    if (good > 0) {
      Sfx.success();
    } else {
      Sfx.error();
    }
    Live.i.refresh();
    if (widget.launch && pkg.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      final ok = await Bridge.launch(pkg);
      if (mounted) setState(() => _l = ok ? 1 : 2);
    }
  }

  @override
  Widget build(BuildContext c) {
    final g = widget.g;
    final good = _res.where((r) => r.ok).length;
    String title;
    if (!_done) {
      title = 'جاري تجهيز الجهاز…';
    } else if (widget.launch) {
      title = _l == 2 ? 'تعذّر تشغيل اللعبة' : 'جاري تشغيل ${g?.name ?? ''}';
    } else {
      title = 'اكتمل التحسين';
    }
    return Scaffold(
        body: Back(
            child: SafeArea(
                child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
      child: Column(children: [
        AnimatedBuilder(
            animation: _pulse,
            builder: (_, __) => Container(
                  width: 118,
                  height: 118,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: (_done ? kGood : kCyan)
                                .withOpacity(0.15 + 0.3 * _pulse.value),
                            blurRadius: 30 + 30 * _pulse.value,
                            spreadRadius: 2 + 6 * _pulse.value)
                      ]),
                  child: g != null
                      ? AppIcon(g.pkg, g.name, size: 80)
                      : const Icon(Icons.rocket_launch_rounded,
                          color: kCyan, size: 60),
                )),
        const SizedBox(height: 22),
        Text(title,
            style: const TextStyle(
                color: kText, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(
            _done
                ? 'نجحت $good من ${_res.length} خطوات'
                : (_cur.isEmpty ? '…' : _cur),
            style: const TextStyle(color: kDim, fontSize: 12)),
        const SizedBox(height: 18),
        Expanded(
            child: ListView(children: [
          for (final r in _res)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card2(
                  child: Row(children: [
                Icon(r.ok ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                    color: r.ok ? kGood : kWarn, size: 20),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(r.title,
                        style: const TextStyle(
                            color: kText, fontSize: 12, fontWeight: FontWeight.w700))),
                Text(r.note,
                    style: TextStyle(
                        color: r.ok ? kGood : kWarn,
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
              ])),
            ),
          if (_cur.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card2(
                  child: Row(children: [
                const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: kCyan)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(_cur,
                        style: const TextStyle(color: kText, fontSize: 12))),
              ])),
            ),
        ])),
        if (_done)
          Btn(widget.launch && _l == 1 ? 'رجوع' : 'تم', () => Navigator.pop(c),
              primary: true),
      ]),
    ))));
  }
}

// ================= الإعدادات والصلاحيات =================

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> with WidgetsBindingObserver {
  bool _ov = false, _ad = false;
  bool _fx = Sfx.enabled, _mu = Sfx.music, _hp = Sfx.haptic;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _r();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _r();
  }

  Future<void> _r() async {
    final a = await Bridge.overlay();
    final b = await Bridge.admin();
    await Live.i.refresh();
    if (!mounted) return;
    setState(() {
      _ov = a;
      _ad = b;
    });
  }

  Widget _perm(IconData i, String t, String s, bool? on, String btn, VoidCallback f) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Card2(
            child: Row(children: [
          Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                  color: on == true ? kGood.withOpacity(0.14) : kBlue.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(11)),
              child: Icon(i, size: 19, color: on == true ? kGood : kCyan)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t,
                style: const TextStyle(
                    color: kText, fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(s, style: const TextStyle(color: kDim, fontSize: 10)),
          ])),
          if (on == true)
            const Icon(Icons.check_circle_rounded, color: kGood, size: 24)
          else
            GestureDetector(
                onTap: () {
                  Sfx.tap();
                  f();
                },
                child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                        gradient: kGrad, borderRadius: BorderRadius.circular(10)),
                    child: Text(btn,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800)))),
        ])),
      );

  Widget _kv(String k, String v, Color col) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Text(k, style: const TextStyle(color: kDim, fontSize: 11)),
          const Spacer(),
          Text(v,
              style: TextStyle(color: col, fontSize: 11, fontWeight: FontWeight.w800)),
        ]),
      );

  @override
  Widget build(BuildContext c) => Scaffold(
          body: Back(
              child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
          children: [
            Row(children: [
              GestureDetector(
                  onTap: () {
                    Sfx.tap();
                    Navigator.pop(c);
                  },
                  child: const Icon(Icons.arrow_back_rounded, color: kText)),
              const SizedBox(width: 12),
              const Text('الإعدادات',
                  style: TextStyle(
                      color: kText, fontSize: 18, fontWeight: FontWeight.w900)),
            ]),
            const SizedBox(height: 18),
            const Sec('الصلاحيات'),
            const ShizukuCard(),
            const SizedBox(height: 10),
            _perm(Icons.layers_rounded, 'الرسم فوق التطبيقات',
                'للعناصر العائمة فوق اللعبة', _ov, 'منح', () async {
              await Bridge.reqOverlay();
            }),
            _perm(Icons.notifications_active_rounded, 'الإشعارات',
                'لإبقاء الخدمة شغّالة', null, 'فتح', () => Bridge.reqNotif()),
            _perm(Icons.battery_saver_rounded, 'استثناء البطارية',
                'يمنع النظام من إيقاف التطبيق', null, 'فتح', () => Bridge.reqBattery()),
            _perm(Icons.lock_rounded, 'الحماية من إلغاء التثبيت',
                'مدير الجهاز — يمنع الحذف بالخطأ', _ad, 'تفعيل', () async {
              await Bridge.reqAdmin();
            }),
            const SizedBox(height: 8),
            const Sec('الصوت والاهتزاز'),
            Tog(Icons.volume_up_rounded, 'المؤثرات الصوتية', 'أصوات الأزرار والنجاح والخطأ',
                _fx, (v) {
              Sfx.setEnabled(v);
              setState(() => _fx = v);
            }),
            Tog(Icons.music_note_rounded, 'موسيقى هادئة في الخلفية', 'مغلقة افتراضياً',
                _mu, (v) {
              Sfx.setMusic(v);
              setState(() => _mu = v);
            }),
            Tog(Icons.vibration_rounded, 'اهتزاز خفيف', 'عند تحريك الشرائط والأزرار',
                _hp, (v) {
              Sfx.setHaptic(v);
              setState(() => _hp = v);
            }),
            const SizedBox(height: 8),
            const Sec('تشخيص الاتصال'),
            AnimatedBuilder(
                animation: Live.i,
                builder: (_, __) {
                  final s = Live.i.sh;
                  return Card2(
                      child: Column(children: [
                    _kv('Shizuku مثبّت', s.installed ? 'نعم' : 'لا',
                        s.installed ? kGood : kBad),
                    _kv('Shizuku يعمل', s.running ? 'نعم' : 'لا',
                        s.running ? kGood : kBad),
                    _kv('الصلاحية', s.granted ? 'ممنوحة' : 'غير ممنوحة',
                        s.granted ? kGood : kWarn),
                    _kv('الوضع', s.running ? s.who : '—', kText),
                    _kv('إصدار الواجهة', s.version > 0 ? '${s.version}' : '—', kText),
                  ]));
                }),
            const SizedBox(height: 10),
            Btn('إعادة فحص الاتصال', () => _r()),
            const SizedBox(height: 8),
            Btn('استعادة إعدادات النظام الأصلية', () async {
              final r = await Tune.i.restore(Tune.i.cur?.pkg ?? '');
              if (!c.mounted) return;
              final ok = r.where((e) => e.ok).length;
              toast(c, 'تمت الاستعادة: $ok من ${r.length}', good: ok > 0);
            }),
            const SizedBox(height: 22),
            const Center(
                child: Text('Infinex 2.0',
                    style: TextStyle(color: kDim, fontSize: 10, letterSpacing: 2))),
          ],
        ),
      )));
}

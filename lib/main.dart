import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'engine.dart';
import 'screens.dart';

const kBg = Color(0xFF04060E);
const kCard = Color(0xFF0B1526);
const kBlue = Color(0xFF2E7BFF);
const kCyan = Color(0xFF00D2FF);
const kLine = Color(0x224D9CFF);
const kText = Color(0xFFE9F2FF);
const kDim = Color(0xFF7C93B8);
const kGood = Color(0xFF00FF9D);
const kWarn = Color(0xFFFFC23C);
const kOrange = Color(0xFFFF7A18);
const kBad = Color(0xFFFF4D5E);
const kGrad = LinearGradient(
    colors: [kBlue, kCyan], begin: Alignment.topLeft, end: Alignment.bottomRight);
const kFire = LinearGradient(
    colors: [Color(0xFFFF9A1F), Color(0xFFFF3D00)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: kBg,
  ));
  await Sfx.init();
  await Tune.i.load();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Infinex',
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: kBg,
          colorScheme: const ColorScheme.dark(primary: kBlue, secondary: kCyan),
          splashFactory: NoSplash.splashFactory,
        ),
        navigatorObservers: [_AimNav()],
        builder: (ctx, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: Stack(
            children: [
              Positioned.fill(child: child ?? const SizedBox.shrink()),
              Positioned.fill(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _AimNav.settingsOpen,
                  builder: (_, on, __) => on
                      ? Align(
                          alignment: Alignment.bottomLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12, bottom: 104),
                            child: SizedBox(width: 262, child: const AimTile()),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
        home: const Splash(),
      );
}

/// يفتح زر الوضع الفائق داخل شاشة الإعدادات فقط.
class _AimNav extends NavigatorObserver {
  static final ValueNotifier<bool> settingsOpen = ValueNotifier<bool>(false);

  void _eval(Route<dynamic>? r) {
    var v = false;
    final ctx = r?.navigator?.context ?? navigator?.context;
    if (ctx != null) {
      try {
        if (r is MaterialPageRoute) {
          v = r.builder(ctx) is SettingsPage;
        } else if (r is PageRouteBuilder) {
          v = r.pageBuilder(ctx, const AlwaysStoppedAnimation<double>(1),
                  const AlwaysStoppedAnimation<double>(1)) is
              SettingsPage;
        }
      } catch (_) {}
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      settingsOpen.value = v;
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _eval(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _eval(previousRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _eval(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _eval(newRoute);
}

// ---------- الشعار ----------

class LogoMark extends StatelessWidget {
  final double size;
  const LogoMark({super.key, this.size = 40});
  @override
  Widget build(BuildContext c) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.24),
        child: Image.asset('assets/img/logo.png',
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
                width: size,
                height: size,
                decoration: const BoxDecoration(gradient: kGrad),
                child: Icon(Icons.bolt_rounded,
                    color: Colors.white, size: size * 0.6))),
      );
}

// ---------- خلفية حروف F المتساقطة ----------

class _P {
  double x, y, sp, sz, rot, op, ph;
  final int kind;
  _P(this.x, this.y, this.sp, this.sz, this.rot, this.op, this.ph, this.kind);
}

class Falling extends StatefulWidget {
  final int n;
  const Falling({super.key, this.n = 18});
  @override
  State<Falling> createState() => _FallingState();
}

class _FallingState extends State<Falling> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final List<_P> _p;
  final _r = Random();
  double _tm = 0;

  @override
  void initState() {
    super.initState();
    _p = List.generate(
        widget.n,
        (_) => _P(
            _r.nextDouble(),
            _r.nextDouble(),
            0.01 + _r.nextDouble() * 0.025,
            18 + _r.nextDouble() * 30,
            _r.nextDouble() * 6.28,
            0.10 + _r.nextDouble() * 0.22,
            _r.nextDouble() * 6.28,
            _r.nextInt(3)));
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 1))
      ..addListener(() {
        _tm += 0.016;
        for (final q in _p) {
          q.y += q.sp * 0.02;
          q.rot += 0.01;
          if (q.y > 1.14) {
            q.y = -0.14;
            q.x = _r.nextDouble();
          }
        }
      })
      ..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => RepaintBoundary(
      child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _Painter(_p, _tm))));
}

class _Painter extends CustomPainter {
  final List<_P> ps;
  final double tm;
  _Painter(this.ps, this.tm);

  static const _white = Color(0xFFFFFFFF);
  static const _orange = Color(0xFFFF7A18);

  @override
  void paint(Canvas cv, Size s) {
    for (final p in ps) {
      cv.save();
      cv.translate(p.x * s.width, p.y * s.height);
      cv.rotate(sin(p.rot) * 0.16);
      if (p.kind == 2) {
        _glyph(cv, p, -p.sz * 0.55, _white);
        _glyph(cv, p, p.sz * 0.55, _orange);
      } else {
        _glyph(cv, p, 0, p.kind == 0 ? _white : _orange);
      }
      cv.restore();
    }
  }

  void _glyph(Canvas cv, _P p, double dx, Color col) {
    final h = p.sz;
    final w = h * 0.78;
    final x0 = dx - w / 2;
    final y0 = -h / 2;
    final st = w * 0.30;
    final th = h * 0.22;
    final my = h * 0.42;
    final mw = w * 0.78;
    final path = Path()
      ..moveTo(x0, y0)
      ..lineTo(x0 + w, y0)
      ..lineTo(x0 + w, y0 + th)
      ..lineTo(x0 + st, y0 + th)
      ..lineTo(x0 + st, y0 + my)
      ..lineTo(x0 + mw, y0 + my)
      ..lineTo(x0 + mw, y0 + my + th)
      ..lineTo(x0 + st, y0 + my + th)
      ..lineTo(x0 + st, y0 + h)
      ..lineTo(x0, y0 + h)
      ..close();

    final rect = Rect.fromLTWH(x0, y0, w, h * 1.45);
    final shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          col.withOpacity(p.op),
          col.withOpacity(p.op),
          col.withOpacity(p.op * 0.12)
        ],
        stops: const [0.0, 0.62, 1.0]).createShader(rect);

    final fill = Paint()
      ..shader = shader
      ..style = PaintingStyle.fill;
    final edge = Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * 0.05
      ..strokeJoin = StrokeJoin.round;
    cv.drawPath(path, fill);
    cv.drawPath(path, edge);

    final dw = h * 0.075;
    final dp = Paint()..color = col.withOpacity(p.op * 0.55);
    void drip(double cx, double yEdge, double base, double ph) {
      final l = h * (base + 0.10 * sin(tm * 1.7 + p.ph + ph));
      cv.drawRRect(
          RRect.fromLTRBR(cx - dw / 2, yEdge - 1, cx + dw / 2, yEdge + l,
              Radius.circular(dw / 2)),
          dp);
      cv.drawCircle(Offset(cx, yEdge + l + dw * 0.35), dw * 0.78, dp);
    }

    drip(x0 + st * 0.28, y0 + h, 0.20, 0.0);
    drip(x0 + st * 0.78, y0 + h, 0.34, 1.7);
    drip(x0 + st + (mw - st) * 0.55, y0 + my + th, 0.13, 3.1);
    drip(x0 + st + (w - st) * 0.80, y0 + th, 0.10, 4.6);
  }

  @override
  bool shouldRepaint(covariant _Painter o) => true;
}

class Back extends StatelessWidget {
  final Widget child;
  const Back({super.key, required this.child});
  @override
  Widget build(BuildContext c) => Stack(children: [
        const Positioned.fill(
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: RadialGradient(
                        center: Alignment(-0.6, -0.8),
                        radius: 1.5,
                        colors: [Color(0xFF0C1B36), kBg])))),
        const Positioned.fill(child: Falling()),
        Positioned.fill(child: child),
      ]);
}

// ---------- ويدجتس مشتركة ----------

class Btn extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final bool primary;
  const Btn(this.label, this.onTap, {super.key, this.primary = false});
  @override
  State<Btn> createState() => _BtnState();
}

class _BtnState extends State<Btn> {
  double _s = 1;
  @override
  Widget build(BuildContext c) => GestureDetector(
        onTapDown: (_) => setState(() => _s = 0.96),
        onTapUp: (_) => setState(() => _s = 1),
        onTapCancel: () => setState(() => _s = 1),
        onTap: () {
          Sfx.tap();
          Sfx.tick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _s,
          duration: const Duration(milliseconds: 110),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            decoration: BoxDecoration(
              gradient: widget.primary ? kGrad : null,
              color: widget.primary ? null : kCard.withOpacity(0.85),
              borderRadius: BorderRadius.circular(14),
              border:
                  Border.all(color: widget.primary ? Colors.transparent : kLine),
            ),
            child: Center(
              child: Text(widget.label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ),
          ),
        ),
      );
}

class Card2 extends StatelessWidget {
  final Widget child;
  const Card2({super.key, required this.child});
  @override
  Widget build(BuildContext c) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
            color: kCard.withOpacity(0.72),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kLine)),
        child: child,
      );
}

class Chip2 extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const Chip2(this.label, this.on, this.onTap, {super.key});
  @override
  Widget build(BuildContext c) => GestureDetector(
        onTap: () {
          Sfx.toggle();
          Sfx.tick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
              gradient: on ? kGrad : null,
              color: on ? null : kBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: on ? Colors.transparent : kLine)),
          child: Text(label,
              style: TextStyle(
                  color: on ? Colors.white : kDim,
                  fontSize: 11,
                  fontWeight: FontWeight.w800)),
        ),
      );
}

// ---------- مقدمة الدخول ----------

class _Star {
  final double cx, cy, z0, h;
  _Star(this.cx, this.cy, this.z0, this.h);
}

class _Twinkle {
  final double x, y, r, ph;
  _Twinkle(this.x, this.y, this.r, this.ph);
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final List<_Star> _stars;
  late final List<_Twinkle> _tw;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    final r = Random(7);
    _stars = List.generate(300, (_) {
      final a = r.nextDouble() * 2 * pi;
      return _Star(cos(a), sin(a), r.nextDouble(), r.nextDouble());
    });
    _tw = List.generate(
        90,
        (_) => _Twinkle(r.nextDouble(), r.nextDouble(),
            0.5 + r.nextDouble() * 1.0, r.nextDouble() * 6.28));
    Sfx.intro();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 6));
    _c.forward().whenComplete(_next);
  }

  Future<void> _next() async {
    if (_gone || !mounted) return;
    _gone = true;
    await Sfx.stopIntro();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, __, ___) => const AppShell(),
        transitionsBuilder: (_, a, __, ch) =>
            FadeTransition(opacity: a, child: ch)));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    return Scaffold(
      backgroundColor: kBg,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _next,
        child: AnimatedBuilder(
          animation: _c,
          builder: (ctx, _) {
            final t = _c.value;
            final lp = ((t - 0.60) / 0.20).clamp(0.0, 1.0).toDouble();
            final tp = ((t - 0.72) / 0.14).clamp(0.0, 1.0).toDouble();
            final gp = ((t - 0.82) / 0.12).clamp(0.0, 1.0).toDouble();
            final sc = 0.55 + 0.45 * Curves.easeOutBack.transform(lp);
            return Stack(children: [
              Positioned.fill(
                  child: CustomPaint(painter: _WarpPainter(t, _stars, _tw))),
              Center(
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Opacity(
                        opacity: lp,
                        child: Transform.scale(
                          scale: sc,
                          child: Container(
                            decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(40),
                                boxShadow: [
                                  BoxShadow(
                                      color: kCyan.withOpacity(0.55 * lp),
                                      blurRadius: 60 * lp,
                                      spreadRadius: 4 * lp)
                                ]),
                            child: const LogoMark(size: 150),
                          ),
                        ),
                      ),
                      const SizedBox(height: 26),
                      Opacity(
                        opacity: tp,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - tp)),
                          child: ShaderMask(
                            shaderCallback: (r) => kGrad.createShader(r),
                            child: const Text('Infinex',
                                style: TextStyle(
                                    fontSize: 46,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 6,
                                    color: Colors.white,
                                    height: 1)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Opacity(
                        opacity: gp,
                        child: const Text('GAME BOOSTER',
                            style: TextStyle(
                                color: kDim,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 5)),
                      ),
                    ]),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _WarpPainter extends CustomPainter {
  final double t;
  final List<_Star> stars;
  final List<_Twinkle> tw;
  _WarpPainter(this.t, this.stars, this.tw);

  static double _v(double t) {
    if (t < 0.33) return 0.15;
    if (t < 0.60) {
      final u = (t - 0.33) / 0.27;
      return 0.15 + 3.85 * u * u;
    }
    return 0.2 + 3.8 * exp(-(t - 0.6) * 14);
  }

  static double _dist(double t) {
    if (t <= 0.33) return 0.15 * t;
    if (t <= 0.60) {
      final u = (t - 0.33) / 0.27;
      return 0.0495 + 0.27 * (0.15 * u + 1.2833 * u * u * u);
    }
    final w = t - 0.6;
    return 0.4365 + 0.2 * w + 0.2714 * (1 - exp(-14 * w));
  }

  @override
  void paint(Canvas cv, Size s) {
    final c = Offset(s.width / 2, s.height * 0.46);
    final maxR = sqrt(s.width * s.width + s.height * s.height) * 0.6;
    final rect = Offset.zero & s;
    final sp = _v(t);
    final k = (sp / 4.0).clamp(0.0, 1.0).toDouble();

    cv.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
              center: const Alignment(0, -0.08),
              radius: 1.1,
              colors: [
                Color.lerp(const Color(0xFF0C1C4A), const Color(0xFF1A3C9A), k)!,
                const Color(0xFF03040C)
              ]).createShader(rect));

    final tp = Paint();
    for (final q in tw) {
      final a = (0.25 + 0.55 * sin(t * 40 + q.ph).abs()) * (1 - k * 0.7);
      tp.color = Colors.white.withOpacity(a.clamp(0.0, 1.0).toDouble());
      cv.drawCircle(Offset(q.x * s.width, q.y * s.height), q.r, tp);
    }

    final d = _dist(t);
    final trail = 0.012 + sp * 0.04;
    final lp = Paint()..strokeCap = StrokeCap.round;
    for (final st in stars) {
      var z = (st.z0 - d) % 1.0;
      if (z < 0) z += 1.0;
      final z2 = min(1.0, z + trail);
      final r1 = pow(1 - z, 1.7).toDouble() * maxR;
      final r2 = pow(1 - z2, 1.7).toDouble() * maxR;
      final dir = Offset(st.cx, st.cy);
      final p1 = c + dir * r1;
      final p2 = c + dir * r2;
      final a = pow(1 - z, 1.1).toDouble().clamp(0.0, 1.0).toDouble();
      final col = Color.lerp(Colors.white, kCyan,
          (k * 0.8 + st.h * 0.3).clamp(0.0, 1.0).toDouble())!;
      lp.color = col.withOpacity(a);
      lp.strokeWidth = (0.7 + 2.0 * (1 - z)) * (1 + k * 0.6);
      cv.drawLine(p2, p1, lp);
    }

    if (t >= 0.60 && t <= 0.88) {
      final pr = (t - 0.60) / 0.28;
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * (1 - pr) + 0.5
        ..color = kCyan.withOpacity((1 - pr).clamp(0.0, 1.0).toDouble() * 0.8);
      cv.drawCircle(c, pr * maxR * 0.9, ring);
    }

    double fl = 0;
    if (t >= 0.58 && t < 0.60) {
      fl = (t - 0.58) / 0.02;
    } else if (t >= 0.60) {
      fl = max(0.0, 1 - (t - 0.60) / 0.10);
    }
    if (fl > 0) {
      cv.drawRect(rect, Paint()..color = Colors.white.withOpacity(fl * 0.9));
    }

    cv.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
              radius: 0.95,
              colors: [Colors.transparent, Colors.black.withOpacity(0.55)],
              stops: const [0.55, 1.0]).createShader(rect));
  }

  @override
  bool shouldRepaint(covariant _WarpPainter o) => o.t != t;
}

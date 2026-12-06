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
const kGrad = LinearGradient(
    colors: [kBlue, kCyan], begin: Alignment.topLeft, end: Alignment.bottomRight);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: kBg,
  ));
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: kBg,
          colorScheme: const ColorScheme.dark(primary: kBlue, secondary: kCyan),
          splashFactory: NoSplash.splashFactory,
        ),
        home: const Splash(),
      );
}

// ---------- background ----------

class _P {
  double x, y, sp, sz, rot, op;
  final String ch;
  _P(this.x, this.y, this.sp, this.sz, this.rot, this.op, this.ch);
}

class Falling extends StatefulWidget {
  final int n;
  const Falling({super.key, this.n = 26});
  @override
  State<Falling> createState() => _FallingState();
}

class _FallingState extends State<Falling>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final List<_P> _p;
  final _r = Random();
  @override
  void initState() {
    super.initState();
    _p = List.generate(
        widget.n,
        (_) => _P(_r.nextDouble(), _r.nextDouble(), 0.01 + _r.nextDouble() * 0.03,
            9 + _r.nextDouble() * 22, _r.nextDouble() * 6.28,
            0.04 + _r.nextDouble() * 0.15, ['F', 'X', 'FF'][_r.nextInt(3)]));
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 1))
      ..addListener(() {
        for (final q in _p) {
          q.y += q.sp * 0.02;
          q.rot += 0.004;
          if (q.y > 1.1) {
            q.y = -0.1;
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
  Widget build(BuildContext c) => AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(painter: _Painter(_p)));
}

class _Painter extends CustomPainter {
  final List<_P> ps;
  _Painter(this.ps);
  @override
  void paint(Canvas cv, Size s) {
    for (final p in ps) {
      final tp = TextPainter(
          text: TextSpan(
              text: p.ch,
              style: TextStyle(
                  fontSize: p.sz,
                  fontWeight: FontWeight.w900,
                  color: kCyan.withOpacity(p.op))),
          textDirection: TextDirection.ltr)
        ..layout();
      cv.save();
      cv.translate(p.x * s.width, p.y * s.height);
      cv.rotate(p.rot);
      tp.paint(cv, Offset(-tp.width / 2, -tp.height / 2));
      cv.restore();
    }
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

// ---------- shared widgets ----------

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

// ---------- splash ----------

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override
  void initState() {
    super.initState();
    Sfx.boot();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2400))
      ..forward();
    _go();
  }

  Future<void> _go() async {
    await Future.delayed(const Duration(milliseconds: 3000));
    if (!mounted) return;
    final d = await Store.onboarded();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, __, ___) => d ? const Home() : const Perms(),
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
    final a = CurvedAnimation(
        parent: _c, curve: const Interval(0, 0.6, curve: Curves.easeOutCubic));
    return Scaffold(
        body: Back(
            child: Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        AnimatedBuilder(
            animation: a,
            builder: (_, __) => Opacity(
                  opacity: a.value.clamp(0, 1),
                  child: Transform.scale(
                    scale: 0.75 + a.value * 0.25,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 30, vertical: 16),
                      decoration: BoxDecoration(boxShadow: [
                        BoxShadow(
                            color: kBlue.withOpacity(0.5 * a.value),
                            blurRadius: 60 * a.value,
                            spreadRadius: 6 * a.value)
                      ]),
                      child: ShaderMask(
                        shaderCallback: (r) => kGrad.createShader(r),
                        child: const Text('infinex',
                            style: TextStyle(
                                fontSize: 54,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -2.5,
                                color: Colors.white,
                                height: 1)),
                      ),
                    ),
                  ),
                )),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
              border: Border.all(color: kCyan.withOpacity(0.5)),
              borderRadius: BorderRadius.circular(8)),
          child: const Text('HOT 60 PRO',
              style: TextStyle(
                  color: kCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3)),
        ),
        const SizedBox(height: 44),
        SizedBox(
            width: 140,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => LinearProgressIndicator(
                      value: _c.value,
                      minHeight: 2.5,
                      backgroundColor: kLine,
                      valueColor: const AlwaysStoppedAnimation(kCyan))),
            )),
      ]),
    )));
  }
}

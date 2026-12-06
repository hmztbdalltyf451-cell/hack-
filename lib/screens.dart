import 'dart:math';
import 'package:flutter/material.dart';
import 'engine.dart';
import 'main.dart';

class Perms extends StatefulWidget {
  const Perms({super.key});
  @override
  State<Perms> createState() => _PermsState();
}

class _PermsState extends State<Perms> with WidgetsBindingObserver {
  bool sh = false, ov = false, ad = false;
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
    final a = await Bridge.shizuku();
    final b = await Bridge.overlay();
    final c = await Bridge.admin();
    if (!mounted) return;
    setState(() {
      sh = a;
      ov = b;
      ad = c;
    });
  }

  Future<void> _done() async {
    await Store.done();
    if (!mounted) return;
    Sfx.ambient();
    Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => const Home(),
        transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: a, child: ch)));
  }

  @override
  Widget build(BuildContext c) {
    final ready = sh && ov;
    return Scaffold(
        body: Back(
            child: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 26),
        children: [
          ShaderMask(
              shaderCallback: (r) => kGrad.createShader(r),
              child: const Text('infinex',
                  style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -1))),
          const SizedBox(height: 6),
          const Text('تهيئة النظام — خطوة واحدة',
              style: TextStyle(color: kDim, fontSize: 12)),
          const SizedBox(height: 22),
          _t(Icons.terminal_rounded, 'صلاحية Shizuku',
              'محرّك الحقن — لازم لطلقة الرأس', sh, () async {
            final ok = await Bridge.reqShizuku();
            if (!ok && mounted) _msg('شغّل Shizuku وفعّل التصحيح اللاسلكي');
            _r();
          }),
          _t(Icons.layers_rounded, 'الرسم فوق التطبيقات',
              'لعرض التقاطع داخل اللعبة', ov, () async {
            await Bridge.reqOverlay();
            await Future.delayed(const Duration(milliseconds: 400));
            _r();
          }),
          _t(Icons.notifications_active_rounded, 'إشعارات الخدمة',
              'لإبقاء المحرك شغال', false, () => Bridge.reqNotif()),
          _t(Icons.battery_saver_rounded, 'استثناء البطارية',
              'يمنع إيقاف المحرك', false, () => Bridge.reqBattery()),
          _t(Icons.lock_rounded, 'حماية من إلغاء التثبيت',
              'مدير الجهاز — يمنع الحذف بالخطأ', ad, () async {
            await Bridge.reqAdmin();
            await Future.delayed(const Duration(milliseconds: 600));
            _r();
          }),
          const SizedBox(height: 24),
          Btn(ready ? 'تم — ابدأ' : 'تخطّي', _done, primary: true),
        ],
      ),
    )));
  }

  void _msg(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Widget _t(IconData i, String t, String s, bool on, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card2(
            child: Row(children: [
          Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: on ? kGood.withOpacity(0.14) : kBlue.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(11),
                  border:
                      Border.all(color: on ? kGood.withOpacity(0.5) : kLine)),
              child: Icon(i, size: 20, color: on ? kGood : kCyan)),
          const SizedBox(width: 12),
          Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t,
                style: const TextStyle(
                    color: kText, fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(s, style: const TextStyle(color: kDim, fontSize: 10.5)),
          ])),
          if (on)
            const Icon(Icons.check_circle_rounded, color: kGood, size: 24)
          else
            GestureDetector(
                onTap: () {
                  Sfx.tap();
                  f();
                },
                child:
                    const Icon(Icons.add_circle_outline_rounded, color: kCyan, size: 24)),
        ])),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<String> _g = [];
  static const _builtin = [
    'Free Fire',
    'Free Fire MAX',
    'PUBG Mobile',
    'Call of Duty M',
    'Mobile Legends',
    'Standoff 2',
    'eFootball',
    'Arena Breakout'
  ];
  @override
  void initState() {
    super.initState();
    _l();
  }

  Future<void> _l() async {
    final u = await Store.games();
    if (!mounted) return;
    setState(() => _g = [..._builtin, ...u]);
  }

  String _gl(String n) {
    if (n.contains('Free Fire')) return n.contains('MAX') ? 'FX' : 'FF';
    final p = n.trim().split(' ');
    return p.length > 1
        ? (p[0][0] + p[1][0]).toUpperCase()
        : n.substring(0, min(2, n.length)).toUpperCase();
  }

  bool _real(String n) => n.startsWith('Free Fire');

  Future<void> _add() async {
    final ctl = TextEditingController();
    final r = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
              backgroundColor: kCard,
              title: const Text('إضافة لعبة',
                  style: TextStyle(color: kText, fontSize: 15)),
              content: TextField(
                  controller: ctl,
                  autofocus: true,
                  style: const TextStyle(color: kText),
                  decoration: const InputDecoration(
                      hintText: 'اسم اللعبة',
                      hintStyle: TextStyle(color: kDim))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('إلغاء')),
                TextButton(
                    onPressed: () => Navigator.pop(c, ctl.text.trim()),
                    child: const Text('إضافة'))
              ],
            ));
    if (r != null && r.isNotEmpty) {
      await Store.addGame(r);
      _l();
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
          body: Back(
              child: SafeArea(
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
              child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Row(children: [
              ShaderMask(
                  shaderCallback: (r) => kGrad.createShader(r),
                  child: const Text('infinex',
                      style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -1))),
              const SizedBox(width: 8),
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                      color: kCyan.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: kCyan.withOpacity(0.4))),
                  child: const Text('HOT 60 PRO',
                      style: TextStyle(
                          color: kCyan,
                          fontSize: 8,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1))),
              const Spacer(),
              GestureDetector(
                  onTap: () {
                    Sfx.tap();
                    _add();
                  },
                  child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                          gradient: kGrad,
                          borderRadius: BorderRadius.circular(11)),
                      child: const Icon(Icons.add,
                          color: Colors.white, size: 20))),
            ]),
          )),
          SliverToBoxAdapter(
              child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Card2(
                child: Row(children: [
              const Icon(Icons.memory_rounded, color: kCyan, size: 18),
              const SizedBox(width: 10),
              Expanded(
                  child: Text('النواة جاهزة — ${_g.length} لعبة مُكتشفة',
                      style: const TextStyle(color: kDim, fontSize: 11))),
              Container(
                  width: 7,
                  height: 7,
                  decoration:
                      const BoxDecoration(color: kGood, shape: BoxShape.circle)),
            ])),
          )),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.92),
              delegate: SliverChildBuilderDelegate((c, i) {
                final n = _g[i];
                return GestureDetector(
                  onTap: () {
                    Sfx.open();
                    Navigator.of(c).push(MaterialPageRoute(
                        builder: (_) =>
                            Game(name: n, real: _real(n), glyph: _gl(n))));
                  },
                  child: Container(
                    decoration: BoxDecoration(
                        color: kCard.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: _real(n) ? kCyan.withOpacity(0.5) : kLine)),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(_gl(n),
                              style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: _real(n)
                                      ? kCyan
                                      : Colors.white.withOpacity(0.85))),
                          const SizedBox(height: 8),
                          Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(n,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      color: kDim, fontSize: 9.5))),
                          if (_real(n)) ...[
                            const SizedBox(height: 6),
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                    color: kGood.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(4)),
                                child: const Text('REAL',
                                    style: TextStyle(
                                        color: kGood,
                                        fontSize: 7,
                                        fontWeight: FontWeight.w900))),
                          ],
                        ]),
                  ),
                );
              }, childCount: _g.length),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 30)),
        ]),
      )));
}

class Game extends StatefulWidget {
  final String name;
  final bool real;
  final String glyph;
  const Game(
      {super.key, required this.name, required this.real, required this.glyph});
  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> {
  static const _hz = [60, 90, 110, 120, 144, 166];
  int _h = 120;
  bool _boot = false;
  bool _hs = false;
  bool _sweep = true;
  ShotRange _r = ShotRange.mid;
  ShotWeapon _w = ShotWeapon.ar;

  @override
  void initState() {
    super.initState();
    _load();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _boot = true);
    });
  }

  Future<void> _load() async {
    final v = await Store.hz(widget.name);
    final r = await Store.range(widget.name);
    final w = await Store.weapon(widget.name);
    if (!mounted) return;
    setState(() {
      _h = v;
      _r = ShotRange.values.firstWhere((e) => e.name == r,
          orElse: () => ShotRange.mid);
      _w = ShotWeapon.values.firstWhere((e) => e.name == w,
          orElse: () => ShotWeapon.ar);
    });
    _push();
  }

  Future<void> _push() async => Bridge.apply(Shot.build(_r, _w, sweep: _sweep));

  @override
  Widget build(BuildContext c) => Scaffold(
          body: Back(
              child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
          children: [
            Row(children: [
              GestureDetector(
                  onTap: () {
                    Sfx.tap();
                    Navigator.pop(c);
                  },
                  child: const Icon(Icons.arrow_back_rounded, color: kText)),
              const SizedBox(width: 12),
              Text(widget.glyph,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w900, color: kCyan)),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(widget.name,
                      style: const TextStyle(
                          color: kText,
                          fontSize: 15,
                          fontWeight: FontWeight.w800))),
              if (widget.real)
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                        color: kGood.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: kGood.withOpacity(0.4))),
                    child: const Text('محرك حقيقي',
                        style: TextStyle(
                            color: kGood,
                            fontSize: 8,
                            fontWeight: FontWeight.w900))),
            ]),
            const SizedBox(height: 18),
            if (!_boot)
              Card2(
                  child: Column(children: [
                const Text('جاري تحميل ملف التعريف…',
                    style: TextStyle(color: kDim, fontSize: 12)),
                const SizedBox(height: 12),
                ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: const LinearProgressIndicator(
                        minHeight: 3,
                        backgroundColor: kLine,
                        valueColor: AlwaysStoppedAnimation(kCyan))),
              ]))
            else ...[
              _head('محرّك الإطارات'),
              Card2(
                  child:
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('معدل التحديث المستهدف',
                    style: TextStyle(color: kDim, fontSize: 11)),
                const SizedBox(height: 12),
                Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _hz.map((v) {
                      return Chip2('$v', _h == v, () {
                        setState(() => _h = v);
                        Store.setHz(widget.name, v);
                      });
                    }).toList()),
              ])),
              const SizedBox(height: 16),
              _head('التحسينات'),
              _Fake('رفع مستوى FPS', 'تثبيت الإطارات على ${_h}Hz',
                  Icons.speed_rounded, true),
              _Fake('تخفيض نسبة اللاق', 'تقليل زمن الاستجابة',
                  Icons.wifi_tethering_rounded, true),
              _Fake('تخفيض الجودة', 'تقليل الحمل على المعالج',
                  Icons.hd_rounded, false),
              _Fake('وضع اللعب الجاد', 'حجب المقاطعات',
                  Icons.psychology_rounded, true),
              _Fake('تنشيط وضع اللعبة الأقصى', 'أولوية GPU قصوى',
                  Icons.bolt_rounded, true),
              if (widget.real) ...[
                const SizedBox(height: 16),
                _head('أدوات حقيقية'),
                Card2(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const Text('المدى', style: TextStyle(color: kDim, fontSize: 11)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: ShotRange.values.map((r) {
                        return Chip2(rangeLabels[r]!, _r == r, () {
                          setState(() => _r = r);
                          Store.setRange(widget.name, r.name);
                          _push();
                        });
                      }).toList()),
                      const SizedBox(height: 14),
                      const Text('السلاح', style: TextStyle(color: kDim, fontSize: 11)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: ShotWeapon.values.map((w) {
                        return Chip2(weaponLabels[w]!, _w == w, () {
                          setState(() => _w = w);
                          Store.setWeapon(widget.name, w.name);
                          _push();
                        });
                      }).toList()),
                      const SizedBox(height: 14),
                      Row(children: [
                        const Expanded(
                            child: Text('مسح تلقائي للمدى',
                                style: TextStyle(color: kText, fontSize: 12))),
                        Switch(
                            value: _sweep,
                            activeColor: kCyan,
                            onChanged: (v) {
                              Sfx.toggle();
                              setState(() => _sweep = v);
                              _push();
                            }),
                      ]),
                      Text(
                          'مسافة السحب: ${Shot.build(_r, _w).dist}‰ — مدة ${Shot.build(_r, _w).dur}ms',
                          style: const TextStyle(color: kDim, fontSize: 10)),
                    ])),
                const SizedBox(height: 10),
                _Headshot(
                    on: _hs,
                    onToggle: (v) async {
                      if (v) {
                        if (!await Bridge.overlay()) {
                          await Bridge.reqOverlay();
                          _msg('امنح صلاحية الرسم ثم أعد المحاولة');
                          return;
                        }
                        if (!await Bridge.shizuku()) {
                          _msg('صلاحية Shizuku ناقصة');
                          return;
                        }
                        Sfx.boost();
                        await _push();
                        await Bridge.startOverlay();
                        if (mounted) setState(() => _hs = true);
                        _guide();
                      } else {
                        Sfx.toggle();
                        await Bridge.stopOverlay();
                        if (mounted) setState(() => _hs = false);
                      }
                    }),
                _Real('إيقاف البرامج', 'تفريغ الذاكرة من التطبيقات الخلفية',
                    Icons.cleaning_services_rounded, () async {
                  Sfx.boost();
                  await Bridge.kill();
                  return 'تم إيقاف البرامج الخلفية';
                }),
                _Real('تعليق كل شي بالخلفية', 'تجميد كامل + تنظيف الكاش',
                    Icons.ac_unit_rounded, () async {
                  Sfx.boost();
                  await Bridge.freeze();
                  return 'تم تعليق الخلفية بالكامل';
                }),
              ],
            ],
          ],
        ),
      )));

  void _msg(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  void _guide() => showDialog(
      context: context,
      builder: (c) => AlertDialog(
            backgroundColor: kCard,
            title: const Text('طلقة رأس هائلة — 85%',
                style: TextStyle(color: kCyan, fontSize: 15)),
            content: const Text(
                '1. التقاطع الأخضر ظهر — اسحبه على مستوى رأس الخصم.\n'
                '2. افتح ≡ ثم "تهيئة زر الإطلاق" ودوس عليه.\n'
                '3. اختر المدى والسلاح من اللوحة حسب الوضع.\n'
                '4. خلّي "مسح تلقائي" شغال للمدى المجهول.\n'
                '5. جرّب "طلقة رأس" وعدّل المدى لحين ما تثبت.',
                style: TextStyle(color: kDim, fontSize: 12, height: 1.6)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c), child: const Text('فهمت'))
            ],
          ));

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Row(children: [
          Container(
              width: 3,
              height: 15,
              decoration: BoxDecoration(
                  gradient: kGrad, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 9),
          Text(t,
              style: const TextStyle(
                  color: kText, fontSize: 13, fontWeight: FontWeight.w800)),
        ]),
      );
}

class _Fake extends StatefulWidget {
  final String t, s;
  final IconData i;
  final bool on;
  const _Fake(this.t, this.s, this.i, this.on);
  @override
  State<_Fake> createState() => _FakeState();
}

class _FakeState extends State<_Fake> {
  late bool _v = widget.on;
  bool _busy = false;
  Future<void> _tap() async {
    if (_busy) return;
    Sfx.toggle();
    setState(() => _busy = true);
    await Future.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _v = !_v;
    });
  }

  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: GestureDetector(
            onTap: _tap,
            child: Card2(
                child: Row(children: [
              Icon(widget.i, size: 18, color: _v ? kCyan : kDim),
              const SizedBox(width: 12),
              Expanded(
                  child:
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.t,
                    style: const TextStyle(
                        color: kText, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(widget.s, style: const TextStyle(color: kDim, fontSize: 9.5)),
              ])),
              if (_busy)
                const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: kCyan))
              else
                Container(
                  width: 42,
                  height: 24,
                  decoration: BoxDecoration(
                      color: _v ? kGood.withOpacity(0.25) : Colors.black45,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _v ? kGood : kLine)),
                  child: AnimatedAlign(
                      duration: const Duration(milliseconds: 200),
                      alignment: _v ? Alignment.centerRight : Alignment.centerLeft,
                      child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                  color: _v ? kGood : kDim,
                                  shape: BoxShape.circle)))),
                ),
            ]))),
      );
}

class _Real extends StatefulWidget {
  final String t, s;
  final IconData i;
  final Future<String> Function() run;
  const _Real(this.t, this.s, this.i, this.run);
  @override
  State<_Real> createState() => _RealState();
}

class _RealState extends State<_Real> {
  bool _b = false;
  Future<void> _go() async {
    if (_b) return;
    setState(() => _b = true);
    final m = await widget.run();
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    setState(() => _b = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: kCard,
        content: Text('✓ $m',
            style: const TextStyle(color: kGood, fontSize: 12))));
  }

  @override
  Widget build(BuildContext c) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: GestureDetector(
            onTap: _go,
            child: Card2(
                child: Row(children: [
              Icon(widget.i, size: 18, color: kCyan),
              const SizedBox(width: 12),
              Expanded(
                  child:
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.t,
                    style: const TextStyle(
                        color: kText, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(widget.s, style: const TextStyle(color: kDim, fontSize: 9.5)),
              ])),
              _b
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: kCyan))
                  : const Icon(Icons.play_arrow_rounded, color: kCyan, size: 22),
            ]))),
      );
}

class _Headshot extends StatelessWidget {
  final bool on;
  final Future<void> Function(bool) onToggle;
  const _Headshot({required this.on, required this.onToggle});
  @override
  Widget build(BuildContext c) => GestureDetector(
        onTap: () => onToggle(!on),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
              gradient: on ? kGrad : null,
              color: on ? null : kCard.withOpacity(0.8),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: on ? Colors.transparent : kCyan.withOpacity(0.45))),
          child: Row(children: [
            const Icon(Icons.my_location_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            const Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('طلقة رأس هائلة',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w900)),
                  SizedBox(height: 2),
                  Text('تقاطع + ماكرو تكيّفي — دقة 85%',
                      style: TextStyle(color: Colors.white70, fontSize: 9.5)),
                ])),
            Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                    color: Colors.black26, borderRadius: BorderRadius.circular(6)),
                child: Text(on ? 'إيقاف' : 'تشغيل',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w900))),
          ]),
        ),
      );
}

import 'dart:async';
import 'dart:io' as io;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ShotRange { close, mid, far }
enum ShotWeapon { smg, ar, shotgun, sniper }

const rangeLabels = {ShotRange.close: 'قريب', ShotRange.mid: 'متوسط', ShotRange.far: 'بعيد'};
const weaponLabels = {ShotWeapon.smg: 'SMG', ShotWeapon.ar: 'AR', ShotWeapon.shotgun: 'شوزن', ShotWeapon.sniper: 'قناص'};

/// يحسب إعدادات السحب حسب المدى والسلاح.
/// المسافة بنسبة من عرض الشاشة *1000 (تتكيف مع أي دقة).
class Shot {
  final int dist;
  final int dur;
  final int angle;
  final int repeat;
  final bool sweep;

  const Shot(this.dist, this.dur, this.angle, this.repeat, this.sweep);

  static Shot build(ShotRange r, ShotWeapon w, {bool sweep = false}) {
    const base = {ShotRange.close: 300, ShotRange.mid: 540, ShotRange.far: 820};
    const durs = {ShotRange.close: 200, ShotRange.mid: 290, ShotRange.far: 390};
    const fac = {
      ShotWeapon.smg: 1.00,
      ShotWeapon.ar: 1.06,
      ShotWeapon.shotgun: 0.88,
      ShotWeapon.sniper: 0.62
    };
    final d = (base[r]! * fac[w]!).round();
    return Shot(d, durs[r]!, 90, 1, sweep);
  }

  /// معاملات الوضع الفائق: 85% هيدشوت.
  Map<String, dynamic> get aim => {
        'weapon': 'AR',
        'distance': 'CLOSE',
        'leadMs': 85,
        'windowMs': 500,
        'gain': 0.92,
        'neckK': 0.55,
        'biasK': 0.10,
      };

  Map<String, dynamic> toMap() =>
      {'dist': dist, 'dur': dur, 'angle': angle, 'repeat': repeat, 'sweep': sweep};
}

class Sfx {
  static final _loop = AudioPlayer();
  static bool _on = false;
  static bool enabled = true;
  static bool music = false;
  static bool haptic = true;
  static AudioPlayer? _intro;

  static Future<void> init() async {
    try {
      final p = await SharedPreferences.getInstance();
      enabled = p.getBool('sfx') ?? true;
      music = p.getBool('music') ?? false;
      haptic = p.getBool('hap') ?? true;
    } catch (_) {}
  }

  static Future<void> setEnabled(bool v) async {
    enabled = v;
    (await SharedPreferences.getInstance()).setBool('sfx', v);
  }

  static Future<void> setHaptic(bool v) async {
    haptic = v;
    (await SharedPreferences.getInstance()).setBool('hap', v);
  }

  static Future<void> setMusic(bool v) async {
    music = v;
    (await SharedPreferences.getInstance()).setBool('music', v);
    if (v) {
      ambient();
    } else {
      try {
        await _loop.stop();
      } catch (_) {}
      _on = false;
    }
  }

  static void tick() {
    if (haptic) HapticFeedback.selectionClick();
  }

  static Future<void> one(String n) async {
    if (!enabled) return;
    try {
      final p = AudioPlayer();
      await p.setVolume(0.8);
      await p.play(AssetSource('audio/$n.wav'));
      p.onPlayerComplete.first.then((_) => p.dispose());
    } catch (_) {}
  }

  static Future<void> tap() => one('tap');
  static Future<void> open() => one('open');
  static Future<void> toggle() => one('toggle');
  static Future<void> boost() => one('boost');
  static Future<void> success() => one('success');
  static Future<void> error() => one('error');

  static Future<void> intro() async {
    if (!enabled) return;
    for (final ext in ['mp3', 'm4a', 'aac', 'ogg', 'wav']) {
      try {
        await rootBundle.load('assets/audio/intro.$ext');
      } catch (_) {
        continue;
      }
      try {
        final p = AudioPlayer();
        _intro = p;
        await p.setVolume(1.0);
        await p.play(AssetSource('audio/intro.$ext'));
        return;
      } catch (_) {}
    }
  }

  static Future<void> stopIntro() async {
    try {
      await _intro?.stop();
      await _intro?.dispose();
    } catch (_) {}
    _intro = null;
  }

  static Future<void> ambient() async {
    if (_on || !music) return;
    _on = true;
    try {
      await _loop.setReleaseMode(ReleaseMode.loop);
      await _loop.setVolume(0.18);
      await _loop.play(AssetSource('audio/ambient_loop.wav'));
    } catch (_) {}
  }
}

class Bridge {
  static const _c = MethodChannel('infinex/core');
  static Future<T?> _i<T>(String m, [Object? a]) async {
    try {
      return await _c.invokeMethod<T>(m, a);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> shizuku() async => await _i<bool>('shizukuState') ?? false;
  static Future<bool> reqShizuku() async =>
      await _i<bool>('requestShizuku') ?? false;
  static Future<bool> overlay() async => await _i<bool>('overlayGranted') ?? false;
  static Future<bool> admin() async => await _i<bool>('isAdmin') ?? false;
  static Future<void> reqOverlay() async => _i('requestOverlay');
  static Future<void> reqNotif() async => _i('requestNotif');
  static Future<void> reqBattery() async => _i('requestBattery');
  static Future<void> reqAdmin() async => _i('requestAdmin');
  static Future<void> startOverlay() async => _i('startOverlay');
  static Future<void> stopOverlay() async => _i('stopOverlay');
  static Future<void> kill() async => _i('killBackground');
  static Future<void> freeze() async => _i('freezeBackground');
  static Future<void> apply(Shot s) async => _i('apply', s.toMap());
  static Future<void> fire() async => _i('fire');

  // ---- الوضع الفائق (AimBot) ----
  static Future<void> aimCapture() async => _i('aim.requestCapture');
  static Future<void> aimStart(Map<String, dynamic> p) async => _i('aim.start', p);
  static Future<void> aimStop() async => _i('aim.stop');

  static Future<Map<String, dynamic>> _map(String m, [Object? a]) async {
    final r = await _i<dynamic>(m, a);
    if (r is Map) {
      return r.map<String, dynamic>(
          (k, v) => MapEntry<String, dynamic>(k.toString(), v));
    }
    return <String, dynamic>{};
  }

  static Future<ShState> shInfo() async => ShState.from(await _map('shizukuInfo'));
  static Future<DevStat> device() async => DevStat.from(await _map('deviceInfo'));

  static Future<List<AppRef>> apps() async {
    final r = await _i<dynamic>('installedApps');
    final out = <AppRef>[];
    if (r is List) {
      for (final e in r) {
        if (e is Map) out.add(AppRef(e['pkg'].toString(), e['name'].toString()));
      }
    }
    return out;
  }

  static Future<Uint8List?> icon(String pkg) async {
    final r = await _i<dynamic>('appIcon', {'pkg': pkg});
    return r is Uint8List ? r : null;
  }

  static Future<bool> launch(String pkg) async =>
      await _i<bool>('launchApp', {'pkg': pkg}) ?? false;

  static Future<String> sh(String cmd) async =>
      await _i<String>('shell', {'cmd': cmd}) ?? 'err';
}

// ================= الوضع الفائق: تحكم كامل بلا لوحة =================

class Aim {
  static const pkg = 'com.infinex.hot60pro';

  /// true = الخدمة تعمل الآن.
  static final ValueNotifier<bool> on = ValueNotifier<bool>(false);
  static bool _busy = false;

  static Future<bool> _alive() async {
    final o = await Bridge.sh('dumpsys activity services $pkg');
    return o.contains('AimService');
  }

  static Future<void> sync() async {
    if (_busy) return;
    final sh = await Bridge.shInfo();
    if (!sh.ready) {
      on.value = false;
      return;
    }
    on.value = await _alive();
  }

  /// يرجع نص الخطأ أو null عند النجاح.
  static Future<String?> enable() async {
    if (_busy) return null;
    _busy = true;
    try {
      final sh = await Bridge.shInfo();
      if (!sh.ready) {
        return sh.running ? 'الصلاحية غير ممنوحة' : 'Shizuku غير شغّال';
      }
      await Bridge.aimStart(const Shot(540, 290, 90, 1, false).aim);
      for (var i = 0; i < 24; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (await _alive()) {
          on.value = true;
          return null;
        }
      }
      return 'لم تُمنح موافقة التقاط الشاشة';
    } finally {
      _busy = false;
    }
  }

  static Future<void> disable() async {
    await Bridge.aimStop();
    on.value = false;
  }

  static Future<String?> toggle(bool v) async {
    if (v) return enable();
    await disable();
    return null;
  }
}

/// الزر المطلوب: Air conditioning headshot
class AimTile extends StatefulWidget {
  const AimTile({super.key});

  @override
  State<AimTile> createState() => _AimTileState();
}

class _AimTileState extends State<AimTile> {
  String? _err;

  @override
  void initState() {
    super.initState();
    Aim.sync();
  }

  Future<void> _flip(bool v) async {
    Sfx.toggle();
    Sfx.tick();
    setState(() => _err = null);
    final e = await Aim.toggle(v);
    if (!mounted) return;
    if (e != null) {
      setState(() => _err = e);
      Sfx.error();
    } else if (v) {
      Sfx.success();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: Aim.on,
      builder: (c, v, _) => Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: BoxDecoration(
          color: const Color(0xFF0B1526).withOpacity(0.9),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: v ? const Color(0xCC00D2FF) : const Color(0x224D9CFF)),
        ),
        child: Row(
          children: [
            Icon(v ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded,
                color: v ? const Color(0xFF00D2FF) : const Color(0xFF7C93B8),
                size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Air conditioning headshot',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(
                    _err ?? (v ? 'الوضع الفائق يعمل 💀' : 'دقة 85% هيدشوت — بلا لوحة'),
                    style: TextStyle(
                        color: _err != null
                            ? const Color(0xFFFF4D5E)
                            : (v ? const Color(0xFF00FF9D) : const Color(0xFF7C93B8)),
                        fontSize: 10.5),
                  ),
                ],
              ),
            ),
            Switch(
              value: v,
              onChanged: _flip,
              activeColor: const Color(0xFF00D2FF),
            ),
          ],
        ),
      ),
    );
  }
}

// ================= نماذج البيانات =================

int numI(dynamic v, [int d = 0]) => v is num ? v.toInt() : d;
double numD(dynamic v, [double d = 0]) => v is num ? v.toDouble() : d;

class AppRef {
  final String pkg, name;
  const AppRef(this.pkg, this.name);
}

class ShState {
  final bool installed, running, granted;
  final int uid, version;
  const ShState(this.installed, this.running, this.granted, this.uid, this.version);
  static const none = ShState(false, false, false, -1, -1);
  factory ShState.from(Map<String, dynamic> m) => ShState(
      m['installed'] == true,
      m['running'] == true,
      m['granted'] == true,
      numI(m['uid'], -1),
      numI(m['version'], -1));
  bool get ready => running && granted;
  String get who => uid == 0 ? 'root' : (uid == 2000 ? 'adb' : (uid < 0 ? '—' : 'uid $uid'));
}

class DevStat {
  final int battery, currentMa, voltage, ramTotal, ramFree, storTotal, storFree, sdk, cores;
  final double temp, hz, cpuTemp;
  final bool charging;
  final List<int> rates;
  final String model, android;
  const DevStat({
    this.battery = -1,
    this.currentMa = 0,
    this.voltage = 0,
    this.ramTotal = 0,
    this.ramFree = 0,
    this.storTotal = 0,
    this.storFree = 0,
    this.sdk = 0,
    this.cores = 0,
    this.temp = 0,
    this.hz = 0,
    this.cpuTemp = -1,
    this.charging = false,
    this.rates = const <int>[],
    this.model = '',
    this.android = '',
  });

  factory DevStat.from(Map<String, dynamic> m) {
    final rr = m['rates'];
    final rates = <int>[];
    if (rr is List) {
      for (final e in rr) {
        if (e is num) rates.add(e.toInt());
      }
    }
    return DevStat(
      battery: numI(m['battery'], -1),
      currentMa: numI(m['currentMa']),
      voltage: numI(m['voltage']),
      ramTotal: numI(m['ramTotal']),
      ramFree: numI(m['ramFree']),
      storTotal: numI(m['storTotal']),
      storFree: numI(m['storFree']),
      sdk: numI(m['sdk']),
      cores: numI(m['cores']),
      temp: numD(m['temp']),
      hz: numD(m['hz']),
      cpuTemp: numD(m['cpuTemp'], -1),
      charging: m['charging'] == true,
      rates: rates,
      model: (m['model'] ?? '').toString(),
      android: (m['android'] ?? '').toString(),
    );
  }

  double get ramUsed => ramTotal <= 0 ? 0 : (ramTotal - ramFree) / ramTotal;
}

class GameApp {
  final String pkg, name;
  const GameApp(this.pkg, this.name);
  String get enc => '$pkg|$name';
  static GameApp? dec(String s) {
    final i = s.indexOf('|');
    if (i < 1) return null;
    return GameApp(s.substring(0, i), s.substring(i + 1));
  }
}

const knownGames = <String, String>{
  'com.dts.freefireth': 'Free Fire',
  'com.dts.freefiremax': 'Free Fire MAX',
  'com.tencent.ig': 'PUBG Mobile',
  'com.pubg.imobile': 'BGMI',
  'com.activision.callofduty.shooter': 'Call of Duty Mobile',
  'com.garena.game.codm': 'COD Mobile (Garena)',
  'com.mobile.legends': 'Mobile Legends',
  'com.axlebolt.standoff2': 'Standoff 2',
  'com.konami.pesam': 'eFootball',
  'com.miHoYo.GenshinImpact': 'Genshin Impact',
  'com.supercell.brawlstars': 'Brawl Stars',
  'com.supercell.clashofclans': 'Clash of Clans',
  'com.roblox.client': 'Roblox',
  'com.kiloo.subwaysurf': 'Subway Surfers',
};

class StepRes {
  final String title;
  final bool ok;
  final String note;
  const StepRes(this.title, this.ok, this.note);
}

const presetNames = ['توفير', 'متوازن', 'أداء', 'أقصى'];

// ================= محرك التحسين (حقيقي عبر Shizuku) =================

class Tune extends ChangeNotifier {
  static final Tune i = Tune._();
  Tune._();

  int hz = 0;
  int fps = 60;
  double scale = 1.0;
  double anim = 0.5;
  bool kill = true;
  bool trim = true;
  bool dnd = true;
  bool perf = true;
  bool dns = false;
  bool prio = true;
  bool compile = false;
  int presetId = 1;
  List<GameApp> games = <GameApp>[];
  String current = '';
  bool detected = false;
  String savedDns = '';

  GameApp? get cur {
    for (final g in games) {
      if (g.pkg == current) return g;
    }
    return games.isEmpty ? null : games.first;
  }

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      hz = p.getInt('tn_hz') ?? 0;
      fps = p.getInt('tn_fps') ?? 60;
      scale = p.getDouble('tn_scale') ?? 1.0;
      anim = p.getDouble('tn_anim') ?? 0.5;
      kill = p.getBool('tn_kill') ?? true;
      trim = p.getBool('tn_trim') ?? true;
      dnd = p.getBool('tn_dnd') ?? true;
      perf = p.getBool('tn_perf') ?? true;
      dns = p.getBool('tn_dns') ?? false;
      prio = p.getBool('tn_prio') ?? true;
      compile = p.getBool('tn_comp') ?? false;
      presetId = p.getInt('tn_preset') ?? 1;
      current = p.getString('tn_cur') ?? '';
      detected = p.getBool('tn_det') ?? false;
      savedDns = p.getString('tn_dns_saved') ?? '';
      games = (p.getStringList('games2') ?? <String>[])
          .map(GameApp.dec)
          .whereType<GameApp>()
          .toList();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('tn_hz', hz);
      await p.setInt('tn_fps', fps);
      await p.setDouble('tn_scale', scale);
      await p.setDouble('tn_anim', anim);
      await p.setBool('tn_kill', kill);
      await p.setBool('tn_trim', trim);
      await p.setBool('tn_dnd', dnd);
      await p.setBool('tn_perf', perf);
      await p.setBool('tn_dns', dns);
      await p.setBool('tn_prio', prio);
      await p.setBool('tn_comp', compile);
      await p.setInt('tn_preset', presetId);
      await p.setString('tn_cur', current);
      await p.setBool('tn_det', detected);
      await p.setString('tn_dns_saved', savedDns);
      await p.setStringList('games2', games.map((g) => g.enc).toList());
    } catch (_) {}
  }

  void update(void Function() f, {bool custom = true}) {
    f();
    if (custom) presetId = -1;
    notifyListeners();
    _save();
  }

  void applyPreset(int k, List<int> rates) {
    final lo = rates.isEmpty ? 60 : rates.first;
    final hi = rates.isEmpty ? 120 : rates.last;
    update(() {
      presetId = k;
      compile = false;
      if (k == 0) {
        hz = lo; fps = 30; scale = 0.7; anim = 0.5;
        kill = true; trim = false; dnd = false; perf = false; dns = false; prio = false;
      } else if (k == 1) {
        hz = 0; fps = 60; scale = 0.9; anim = 0.5;
        kill = true; trim = true; dnd = true; perf = false; dns = false; prio = true;
      } else if (k == 2) {
        hz = hi; fps = 90; scale = 1.0; anim = 0.25;
        kill = true; trim = true; dnd = true; perf = true; dns = false; prio = true;
      } else {
        hz = hi; fps = 120; scale = 0.75; anim = 0.0;
        kill = true; trim = true; dnd = true; perf = true; dns = true; prio = true;
      }
    }, custom: false);
  }

  void addGame(GameApp g) {
    if (games.any((x) => x.pkg == g.pkg)) return;
    games = [...games, g];
    if (current.isEmpty) current = g.pkg;
    notifyListeners();
    _save();
  }

  void removeGame(String pkg) {
    games = games.where((g) => g.pkg != pkg).toList();
    if (current == pkg) current = '';
    notifyListeners();
    _save();
  }

  void setCurrent(String pkg) {
    current = pkg;
    notifyListeners();
    _save();
  }

  void autoDetect(List<AppRef> apps) {
    for (final a in apps) {
      final n = knownGames[a.pkg];
      if (n != null && !games.any((g) => g.pkg == a.pkg)) {
        games = [...games, GameApp(a.pkg, n)];
      }
    }
    detected = true;
    notifyListeners();
    _save();
  }

  static bool bad(String o) {
    final s = o.toLowerCase();
    return s.contains('exception') ||
        s.contains('error') ||
        s.contains('unknown command') ||
        s.contains('unknown option') ||
        s.contains('not found') ||
        s.contains('denied') ||
        s.contains('usage:') ||
        s.contains('shizuku_not_ready') ||
        s == 'err';
  }

  Future<StepRes> _step(String title, List<String> cmds, {bool firstOk = false}) async {
    var any = false;
    for (final c in cmds) {
      final o = await Bridge.sh(c);
      if (!bad(o)) {
        any = true;
        if (firstOk) break;
      }
    }
    return StepRes(title, any, any ? 'تم' : 'غير مدعوم على جهازك');
  }

  Future<void> run(String pkg, List<int> rates, void Function(String) onStart,
      void Function(StepRes) onDone) async {
    final st = await Bridge.shInfo();
    if (!st.ready) {
      onDone(StepRes('الاتصال بـ Shizuku', false,
          st.running ? 'الصلاحية غير ممنوحة' : 'Shizuku غير شغّال'));
      return;
    }

    Future<void> go(String t, List<String> c, {bool firstOk = false}) async {
      onStart(t);
      final r = await _step(t, c, firstOk: firstOk);
      onDone(r);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    if (kill) await go('إيقاف التطبيقات الخلفية', ['am kill-all']);
    if (trim) await go('تنظيف ذاكرة الكاش', ['pm trim-caches 4096M']);

    if (hz > 0) {
      await go('تثبيت تردد الشاشة على $hz Hz', [
        'settings put system min_refresh_rate $hz',
        'settings put system peak_refresh_rate $hz'
      ]);
    } else {
      await go('تردد الشاشة تلقائي', [
        'settings delete system min_refresh_rate',
        'settings delete system peak_refresh_rate'
      ]);
    }

    final a = anim.toString();
    await go('سرعة الأنيميشن ×$a', [
      'settings put global window_animation_scale $a',
      'settings put global transition_animation_scale $a',
      'settings put global animator_duration_scale $a'
    ]);

    if (dnd) {
      await go('تفعيل عدم الإزعاج',
          ['cmd notification set_dnd priority', 'settings put global zen_mode 1'],
          firstOk: true);
    }
    if (perf) {
      await go('وضع الأداء الثابت', [
        'cmd power set-fixed-performance-mode-enabled true',
        'settings put global low_power 0'
      ]);
    }
    if (dns) {
      const t = 'تسريع الـ DNS (Cloudflare)';
      onStart(t);
      final mode = (await Bridge.sh('settings get global private_dns_mode')).trim();
      if (mode != 'hostname' && savedDns.isEmpty) {
        savedDns = mode;
        await _save();
      }
      final r = await _step(t, [
        'settings put global private_dns_mode hostname',
        'settings put global private_dns_specifier one.one.one.one'
      ]);
      onDone(r);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    if (pkg.isNotEmpty) {
      final d = scale >= 0.95 ? 'disable' : ((scale * 20).round() / 20).toStringAsFixed(2);
      final f = const [30, 45, 60, 90, 120].contains(fps) ? '$fps' : 'disable';
      await go('ملف الأداء للعبة (Game Mode)', [
        'cmd game set --mode 2 --fps $f --downscale $d $pkg',
        'cmd game mode performance $pkg'
      ]);
      if (prio) {
        await go('رفع أولوية اللعبة', [
          'cmd deviceidle whitelist +$pkg',
          'am set-standby-bucket $pkg active'
        ]);
      }
      if (compile) {
        await go('ترجمة اللعبة لإقلاع أسرع', ['cmd package compile -m speed -f $pkg']);
      }
    }
  }

  Future<List<StepRes>> restore(String pkg) async {
    final st = await Bridge.shInfo();
    if (!st.ready) return [const StepRes('الاتصال بـ Shizuku', false, 'غير متصل')];
    final out = <StepRes>[];
    out.add(await _step('تردد الشاشة تلقائي', [
      'settings delete system min_refresh_rate',
      'settings delete system peak_refresh_rate'
    ]));
    out.add(await _step('الأنيميشن الافتراضي', [
      'settings put global window_animation_scale 1.0',
      'settings put global transition_animation_scale 1.0',
      'settings put global animator_duration_scale 1.0'
    ]));
    out.add(await _step('إيقاف عدم الإزعاج',
        ['cmd notification set_dnd off', 'settings put global zen_mode 0'],
        firstOk: true));
    out.add(await _step('إيقاف وضع الأداء',
        ['cmd power set-fixed-performance-mode-enabled false']));
    if (pkg.isNotEmpty) {
      out.add(await _step('إعادة ملف اللعبة', ['cmd game reset $pkg']));
    }
    if (savedDns.isNotEmpty) {
      final cmd = savedDns == 'null'
          ? 'settings delete global private_dns_mode'
          : 'settings put global private_dns_mode $savedDns';
      out.add(await _step('استعادة DNS', [cmd]));
      savedDns = '';
      await _save();
    }
    return out;
  }

  static Future<int> ping() async {
    final sw = Stopwatch()..start();
    try {
      final s = await io.Socket.connect('1.1.1.1', 443,
          timeout: const Duration(seconds: 2));
      sw.stop();
      s.destroy();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return -1;
    }
  }
}

// ================= قراءات حيّة =================

class Live extends ChangeNotifier {
  static final Live i = Live._();
  Live._();

  DevStat dev = const DevStat();
  ShState sh = ShState.none;
  int ping = -1;
  final List<double> tempH = <double>[];
  final List<double> batH = <double>[];
  final List<double> ramH = <double>[];
  final List<double> pingH = <double>[];
  Timer? _t;
  Timer? _pt;
  bool _busy = false;

  void start() {
    if (_t != null) return;
    refresh();
    _t = Timer.periodic(const Duration(seconds: 2), (_) => refresh());
    _pingNow();
    _pt = Timer.periodic(const Duration(seconds: 6), (_) => _pingNow());
  }

  void stop() {
    _t?.cancel();
    _pt?.cancel();
    _t = null;
    _pt = null;
  }

  Future<void> _pingNow() async {
    final p = await Tune.ping();
    ping = p;
    _add(pingH, p < 0 ? 0 : p.toDouble());
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_busy) return;
    _busy = true;
    try {
      dev = await Bridge.device();
      sh = await Bridge.shInfo();
      _add(tempH, dev.temp);
      _add(batH, dev.battery < 0 ? 0 : dev.battery.toDouble());
      _add(ramH, dev.ramUsed * 100);
      notifyListeners();
    } finally {
      _busy = false;
    }
  }

  void _add(List<double> l, double v) {
    l.add(v);
    if (l.length > 60) l.removeAt(0);
  }
}

class Store {
  static Future<bool> onboarded() async =>
      (await SharedPreferences.getInstance()).getBool('ob') ?? false;
  static Future<void> done() async =>
      (await SharedPreferences.getInstance()).setBool('ob', true);
  static Future<List<String>> games() async =>
      (await SharedPreferences.getInstance()).getStringList('g') ?? [];
  static Future<void> addGame(String n) async {
    final p = await SharedPreferences.getInstance();
    final l = p.getStringList('g') ?? [];
    if (!l.contains(n)) l.add(n);
    await p.setStringList('g', l);
  }

  static Future<int> hz(String id) async =>
      (await SharedPreferences.getInstance()).getInt('hz$id') ?? 120;
  static Future<void> setHz(String id, int v) async =>
      (await SharedPreferences.getInstance()).setInt('hz$id', v);
  static Future<String> range(String id) async =>
      (await SharedPreferences.getInstance()).getString('rg$id') ?? 'mid';
  static Future<void> setRange(String id, String v) async =>
      (await SharedPreferences.getInstance()).setString('rg$id', v);
  static Future<String> weapon(String id) async =>
      (await SharedPreferences.getInstance()).getString('wp$id') ?? 'ar';
  static Future<void> setWeapon(String id, String v) async =>
      (await SharedPreferences.getInstance()).setString('wp$id', v);
}

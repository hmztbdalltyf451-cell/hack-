import 'package:audioplayers/audioplayers.dart';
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

  Map<String, dynamic> toMap() =>
      {'dist': dist, 'dur': dur, 'angle': angle, 'repeat': repeat, 'sweep': sweep};
}

class Sfx {
  static final _loop = AudioPlayer();
  static bool _on = false;
  static Future<void> one(String n) async {
    for (final ext in ['mp3', 'wav']) {
      try {
        final p = AudioPlayer();
        await p.setVolume(0.9);
        await p.play(AssetSource('audio/$n.$ext'));
        p.onPlayerComplete.first.then((_) => p.dispose());
        return;
      } catch (_) {}
    }
  }

  static Future<void> tap() => one('tap');
  static Future<void> open() => one('open');
  static Future<void> toggle() => one('toggle');
  static Future<void> boost() => one('boost');
  static Future<void> boot() => one('boot');

  static Future<void> ambient() async {
    if (_on) return;
    _on = true;
    try {
      await _loop.setReleaseMode(ReleaseMode.loop);
      await _loop.setVolume(0.3);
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

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Player settings (GDD §4.7). Never cleared by Clear the Rack.
class Settings extends ChangeNotifier {
  Settings._();
  static final Settings instance = Settings._();

  static const _kSound = 'fp.sound';
  static const _kMusic = 'fp.music';
  static const _kVibrate = 'fp.vibrate';
  static const _kReduce = 'fp.reduceMotion';
  static const _kPad = 'fp.arrowPad';

  SharedPreferences? _prefs;

  bool _sound = true;
  bool _music = true;
  bool _vibrate = true;
  bool _reduceMotion = false;
  bool _arrowPad = false;

  bool get sound => _sound;
  bool get music => _music;
  bool get vibrate => _vibrate;
  bool get reduceMotion => _reduceMotion;

  /// Shows a 4-way arrow pad under the board (alternative to swiping).
  bool get arrowPad => _arrowPad;

  Future<void> load() async {
    final p = _prefs = await SharedPreferences.getInstance();
    _sound = p.getBool(_kSound) ?? true;
    _music = p.getBool(_kMusic) ?? true;
    _vibrate = p.getBool(_kVibrate) ?? true;
    _reduceMotion = p.getBool(_kReduce) ?? false;
    _arrowPad = p.getBool(_kPad) ?? false;
    notifyListeners();
  }

  set sound(bool v) => _set(_kSound, v, () => _sound = v);
  set music(bool v) => _set(_kMusic, v, () => _music = v);
  set vibrate(bool v) => _set(_kVibrate, v, () => _vibrate = v);
  set reduceMotion(bool v) => _set(_kReduce, v, () => _reduceMotion = v);
  set arrowPad(bool v) => _set(_kPad, v, () => _arrowPad = v);

  void _set(String key, bool v, VoidCallback apply) {
    apply();
    _prefs?.setBool(key, v);
    notifyListeners();
  }

  /// True when the player or the OS asks for less motion.
  static bool reduceMotionOf(BuildContext context) =>
      instance.reduceMotion || MediaQuery.maybeDisableAnimationsOf(context) == true;
}

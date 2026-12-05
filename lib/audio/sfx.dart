import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../state/settings.dart';

/// Every sound in DESIGN_LANGUAGE §8 (files: `assets/audio/<name>.wav`).
enum SfxId { slide, bump, snow, crack, push, sink, pickup, deliver, refuse, paw, win, unlock, menu, buy, compass, pennant, select }

enum Haptic { light, medium, success }

/// Sound effects, the wind bed and haptics. Missing files are ignored.
class Sfx {
  Sfx._();

  /// Set true in tests: no audio, no haptics.
  static bool disabled = false;

  static final Map<SfxId, AudioPool?> _pools = {};
  static AudioPlayer? _music;
  static bool _musicOn = false;
  static bool _inForeground = true;
  static AppLifecycleListener? _lifecycle;

  /// Loads the pools (call once at start; safe to skip).
  static Future<void> init() async {
    if (disabled) return;
    for (final id in SfxId.values) {
      try {
        _pools[id] = await AudioPool.createFromAsset(
          path: 'audio/${id.name}.wav',
          maxPlayers: id == SfxId.slide || id == SfxId.pickup ? 3 : 2,
        );
      } catch (e) {
        _pools[id] = null;
        if (kDebugMode) debugPrint('Sfx: no ${id.name} ($e)');
      }
    }
    Settings.instance.addListener(_syncMusic);
    // The wind bed must stop while the app is in the background.
    _lifecycle ??= AppLifecycleListener(
      onHide: () {
        _inForeground = false;
        _syncMusic();
      },
      onShow: () {
        _inForeground = true;
        _syncMusic();
      },
    );
  }

  static void play(SfxId id) {
    if (disabled || !Settings.instance.sound) return;
    final pool = _pools[id];
    if (pool == null) return;
    pool.start().ignore();
  }

  static void haptic(Haptic h) {
    if (disabled || !Settings.instance.vibrate) return;
    switch (h) {
      case Haptic.light:
        HapticFeedback.selectionClick();
      case Haptic.medium:
        HapticFeedback.lightImpact();
      case Haptic.success:
        HapticFeedback.mediumImpact();
    }
  }

  /// Starts the looping wind bed if the Music setting is on.
  static Future<void> startMusic() async {
    _musicOn = true;
    await _syncMusicAsync();
  }

  static Future<void> stopMusic() async {
    _musicOn = false;
    await _music?.pause();
  }

  static void _syncMusic() => _syncMusicAsync();

  static Future<void> _syncMusicAsync() async {
    if (disabled) return;
    try {
      if (_musicOn && _inForeground && Settings.instance.music) {
        final m = _music ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
        await m.setVolume(0.35);
        if (m.state != PlayerState.playing) {
          await m.play(AssetSource('audio/wind_bed.wav'));
        }
      } else {
        await _music?.pause();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Sfx: music ($e)');
    }
  }
}

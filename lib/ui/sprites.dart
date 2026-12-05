import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Decoded sprite images for painters (DESIGN_LANGUAGE §7).
///
/// Names are file names without extension under assets/images/sprites/,
/// e.g. `igloo_1`, `sled_pip_2`, `sled_mask_pip_harness_0`, `rock_a`.
/// Directions: 0 up (facing away), 1 right, 2 down (facing camera), 3 left.
/// Masks are white-on-transparent; tint them with a Kennel colour using
/// `BlendMode.srcIn` and draw over the sprite.
class Sprites {
  Sprites._();

  /// Set false in tests: painters draw simple shape fallbacks.
  static bool enabled = true;

  static final Map<String, ui.Image> _images = {};
  static bool _loaded = false;
  static bool get loaded => _loaded;

  static final List<String> names = [
    for (final who in ['pip', 'juno'])
      for (var d = 0; d < 4; d++) 'sled_${who}_$d',
    for (final who in ['pip', 'juno'])
      for (final m in ['harness', 'paint', 'bag'])
        for (var d = 0; d < 4; d++) 'sled_mask_${who}_${m}_$d',
    'igloo_1', 'igloo_2', 'igloo_3',
    'rock_a', 'rock_b', 'rock_c',
    'block',
    'parcel_1', 'parcel_2', 'parcel_3',
    'snow_mound',
    for (var a = 0; a < 8; a++) 'pip_turntable_$a',
    for (final m in ['harness', 'paint', 'bag'])
      for (var a = 0; a < 8; a++) 'pip_turntable_mask_${m}_$a',
  ];

  /// Loads every sprite that exists; missing ones are skipped.
  static Future<void> load() async {
    if (!enabled || _loaded) return;
    for (final n in names) {
      try {
        final data = await rootBundle.load('assets/images/sprites/$n.png');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        _images[n] = (await codec.getNextFrame()).image;
      } catch (e) {
        if (kDebugMode) debugPrint('Sprites: missing $n');
      }
    }
    _loaded = true;
  }

  /// The decoded image, or null (draw a fallback).
  static ui.Image? get(String name) => enabled ? _images[name] : null;
}

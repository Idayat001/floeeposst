// Kennel cosmetics (GDD §4.12). Fixed prices in earned fish, no randomness.
// PHASE 01: final catalogue; phase 05 may tune names/colours, not the API.

import 'dart:ui' show Color;

enum KennelSlot { harness, paint, bag }

extension KennelSlotName on KennelSlot {
  String get label => const ['Harness', 'Sled Paint', 'Mailbag'][index];
}

class KennelItem {
  const KennelItem({
    required this.id,
    required this.slot,
    required this.name,
    required this.price,
    required this.color,
  });

  final String id;
  final KennelSlot slot;
  final String name;

  /// Price in fish (0 = owned from the start).
  final int price;

  /// Tint applied to the sprite mask for this slot.
  final Color color;
}

const List<KennelItem> kennelItems = [
  KennelItem(id: 'harness_survey', slot: KennelSlot.harness, name: 'Survey Orange', price: 0, color: Color(0xFFE0662F)),
  KennelItem(id: 'harness_lichen', slot: KennelSlot.harness, name: 'Lichen', price: 40, color: Color(0xFF3F7D5C)),
  KennelItem(id: 'harness_fjord', slot: KennelSlot.harness, name: 'Fjord Blue', price: 80, color: Color(0xFF2E6FA3)),
  KennelItem(id: 'harness_cloudberry', slot: KennelSlot.harness, name: 'Cloudberry', price: 120, color: Color(0xFFD9922E)),
  KennelItem(id: 'harness_aurora', slot: KennelSlot.harness, name: 'Aurora', price: 200, color: Color(0xFF6FD3C1)),
  KennelItem(id: 'paint_birch', slot: KennelSlot.paint, name: 'Birch', price: 0, color: Color(0xFFD8C3A0)),
  KennelItem(id: 'paint_ink', slot: KennelSlot.paint, name: 'Chart Ink', price: 40, color: Color(0xFF1E2E3C)),
  KennelItem(id: 'paint_moss', slot: KennelSlot.paint, name: 'Moss', price: 80, color: Color(0xFF5F7F35)),
  KennelItem(id: 'paint_plum', slot: KennelSlot.paint, name: 'Plum', price: 120, color: Color(0xFF7A4877)),
  KennelItem(id: 'paint_frost', slot: KennelSlot.paint, name: 'Hoarfrost', price: 200, color: Color(0xFFDDEFF5)),
  KennelItem(id: 'bag_canvas', slot: KennelSlot.bag, name: 'Canvas', price: 0, color: Color(0xFFB9A27A)),
  KennelItem(id: 'bag_ochre', slot: KennelSlot.bag, name: 'Ochre', price: 40, color: Color(0xFFB98A1F)),
  KennelItem(id: 'bag_sea', slot: KennelSlot.bag, name: 'Deep Sea', price: 80, color: Color(0xFF1C3F5E)),
  KennelItem(id: 'bag_rosehip', slot: KennelSlot.bag, name: 'Rosehip', price: 120, color: Color(0xFFB4533D)),
  KennelItem(id: 'bag_snowflake', slot: KennelSlot.bag, name: 'Snowfield', price: 200, color: Color(0xFFF3F8FA)),
];

KennelItem itemById(String id) => kennelItems.firstWhere((i) => i.id == id);

List<KennelItem> itemsFor(KennelSlot slot) => kennelItems.where((i) => i.slot == slot).toList();

KennelItem defaultItem(KennelSlot slot) => itemsFor(slot).first;

import 'package:material_ui/material_ui.dart';

import '../generated/nav.pb.dart' as pb;

/// One of the furniture types of the contract (`Place.icon`).
class FurnitureType {
  const FurnitureType(this.key, this.label, this.icon, this.depth, this.width);

  /// The value of `Place.icon`.
  final String key;

  /// The Japanese word, also the default name of a new piece.
  final String label;
  final IconData icon;

  /// Size of a new piece in metres: [depth] along its front direction
  /// (`size_x`), [width] across (`size_y`).
  final double depth;
  final double width;
}

const List<FurnitureType> kFurnitureTypes = [
  FurnitureType('sofa', 'ソファ', Icons.weekend, 0.8, 1.8),
  FurnitureType('table', 'テーブル', Icons.table_restaurant, 0.8, 1.2),
  FurnitureType('bed', 'ベッド', Icons.bed, 1.0, 2.0),
  FurnitureType('shelf', '棚', Icons.shelves, 0.4, 0.9),
  FurnitureType('chair', 'いす', Icons.chair_alt, 0.5, 0.5),
  FurnitureType('tv', 'テレビ', Icons.tv, 0.4, 1.2),
  FurnitureType('desk', '机', Icons.desk, 0.6, 1.2),
  FurnitureType('plant', '植物', Icons.local_florist, 0.4, 0.4),
  FurnitureType('other', 'その他', Icons.category, 0.5, 0.5),
];

/// The type for a value of `Place.icon`; unknown values count as "other".
FurnitureType furnitureTypeOf(String key) =>
    kFurnitureTypes.firstWhere((t) => t.key == key, orElse: () => kFurnitureTypes.last);

/// The icon that stands for [place] in lists and on the map.
IconData placeIcon(pb.Place place) => switch (place.kind) {
  pb.PlaceKind.PLACE_FURNITURE => furnitureTypeOf(place.icon).icon,
  pb.PlaceKind.PLACE_CHARGER => Icons.bolt,
  pb.PlaceKind.PLACE_NO_GO => Icons.block,
  _ => Icons.place,
};

/// Colours of the things drawn on a map.
abstract final class PlaceColors {
  static const Color furnitureFill = Color(0xCCDDC3A3);
  static const Color furnitureBorder = Color(0xFF7A5C3A);
  static const Color noGoFill = Color(0x30D32F2F);
  static const Color noGoBorder = Color(0xFFC62828);
  static const Color waypoint = Color(0xFF1565C0);
  static const Color charger = Color(0xFF2E7D32);
  static const Color selection = Color(0xFFEF6C00);
  static const Color robot = Color(0xFF1E88E5);
  static const Color scan = Color(0xFFE53935);
  static const Color path = Color(0xFF00897B);
  static const Color route = Color(0xFF6A1B9A);
  static const Color label = Color(0xFF1F2A30);

  static Color of(pb.PlaceKind kind) => switch (kind) {
    pb.PlaceKind.PLACE_FURNITURE => furnitureBorder,
    pb.PlaceKind.PLACE_CHARGER => charger,
    pb.PlaceKind.PLACE_NO_GO => noGoBorder,
    _ => waypoint,
  };
}

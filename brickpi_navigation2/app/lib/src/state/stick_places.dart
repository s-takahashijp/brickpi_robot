import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../platform/session_store.dart';

/// The sizes the on-screen joystick can have.
enum StickSize {
  small('s', '小', 128),
  medium('m', '中', 168),
  large('l', '大', 208);

  const StickSize(this.code, this.label, this.diameter);

  /// What is stored.
  final String code;

  /// What the user reads.
  final String label;

  /// Diameter of the stick in logical pixels (less where room is short).
  final double diameter;
}

/// Where the user has put the on-screen joystick, and how large it is.
///
/// A place is remembered for each screen and for each way of holding the
/// device (upright or on its side). It is kept as two fractions, 0 .. 1, of
/// the room the joystick can move in: (0, 0) is the top left corner, (1, 1)
/// the bottom right one. So a place stays sensible when the window changes
/// its size. The size is one choice for all screens.
class StickPlaces extends ChangeNotifier {
  StickPlaces(this._store);

  final SessionStore _store;

  static const String _sizeKey = 'joystick.size';

  static String _placeKey(String screen, bool landscape) =>
      'joystick.place.$screen.${landscape ? 'landscape' : 'portrait'}';

  /// The place chosen for [screen], or null when the user has not moved the
  /// joystick there (it is then at the screen's own default place).
  Offset? place(String screen, {required bool landscape}) {
    final parts = _store.read(_placeKey(screen, landscape))?.split(',');
    if (parts == null || parts.length != 2) return null;
    final x = double.tryParse(parts[0]);
    final y = double.tryParse(parts[1]);
    if (x == null || y == null || !x.isFinite || !y.isFinite) return null;
    return Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
  }

  /// Remembers [fractions] for [screen]; null forgets the place ("back to
  /// the default place").
  void setPlace(String screen, {required bool landscape, required Offset? fractions}) {
    final String? value;
    if (fractions == null) {
      value = null;
    } else {
      final x = fractions.dx.clamp(0.0, 1.0);
      final y = fractions.dy.clamp(0.0, 1.0);
      value = '${x.toStringAsFixed(6)},${y.toStringAsFixed(6)}';
    }
    final key = _placeKey(screen, landscape);
    if (_store.read(key) == value) return;
    _store.write(key, value);
    notifyListeners();
  }

  StickSize get size {
    final code = _store.read(_sizeKey);
    return StickSize.values.firstWhere((s) => s.code == code, orElse: () => StickSize.medium);
  }

  set size(StickSize value) {
    if (value == size) return;
    _store.write(_sizeKey, value.code);
    notifyListeners();
  }
}

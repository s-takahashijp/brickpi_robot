import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../state/drive_controller.dart';
import '../state/stick_places.dart';
import 'app_scope.dart';
import 'breakpoints.dart';

/// The two values of the stick: [linear] -1 (back) .. 1 (forward) and
/// [angular] -1 (turn right) .. 1 (turn left).
typedef StickValues = ({double linear, double angular});

/// Converts the position of the knob into stick values.
///
/// [knob] is the offset of the knob from the middle of the stick in screen
/// pixels (y down) and [travel] the largest offset possible. Around the
/// middle, and along each axis, there is a small dead zone so that driving
/// exactly straight and turning exactly on the spot are easy.
StickValues stickValues(Offset knob, double travel, {double deadZone = 0.12}) {
  if (travel <= 0) return (linear: 0.0, angular: 0.0);
  double axis(double v) {
    final a = v.abs().clamp(0.0, 1.0);
    if (a <= deadZone) return 0;
    return (a - deadZone) / (1 - deadZone) * v.sign;
  }

  // Up on the screen is forward; left on the screen is a left turn.
  return (linear: axis(-knob.dy / travel), angular: axis(-knob.dx / travel));
}

/// Keeps the knob inside the circle of radius [travel].
Offset clampKnob(Offset offset, double travel) {
  final d = offset.distance;
  if (d <= travel || d == 0) return offset;
  return offset * (travel / d);
}

/// An on-screen stick for driving by hand.
///
/// [onChanged] is called when the stick is touched and whenever it moves,
/// [onReleased] exactly once when it is let go (also when the widget goes
/// away while it is held).
///
/// A stick that is held while the window changes its size (the device is
/// turned) or while the stick itself changes its size is let go at once: the
/// finger is no longer where the user put it. It steers again after it has
/// been lifted and put down anew.
class Joystick extends StatefulWidget {
  const Joystick({
    super.key,
    required this.onChanged,
    required this.onReleased,
    this.size = 200,
    this.enabled = true,
    this.baseOpacity = 1,
  });

  final void Function(double linear, double angular) onChanged;
  final VoidCallback onReleased;
  final double size;
  final bool enabled;

  /// How solid the disc under the knob is; below 1 what lies under the stick
  /// (a map) shows through.
  final double baseOpacity;

  /// Radius of the knob as a fraction of [size].
  static const double knobFraction = 0.21;

  /// How far the knob can move from the middle, for a stick of [size].
  static double travelFor(double size) => size / 2 - size * knobFraction;

  @override
  State<Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<Joystick> {
  Offset _knob = Offset.zero;
  bool _held = false;

  /// Size of the window when this was last built.
  Size? _window;

  /// Counts the times the stick was taken out of the user's hand; each time
  /// the finger that held it is forgotten.
  int _drops = 0;

  double get _travel => Joystick.travelFor(widget.size);

  void _touch(Offset local) {
    final center = Offset(widget.size / 2, widget.size / 2);
    final knob = clampKnob(local - center, _travel);
    setState(() {
      _held = true;
      _knob = knob;
    });
    final v = stickValues(knob, _travel);
    widget.onChanged(v.linear, v.angular);
  }

  void _release() {
    if (!_held) return;
    setState(() {
      _held = false;
      _knob = Offset.zero;
    });
    widget.onReleased();
  }

  /// Lets go of the stick although the finger is still down, and no longer
  /// follows that finger. Called while the tree is being built.
  void _drop() {
    if (!_held) return;
    _held = false;
    _knob = Offset.zero;
    _drops++;
    // The tree is being built right now; tell the owner right after.
    scheduleMicrotask(widget.onReleased);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final window = MediaQuery.maybeSizeOf(context);
    if (_window != null && window != _window) _drop();
    _window = window;
  }

  @override
  void didUpdateWidget(Joystick oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || widget.size != oldWidget.size) _drop();
  }

  @override
  void dispose() {
    // The tree is being taken down right now; tell the owner right after.
    if (_held) scheduleMicrotask(widget.onReleased);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final painter = CustomPaint(
      size: Size.square(widget.size),
      painter: _StickPainter(
        knob: _knob,
        held: _held,
        enabled: widget.enabled,
        baseOpacity: widget.baseOpacity,
        scheme: scheme,
      ),
    );
    return Semantics(
      label: 'ジョイスティック。上で前進、下で後退、左右で回転',
      enabled: widget.enabled,
      child: SizedBox.square(
        dimension: widget.size,
        child: widget.enabled
            ? RawGestureDetector(
                // A new detector knows nothing of the finger of the old one.
                key: ValueKey(_drops),
                behavior: HitTestBehavior.opaque,
                gestures: {
                  _StickRecognizer: GestureRecognizerFactoryWithHandlers<_StickRecognizer>(
                    _StickRecognizer.new,
                    (r) => r
                      ..onTouch = _touch
                      ..onRelease = _release,
                  ),
                },
                child: painter,
              )
            : painter,
      ),
    );
  }
}

/// Takes the first finger that touches the stick at once (no waiting for
/// other gestures such as scrolling) and follows it until it is lifted.
class _StickRecognizer extends OneSequenceGestureRecognizer {
  void Function(Offset local)? onTouch;
  VoidCallback? onRelease;
  int? _pointer;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null) return; // one finger steers; others are ignored
    _pointer = event.pointer;
    startTrackingPointer(event.pointer, event.transform);
    resolve(GestureDisposition.accepted);
    onTouch?.call(event.localPosition);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      onTouch?.call(event.localPosition);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _finish();
      stopTrackingPointer(event.pointer);
    }
  }

  void _finish() {
    if (_pointer == null) return;
    _pointer = null;
    onRelease?.call();
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer == _pointer) _finish();
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  void dispose() {
    _pointer = null;
    super.dispose();
  }

  @override
  String get debugDescription => 'joystick';
}

class _StickPainter extends CustomPainter {
  _StickPainter({
    required this.knob,
    required this.held,
    required this.enabled,
    required this.baseOpacity,
    required this.scheme,
  });

  final Offset knob;
  final bool held;
  final bool enabled;
  final double baseOpacity;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final knobRadius = size.width * Joystick.knobFraction;
    final faded = enabled ? 1.0 : 0.4;

    canvas
      ..drawCircle(
        center,
        radius - 1,
        Paint()..color = scheme.surfaceContainerHighest.withValues(alpha: faded * baseOpacity),
      )
      ..drawCircle(
        center,
        radius - 1,
        Paint()
          ..color = scheme.outline.withValues(alpha: faded)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

    // Arrow heads at the four sides.
    final mark = Paint()..color = scheme.onSurfaceVariant.withValues(alpha: 0.75 * faded);
    final m = size.width * 0.045;
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      final dir = Offset(math.cos(a), math.sin(a));
      final normal = Offset(-dir.dy, dir.dx);
      final tip = center + dir * (radius - m * 1.2);
      canvas.drawPath(
        Path()..addPolygon([tip, tip - dir * (m * 1.5) + normal * m, tip - dir * (m * 1.5) - normal * m], true),
        mark,
      );
    }

    final at = center + knob;
    final knobColor = enabled ? scheme.primary : scheme.onSurface.withValues(alpha: 0.3);
    if (held) {
      canvas.drawCircle(at, knobRadius + 6, Paint()..color = scheme.primary.withValues(alpha: 0.25));
    }
    canvas
      ..drawCircle(at + const Offset(0, 2), knobRadius, Paint()..color = const Color(0x33000000))
      ..drawCircle(at, knobRadius, Paint()..color = knobColor)
      ..drawCircle(
        at,
        knobRadius * 0.55,
        Paint()
          ..color = scheme.onPrimary.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_StickPainter old) =>
      old.knob != knob ||
      old.held != held ||
      old.enabled != enabled ||
      old.baseOpacity != baseOpacity ||
      old.scheme != scheme;
}

/// The speed limit chosen by the user (`speed_scale`), as a slider.
class SpeedSlider extends StatelessWidget {
  const SpeedSlider({super.key, this.stacked = false});

  /// Puts the words above the slider instead of beside it (for narrow room).
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final drive = AppScope.of(context).drive;
    return ListenableBuilder(
      listenable: drive,
      builder: (context, _) {
        final percent = (drive.speedScale * 100).round();
        const title = Text('速さ', style: TextStyle(fontWeight: FontWeight.w700));
        final slider = Slider(
          value: drive.speedScale,
          min: DriveController.minSpeedScale,
          max: DriveController.maxSpeedScale,
          divisions: 9,
          label: '$percent%',
          semanticFormatterCallback: (v) => '速さ ${(v * 100).round()}パーセント',
          onChanged: (v) => drive.speedScale = v,
        );
        if (stacked) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    const Expanded(child: title),
                    Text('$percent%'),
                  ],
                ),
              ),
              slider,
            ],
          );
        }
        return Row(
          children: [
            title,
            Expanded(child: slider),
            SizedBox(width: 44, child: Text('$percent%', textAlign: TextAlign.end)),
          ],
        );
      },
    );
  }
}

/// Why the robot does not obey the stick (the server's sentence), if so.
class DriveProblemText extends StatelessWidget {
  const DriveProblemText({super.key, this.enabled = true, this.disabledReason});

  final bool enabled;

  /// Shown instead while driving is not possible at all.
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final drive = AppScope.of(context).drive;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: drive,
      builder: (context, _) {
        final text = enabled ? drive.problem : disabledReason;
        if (text == null || text.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
          ),
        );
      },
    );
  }
}

/// A [Joystick] that lies on top of a screen and can be put anywhere on it.
///
/// It fills the room it is given (put it into a `Stack` with
/// `Positioned.fill`) and lets touches through everywhere except on the stick
/// and its grip.
///
/// Steering and moving cannot be mixed up: the stick itself only steers, and
/// only the round grip at its upper left corner moves it. While the grip is
/// dragged the stick is switched off, and while the stick is held the grip
/// does nothing. A tap on the grip opens a small menu: back to the default
/// place, and the size.
///
/// The place is remembered in [places] under the name [screen], separately
/// for a window that is upright and one that is on its side.
class FloatingStick extends StatefulWidget {
  const FloatingStick({
    super.key,
    required this.screen,
    required this.places,
    required this.onChanged,
    required this.onReleased,
    this.home,
    this.enabled = true,
  });

  /// Names the screen in [places].
  final String screen;
  final StickPlaces places;
  final void Function(double linear, double angular) onChanged;
  final VoidCallback onReleased;

  /// The part of the room (in its coordinates) the default place refers to,
  /// normally where the map is: the stick starts at its bottom, in the middle
  /// when the window is upright and on the left when it is on its side. Null
  /// means all the room.
  final Rect? home;

  final bool enabled;

  /// The grip is a circle of this diameter.
  static const double gripSize = 48;

  /// How far the stick is set in from the corner of the grip, so that the
  /// two circles do not overlap.
  static const double gripInset = 24;

  /// Room kept free between the stick and the edges.
  static const double margin = 4;

  /// A stick is never smaller than this.
  static const double minDiameter = 96;

  /// The key of the grip (for tests).
  static const Key gripKey = ValueKey<String>('joystick-grip');

  /// The diameter of a stick of the chosen [size] in room of [available]
  /// size: where room is short (a phone on its side) the stick is smaller,
  /// so that it does not hide most of the map.
  static double diameterFor(StickSize size, Size available) {
    final limit = math.min(available.shortestSide * 0.62, available.shortestSide - gripInset);
    return math.max(minDiameter, math.min(size.diameter, limit));
  }

  @override
  State<FloatingStick> createState() => _FloatingStickState();
}

class _FloatingStickState extends State<FloatingStick> {
  bool _steering = false;
  bool _moving = false;

  /// Where the finger and the stick were when the move began.
  Offset _moveStartFinger = Offset.zero;
  Offset _moveStartCorner = Offset.zero;

  /// Fractions shown while the grip is dragged (stored when it is let go).
  Offset? _moveFractions;

  /// Counts the times a held stick was taken away because its place changed.
  int _replaced = 0;

  // What the last build laid out; the gestures of the grip work with it.
  Rect _room = Rect.zero;
  Offset _corner = Offset.zero;
  double _box = 0;
  bool _landscape = false;

  void _onChanged(double linear, double angular) {
    _steering = true;
    widget.onChanged(linear, angular);
  }

  void _onReleased() {
    _steering = false;
    widget.onReleased();
  }

  /// The fractions that put the corner of the stick's box at [corner].
  Offset _fractionsFor(Offset corner) {
    final free = Size(math.max(0, _room.width - _box), math.max(0, _room.height - _box));
    return Offset(
      free.width > 0 ? ((corner.dx - _room.left) / free.width).clamp(0.0, 1.0) : 0,
      free.height > 0 ? ((corner.dy - _room.top) / free.height).clamp(0.0, 1.0) : 0,
    );
  }

  void _moveStart(DragStartDetails details) {
    // Not while the robot is being steered.
    if (_steering) return;
    setState(() {
      _moving = true;
      _moveStartFinger = details.globalPosition;
      _moveStartCorner = _corner;
      _moveFractions = _fractionsFor(_corner);
    });
  }

  void _moveUpdate(DragUpdateDetails details) {
    if (!_moving) return;
    final corner = _moveStartCorner + (details.globalPosition - _moveStartFinger);
    setState(() => _moveFractions = _fractionsFor(corner));
  }

  void _moveEnd() {
    if (!_moving) return;
    final fractions = _moveFractions;
    setState(() {
      _moving = false;
      _moveFractions = null;
    });
    if (fractions != null) widget.places.setPlace(widget.screen, landscape: _landscape, fractions: fractions);
  }

  Future<void> _openMenu(BuildContext gripContext) async {
    if (_steering || _moving) return;
    final grip = gripContext.findRenderObject();
    final overlay = Overlay.of(gripContext).context.findRenderObject();
    if (grip is! RenderBox || overlay is! RenderBox) return;
    final at = Rect.fromPoints(
      grip.localToGlobal(Offset.zero, ancestor: overlay),
      grip.localToGlobal(grip.size.bottomRight(Offset.zero), ancestor: overlay),
    );
    final landscape = _landscape;
    final places = widget.places;
    final chosen = await showMenu<Object>(
      context: gripContext,
      position: RelativeRect.fromRect(at, Offset.zero & overlay.size),
      items: [
        const PopupMenuItem<Object>(
          value: 'reset',
          child: Row(children: [Icon(Icons.restart_alt), SizedBox(width: 12), Text('位置を戻す')]),
        ),
        const PopupMenuDivider(),
        for (final size in StickSize.values)
          CheckedPopupMenuItem<Object>(value: size, checked: places.size == size, child: Text('大きさ: ${size.label}')),
      ],
    );
    if (chosen == 'reset') {
      places.setPlace(widget.screen, landscape: landscape, fractions: null);
    } else if (chosen is StickSize) {
      places.size = chosen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final landscape = WindowLayout.of(context).landscape;
    // Notches and system bars that the frame has not taken care of yet.
    final insets = MediaQuery.paddingOf(context);
    return ListenableBuilder(
      listenable: widget.places,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final room = insets.deflateRect(Offset.zero & constraints.biggest).deflate(FloatingStick.margin);
          if (room.width < FloatingStick.minDiameter || room.height < FloatingStick.minDiameter) {
            return const SizedBox.shrink();
          }
          if (room != _room || landscape != _landscape) {
            // The room changed under a grip that is being dragged: the move
            // ends where it is (nothing is stored).
            _moving = false;
            _moveFractions = null;
          }
          final diameter = FloatingStick.diameterFor(widget.places.size, room.size);
          final box = diameter + FloatingStick.gripInset;
          final free = Size(math.max(0, room.width - box), math.max(0, room.height - box));

          Offset corner;
          final fractions = _moveFractions ?? widget.places.place(widget.screen, landscape: landscape);
          if (fractions != null) {
            corner = room.topLeft + Offset(fractions.dx * free.width, fractions.dy * free.height);
          } else {
            final home = (widget.home ?? room).intersect(room);
            final gap = home.shortestSide >= box + 16 ? 8.0 : 0.0;
            corner = Offset(landscape ? home.left + gap : home.center.dx - box / 2, home.bottom - box - gap);
          }
          // Always whole inside the room, whatever was stored or asked for.
          corner = Offset(
            corner.dx.clamp(room.left, room.left + free.width),
            corner.dy.clamp(room.top, room.top + free.height),
          );

          // The stick was put elsewhere while it is held (the panel beside
          // the map was folded away, say): the finger is no longer where the
          // user put it. A new stick takes the place of the held one, which
          // lets go as it leaves.
          if (_steering && (corner - _corner).distance > 0.5) _replaced++;

          _room = room;
          _corner = corner;
          _box = box;
          _landscape = landscape;

          final scheme = Theme.of(context).colorScheme;
          return Stack(
            children: [
              Positioned(
                left: corner.dx,
                top: corner.dy,
                width: box,
                height: box,
                child: Stack(
                  children: [
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Joystick(
                        key: ValueKey(_replaced),
                        size: diameter,
                        baseOpacity: 0.72,
                        enabled: widget.enabled && !_moving,
                        onChanged: _onChanged,
                        onReleased: _onReleased,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      width: FloatingStick.gripSize,
                      height: FloatingStick.gripSize,
                      child: Builder(
                        builder: (gripContext) => Semantics(
                          button: true,
                          label: 'ジョイスティックを移動。押すと、位置を戻す・大きさを変えるメニュー',
                          child: Tooltip(
                            message: '移動',
                            triggerMode: TooltipTriggerMode.manual,
                            child: GestureDetector(
                              key: FloatingStick.gripKey,
                              behavior: HitTestBehavior.opaque,
                              dragStartBehavior: DragStartBehavior.down,
                              onPanStart: _moveStart,
                              onPanUpdate: _moveUpdate,
                              onPanEnd: (_) => _moveEnd(),
                              onPanCancel: _moveEnd,
                              onTap: () => unawaited(_openMenu(gripContext)),
                              onLongPress: () => unawaited(_openMenu(gripContext)),
                              child: Material(
                                color: _moving ? scheme.primary : scheme.surface,
                                elevation: _moving ? 6 : 3,
                                shape: CircleBorder(side: BorderSide(color: scheme.outline)),
                                child: Icon(
                                  Icons.open_with,
                                  size: 26,
                                  color: _moving ? scheme.onPrimary : scheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The [FloatingStick] connected to the app's drive controller.
class FloatingDriveStick extends StatefulWidget {
  const FloatingDriveStick({super.key, required this.screen, this.home, this.enabled = true});

  /// Names the screen in the remembered places.
  final String screen;

  /// See [FloatingStick.home].
  final Rect? home;
  final bool enabled;

  @override
  State<FloatingDriveStick> createState() => _FloatingDriveStickState();
}

class _FloatingDriveStickState extends State<FloatingDriveStick> {
  @override
  void initState() {
    super.initState();
    // A refusal from an earlier screen says nothing about now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).drive.clearProblem();
    });
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return FloatingStick(
      screen: widget.screen,
      places: services.stickPlaces,
      home: widget.home,
      enabled: widget.enabled,
      onChanged: services.drive.setStick,
      onReleased: services.drive.release,
    );
  }
}

/// The controls that go with a floating stick: the speed slider and, when
/// the robot does not obey, the reason.
class DriveControls extends StatelessWidget {
  const DriveControls({super.key, this.enabled = true, this.disabledReason, this.stacked = false});

  final bool enabled;

  /// Shown instead of the stick's messages while [enabled] is false.
  final String? disabledReason;

  /// See [SpeedSlider.stacked].
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpeedSlider(stacked: stacked),
        DriveProblemText(enabled: enabled, disabledReason: disabledReason),
      ],
    );
  }
}

/// Lets the arrow keys and W A S D drive the robot while [child] is on
/// screen: up/W forward, down/S back, left/A and right/D turn.
///
/// Keys count only while they are held. Everything is released when the
/// keyboard focus goes elsewhere or the browser tab is hidden.
class KeyboardDrive extends StatefulWidget {
  const KeyboardDrive({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<KeyboardDrive> createState() => _KeyboardDriveState();
}

class _KeyboardDriveState extends State<KeyboardDrive> with WidgetsBindingObserver {
  final FocusNode _node = FocusNode(debugLabel: 'keyboard drive');
  final Set<LogicalKeyboardKey> _pressed = {};
  DriveController? _drive;
  bool _active = false;

  static final Set<LogicalKeyboardKey> _forward = {LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.keyW};
  static final Set<LogicalKeyboardKey> _back = {LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.keyS};
  static final Set<LogicalKeyboardKey> _left = {LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.keyA};
  static final Set<LogicalKeyboardKey> _right = {LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.keyD};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drive = AppScope.of(context).drive;
  }

  @override
  void didUpdateWidget(KeyboardDrive oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _releaseAll(later: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _releaseAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _releaseAll(later: true);
    _node.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final ours = _forward.contains(key) || _back.contains(key) || _left.contains(key) || _right.contains(key);
    if (!ours || !widget.enabled) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyDownEvent) {
      // Leave browser shortcuts such as Ctrl+W and Alt+Left alone.
      if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) {
        return KeyEventResult.ignored;
      }
      _pressed.add(key);
    } else if (event is KeyUpEvent) {
      _pressed.remove(key);
    } else {
      return KeyEventResult.handled; // key repeat
    }
    _apply();
    return KeyEventResult.handled;
  }

  void _apply() {
    final drive = _drive;
    if (drive == null) return;
    if (_pressed.isEmpty) {
      if (_active) {
        _active = false;
        drive.release();
      }
      return;
    }
    double axis(Set<LogicalKeyboardKey> plus, Set<LogicalKeyboardKey> minus) =>
        (_pressed.any(plus.contains) ? 1.0 : 0.0) - (_pressed.any(minus.contains) ? 1.0 : 0.0);
    _active = true;
    drive.setStick(axis(_forward, _back), axis(_left, _right));
  }

  /// [later]: called while the widget tree is being built or taken down,
  /// when listeners of the drive controller must not be notified yet.
  void _releaseAll({bool later = false}) {
    _pressed.clear();
    if (!_active) return;
    _active = false;
    final drive = _drive;
    if (drive == null) return;
    if (later) {
      scheduleMicrotask(drive.release);
    } else {
      drive.release();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _node,
      autofocus: true,
      onKeyEvent: _onKey,
      onFocusChange: (hasFocus) {
        if (!hasFocus) _releaseAll();
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) {
          if (!_node.hasFocus) _node.requestFocus();
        },
        child: widget.child,
      ),
    );
  }
}

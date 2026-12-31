import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../geometry/map_geometry.dart';
import 'map_paint.dart';
import 'map_raster.dart';
import 'place_style.dart';

/// What a map view does by itself when things change.
enum MapFollow {
  /// Keeps the whole map in view (also while it grows).
  fit,

  /// Keeps the robot in the middle.
  robot,

  /// Stays where the user moved it.
  free,
}

/// Pan and zoom of one map view.
class MapViewController extends ChangeNotifier {
  ViewTransform _transform = ViewTransform.identity;
  Size _viewport = Size.zero;
  MapRect? _bounds;
  MapPoint? _robot;
  final ValueNotifier<MapFollow> _follow = ValueNotifier(MapFollow.fit);

  /// How the view behaved before [nudgeIntoView] moved it, and where the
  /// nudge left it (so that it can be told whether the user has moved the
  /// map since). Null when there is no nudge to take back.
  MapFollow? _beforeNudge;
  ViewTransform? _afterNudge;

  /// Free screen pixels around the map when the whole map is shown.
  static const double fitPadding = 20;

  /// "Back to the robot" never shows less than this many pixels per metre.
  static const double minFollowScale = 60;

  ViewTransform get transform => _transform;
  Size get viewport => _viewport;
  ValueListenable<MapFollow> get follow => _follow;

  /// Whether the robot's position is known (the view can go to it).
  bool get hasRobot => _robot != null;

  /// Told by the view when it is laid out. Does not notify: the view repaints
  /// after layout anyway, and listeners must not be called during layout.
  void setViewport(Size size) {
    if (size == _viewport) return;
    final old = _viewport;
    _viewport = size;
    if (size.isEmpty) return;
    switch (_follow.value) {
      case MapFollow.fit:
        _refit();
      case MapFollow.robot:
        final robot = _robot;
        if (robot != null) _transform = _transform.centeredOn(robot, size);
      case MapFollow.free:
        if (old.isEmpty) {
          _refit();
        } else {
          // What was in the middle stays in the middle.
          final nudged = _transform == _afterNudge;
          _transform = _transform.panned(Offset((size.width - old.width) / 2, (size.height - old.height) / 2));
          if (nudged) _afterNudge = _transform;
        }
    }
  }

  /// The area that "show everything" shows (normally the map picture).
  void setContentBounds(MapRect? bounds, {bool notify = true}) {
    if (bounds == _bounds) return;
    _bounds = bounds;
    if (_follow.value == MapFollow.fit) {
      final before = _transform;
      _refit();
      if (notify && _transform != before) notifyListeners();
    }
  }

  /// The robot's position, or null when it is not known.
  void setRobot(MapPoint? robot, {bool notify = true}) {
    _robot = robot;
    if (robot != null && _follow.value == MapFollow.robot && !_viewport.isEmpty) {
      final next = _transform.centeredOn(robot, _viewport);
      if (next != _transform) {
        _transform = next;
        if (notify) notifyListeners();
      }
    }
  }

  void _refit() {
    if (_viewport.isEmpty) return;
    _transform = ViewTransform.fit(_bounds ?? const MapRect(-3, -3, 3, 3), _viewport, padding: fitPadding);
  }

  /// Shows the whole map and keeps doing so.
  void fitAll() {
    _follow.value = MapFollow.fit;
    _refit();
    notifyListeners();
  }

  /// Moves the picture by [delta] screen pixels (a drag of the user).
  void panBy(Offset delta) {
    _transform = _transform.panned(delta);
    _follow.value = MapFollow.free;
    notifyListeners();
  }

  /// Zooms by [factor]; the map point under [focal] stays where it is, except
  /// while the robot is followed: then the robot stays in the middle.
  void zoomAt(Offset focal, double factor) {
    final robot = _robot;
    if (_follow.value == MapFollow.robot && robot != null) {
      _transform = _transform.zoomedAt(_transform.toScreen(robot), factor);
    } else {
      _transform = _transform.zoomedAt(focal, factor);
      _follow.value = MapFollow.free;
    }
    notifyListeners();
  }

  /// Zooms around the middle of the view (the + and - buttons).
  void zoomBy(double factor) => zoomAt(_viewport.center(Offset.zero), factor);

  /// "Back to the robot": puts the robot in the middle and keeps it there
  /// until the user moves the map. Returns false when the position is unknown.
  bool followRobot() {
    final robot = _robot;
    if (robot == null || _viewport.isEmpty) return false;
    var t = _transform;
    if (t.scale < minFollowScale) t = ViewTransform(scale: minFollowScale, origin: t.origin);
    _transform = t.centeredOn(robot, _viewport);
    _follow.value = MapFollow.robot;
    notifyListeners();
    return true;
  }

  /// Puts [p] in the middle, keeping the zoom.
  void centerOn(MapPoint p) {
    if (_viewport.isEmpty) return;
    _transform = _transform.centeredOn(p, _viewport);
    _follow.value = MapFollow.free;
    notifyListeners();
  }

  /// Brings [p] into view when it is not: while it is visible (at least
  /// [margin] pixels from the edges) nothing moves.
  void reveal(MapPoint p, {double margin = 56}) {
    if (_viewport.isEmpty) return;
    final visible = (Offset.zero & _viewport).deflate(math.min(margin, _viewport.shortestSide / 4));
    if (!visible.contains(_transform.toScreen(p))) centerOn(p);
  }

  /// Moves the picture just far enough that the screen point [at] is at
  /// least [margin] pixels inside the view; nothing moves when it already
  /// is. Returns whether the picture moved.
  ///
  /// For handles that are drawn at a fixed distance from something on the
  /// map: near the edge of the view they would otherwise be out of reach.
  ///
  /// The view then stays where it is, like after a drag of the user, until
  /// [undoNudge] takes it back to what it did before.
  bool nudgeIntoView(Offset at, {double margin = 30}) {
    if (_viewport.isEmpty) return false;
    final m = math.min(margin, _viewport.shortestSide / 4);
    double shift(double v, double size) => v < m ? m - v : (v > size - m ? size - m - v : 0.0);
    final delta = Offset(shift(at.dx, _viewport.width), shift(at.dy, _viewport.height));
    if (delta == Offset.zero) return false;
    // A second nudge on top of the first keeps what was remembered; a view
    // the user has moved in between is theirs.
    if (_transform != _afterNudge) _beforeNudge = _follow.value;
    _transform = _transform.panned(delta);
    _afterNudge = _transform;
    _follow.value = MapFollow.free;
    notifyListeners();
    return true;
  }

  /// Ends what [nudgeIntoView] did: the view shows the whole map or follows
  /// the robot again, as it did before. A map that the user has moved or
  /// zoomed since stays as they left it.
  void undoNudge() {
    final before = _beforeNudge;
    final untouched = _afterNudge != null && _transform == _afterNudge;
    _beforeNudge = null;
    _afterNudge = null;
    if (!untouched) return;
    switch (before) {
      case MapFollow.fit:
        fitAll();
      case MapFollow.robot:
        followRobot();
      case MapFollow.free || null:
        break;
    }
  }

  @override
  void dispose() {
    _follow.dispose();
    super.dispose();
  }
}

/// A drag on the map that a screen has taken over (instead of moving the
/// map): moving a piece of furniture, turning an arrow, ...
class MapDrag {
  MapDrag({required this.onUpdate, this.onEnd});

  final void Function(MapHit hit) onUpdate;
  final VoidCallback? onEnd;
}

/// Extra drawing of a screen on top of the map (handles, previews).
typedef MapOverlayPainter = void Function(Canvas canvas, Size size, ViewTransform transform, LabelCache labels);

/// The map widget shared by all screens.
///
/// It shows the map picture (pixel-crisp, y axis up), places, the planned
/// path, lidar points and the robot, and can be moved with a drag, zoomed
/// with two fingers or the mouse wheel. Everything live is read from
/// listenables, so only this widget repaints when the robot moves.
class MapView extends StatefulWidget {
  const MapView({
    super.key,
    required this.controller,
    this.raster,
    this.pose,
    this.scan,
    this.nav,
    this.status,
    this.places = const [],
    this.selectedPlaceId,
    this.highlightedPlaceId,
    this.routeStops = const [],
    this.overlay,
    this.repaint,
    this.onTap,
    this.onLongPress,
    this.onDragStart,
    this.emptyText = '地図は表示されていません',
    this.emptyTextAlignment = Alignment.center,
  });

  final MapViewController controller;
  final ValueListenable<DecodedMap?>? raster;
  final ValueListenable<pb.RobotPose>? pose;

  /// Lidar points x0, y0, x1, y1, ... in the map frame.
  final ValueListenable<Float32List>? scan;
  final ValueListenable<pb.NavStatus>? nav;

  /// Source of the robot's size (`SystemStatus.robot`).
  final ValueListenable<pb.SystemStatus>? status;

  final List<pb.Place> places;
  final String? selectedPlaceId;
  final String? highlightedPlaceId;

  /// Ids of the places of a route, in order; drawn as numbered stops.
  final List<String> routeStops;

  final MapOverlayPainter? overlay;

  /// Repaints the map when it fires (for state that [overlay] draws, and for
  /// places that are changed in place).
  final Listenable? repaint;

  final void Function(MapHit hit)? onTap;
  final void Function(MapHit hit)? onLongPress;

  /// Asked when a one-finger drag starts, with the position where the finger
  /// went down. Return a [MapDrag] to take the drag; null moves the map.
  final MapDrag? Function(MapHit down)? onDragStart;

  /// Shown instead of a map while there is none.
  final String emptyText;

  /// Where [emptyText] is (away from the middle where something lies on the
  /// map there, such as a joystick).
  final Alignment emptyTextAlignment;

  @override
  State<MapView> createState() => MapViewState();
}

class MapViewState extends State<MapView> {
  final LabelCache _labels = LabelCache();
  late Listenable _repaint;

  Offset _down = Offset.zero;
  int _pointers = 0;
  bool _multiTouch = false;
  MapDrag? _drag;
  double _lastScale = 1;

  /// The pan and zoom in effect (for tests and for screens).
  ViewTransform get transform => widget.controller.transform;

  @override
  void initState() {
    super.initState();
    _attach(notify: false);
  }

  @override
  void didUpdateWidget(MapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.raster != widget.raster ||
        oldWidget.pose != widget.pose ||
        oldWidget.scan != widget.scan ||
        oldWidget.nav != widget.nav ||
        oldWidget.status != widget.status ||
        oldWidget.repaint != widget.repaint) {
      _detach(oldWidget);
      _attach(notify: false);
    } else if (widget.raster?.value == null) {
      // Without a picture the places decide what "everything" is.
      widget.controller.setContentBounds(_contentBounds(), notify: false);
    }
  }

  @override
  void dispose() {
    _detach(widget);
    _labels.dispose();
    super.dispose();
  }

  void _attach({required bool notify}) {
    widget.raster?.addListener(_onRaster);
    widget.pose?.addListener(_onPose);
    _repaint = Listenable.merge([
      widget.controller,
      widget.raster,
      widget.pose,
      widget.scan,
      widget.nav,
      widget.status,
      widget.repaint,
    ]);
    widget.controller.setContentBounds(_contentBounds(), notify: notify);
    _onPose(notify: notify);
  }

  void _detach(MapView w) {
    w.raster?.removeListener(_onRaster);
    w.pose?.removeListener(_onPose);
  }

  MapRect? _contentBounds() {
    final map = widget.raster?.value;
    if (map != null && map.geometry.isValid) return map.geometry.bounds;
    return MapRect.around(widget.places.map((p) => p.pose.point))?.inflated(1);
  }

  void _onRaster() {
    widget.controller.setContentBounds(_contentBounds());
    if (mounted) setState(() {}); // the "no map" text
  }

  void _onPose({bool notify = true}) {
    final p = widget.pose?.value;
    widget.controller.setRobot(p != null && p.valid ? p.pose.point : null, notify: notify);
  }

  MapHit _hit(Offset local) {
    final t = widget.controller.transform;
    return MapHit(screen: local, map: t.toMap(local), transform: t);
  }

  // ---- gestures -------------------------------------------------------------

  void _onPointerDown(PointerDownEvent event) {
    _pointers++;
    if (_pointers == 1) {
      _down = event.localPosition;
      _multiTouch = false;
    } else {
      _multiTouch = true;
    }
  }

  void _onPointerUp(PointerEvent event) {
    _pointers = math.max(0, _pointers - 1);
  }

  void _onSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      GestureBinding.instance.pointerSignalResolver.register(event, (e) {
        final dy = (e as PointerScrollEvent).scrollDelta.dy;
        if (dy != 0) widget.controller.zoomAt(e.localPosition, math.exp(-dy / 300));
      });
    } else if (event is PointerScaleEvent) {
      GestureBinding.instance.pointerSignalResolver.register(event, (e) {
        widget.controller.zoomAt(e.localPosition, (e as PointerScaleEvent).scale);
      });
    }
  }

  void _onScaleStart(ScaleStartDetails details) {
    _lastScale = 1;
    _drag = null;
    final ask = widget.onDragStart;
    if (ask != null && details.pointerCount == 1 && !_multiTouch) {
      final drag = ask(_hit(_down));
      if (drag != null) {
        _drag = drag;
        drag.onUpdate(_hit(details.localFocalPoint));
      }
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final drag = _drag;
    if (drag != null) {
      if (details.pointerCount == 1) drag.onUpdate(_hit(details.localFocalPoint));
      return;
    }
    if (details.focalPointDelta != Offset.zero) {
      widget.controller.panBy(details.focalPointDelta);
    }
    if (details.pointerCount > 1 && details.scale > 0) {
      final factor = details.scale / _lastScale;
      _lastScale = details.scale;
      if (factor != 1) widget.controller.zoomAt(details.localFocalPoint, factor);
    }
  }

  void _onScaleEnd(ScaleEndDetails details) {
    final drag = _drag;
    _drag = null;
    drag?.onEnd?.call();
  }

  // ---- build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final theme = Theme.of(context);
    final onTap = widget.onTap;
    final onLongPress = widget.onLongPress;
    return LayoutBuilder(
      builder: (context, constraints) {
        widget.controller.setViewport(constraints.biggest);
        final wide = constraints.maxWidth >= 560 && constraints.maxHeight >= 300;
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Semantics(
                label: '地図',
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: Listener(
                    onPointerDown: _onPointerDown,
                    onPointerUp: _onPointerUp,
                    onPointerCancel: _onPointerUp,
                    onPointerSignal: _onSignal,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      // Where the map is touched matters, and an accessibility
                      // "activate" has no position: with the gestures offered
                      // as semantic actions, browsers with accessibility
                      // switched on would turn every tap into a tap on the
                      // middle of the map.
                      excludeFromSemantics: true,
                      onTapUp: onTap == null ? null : (d) => onTap(_hit(d.localPosition)),
                      onLongPressStart: onLongPress == null ? null : (d) => onLongPress(_hit(d.localPosition)),
                      onScaleStart: _onScaleStart,
                      onScaleUpdate: _onScaleUpdate,
                      onScaleEnd: _onScaleEnd,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _MapPainter(view: widget, labels: _labels, dpr: dpr, repaint: _repaint),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.raster != null && widget.raster!.value == null)
                IgnorePointer(
                  child: Align(
                    alignment: widget.emptyTextAlignment,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        widget.emptyText,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(color: const Color(0xFF51626C)),
                      ),
                    ),
                  ),
                ),
              // Without a picture there is nothing to go to.
              if (widget.raster == null || widget.raster!.value != null)
                Positioned(
                  top: 8,
                  right: 8,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([widget.controller.follow, widget.pose]),
                    builder: (context, _) {
                      // A button is on the map only while it would change
                      // something: the map is small on a phone.
                      final follow = widget.controller.follow.value;
                      final robotKnown = widget.pose?.value.valid ?? false;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (robotKnown && follow != MapFollow.robot)
                            _MapButton(
                              icon: Icons.my_location,
                              label: '現在地へ戻る',
                              onPressed: widget.controller.followRobot,
                            ),
                          if (follow != MapFollow.fit)
                            _MapButton(icon: Icons.fit_screen, label: '全体を表示', onPressed: widget.controller.fitAll),
                          if (wide) ...[
                            _MapButton(icon: Icons.add, label: '拡大', onPressed: () => widget.controller.zoomBy(1.4)),
                            _MapButton(
                              icon: Icons.remove,
                              label: '縮小',
                              onPressed: () => widget.controller.zoomBy(1 / 1.4),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// A labelled button lying on the map.
class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final color = enabled ? scheme.onSurface : scheme.onSurface.withValues(alpha: 0.38);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: scheme.surface.withValues(alpha: enabled ? 0.96 : 0.8),
        elevation: enabled ? 2 : 0,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20, color: color),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({required this.view, required this.labels, required this.dpr, required Listenable repaint})
    : super(repaint: repaint);

  final MapView view;
  final LabelCache labels;
  final double dpr;

  @override
  void paint(Canvas canvas, Size size) {
    final t = view.controller.transform;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = MapColors.unknown);

    final map = view.raster?.value;
    if (map != null && map.geometry.isValid) {
      // One map cell on at least one device pixel: draw the cells as crisp
      // squares. Smaller: let the engine average, or thin walls would flicker.
      final devicePixelsPerCell = t.scale * map.geometry.resolution * dpr;
      canvas.drawImageRect(
        map.image,
        Rect.fromLTWH(0, 0, map.image.width.toDouble(), map.image.height.toDouble()),
        t.imageRect(map.geometry),
        Paint()
          ..isAntiAlias = false
          ..filterQuality = devicePixelsPerCell >= 1 ? FilterQuality.none : FilterQuality.medium,
      );
    }

    final selectedId = view.selectedPlaceId;
    final highlightedId = view.highlightedPlaceId;
    pb.Place? selected;
    for (final rects in const [true, false]) {
      for (final p in view.places) {
        if (p.isRect != rects) continue;
        if (selectedId != null && p.id == selectedId) {
          selected = p;
          continue;
        }
        paintPlace(canvas, t, labels, p, highlighted: highlightedId != null && p.id == highlightedId);
      }
    }
    // The selected place is drawn last and without its name: its handles need
    // the room, and the panel next to the map shows the name.
    if (selected != null) paintPlace(canvas, t, labels, selected, selected: true, showLabel: false);

    _paintRoute(canvas, t);

    final nav = view.nav?.value;
    if (nav != null && nav.isActive) {
      paintPolyline(canvas, t, nav.pathXy, color: PlaceColors.path);
      if (nav.goalIsSet) paintGoal(canvas, t, nav.goal.mapPose);
    }

    final scan = view.scan?.value;
    if (scan != null) paintScan(canvas, t, scan);

    final pose = view.pose?.value;
    if (pose != null && pose.valid) {
      paintRobot(canvas, t, pose.pose.mapPose, RobotShape.of(view.status?.value.robot ?? pb.RobotInfo()));
    }

    view.overlay?.call(canvas, size, t, labels);
    // A scale says nothing while there is nothing to measure.
    if (map != null || view.places.isNotEmpty) paintScaleBar(canvas, size, t, labels);
    canvas.restore();
  }

  void _paintRoute(Canvas canvas, ViewTransform t) {
    if (view.routeStops.isEmpty) return;
    final byId = {for (final p in view.places) p.id: p};
    final points = <Offset>[];
    final numbers = <String, List<int>>{};
    for (var i = 0; i < view.routeStops.length; i++) {
      final place = byId[view.routeStops[i]];
      if (place == null) continue;
      points.add(t.toScreen(place.pose.point));
      numbers.putIfAbsent(place.id, () => []).add(i + 1);
    }
    final line = Paint()
      ..color = PlaceColors.route
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final d = b - a;
      if (d.distance < 1) continue;
      canvas.drawLine(a, b, line);
      // An arrow head in the middle shows the direction of travel.
      final dir = d / d.distance;
      final normal = Offset(-dir.dy, dir.dx);
      final mid = a + d / 2;
      canvas.drawPath(
        Path()..addPolygon([mid + dir * 7, mid - dir * 5 + normal * 6, mid - dir * 5 - normal * 6], true),
        Paint()..color = PlaceColors.route,
      );
    }
    numbers.forEach((id, list) {
      paintBadge(canvas, labels, list.join('·'), badgeAnchor(t, byId[id]!));
    });
  }

  @override
  bool shouldRepaint(_MapPainter oldDelegate) => true;
}

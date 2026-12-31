import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../generated/nav.pb.dart' as pb;
import '../map/map_raster.dart';
import 'app_scope.dart';
import 'breakpoints.dart';

/// A message in the middle of a screen: nothing to show, or not possible now.
class CenteredNote extends StatelessWidget {
  const CenteredNote({
    super.key,
    this.icon,
    required this.title,
    this.text,
    this.actions = const [],
    this.busy = false,
  });

  final IconData? icon;
  final String title;
  final String? text;
  final List<Widget> actions;

  /// Shows a spinner instead of [icon].
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const Padding(padding: EdgeInsets.only(bottom: 16), child: CircularProgressIndicator())
              else if (icon != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
                ),
              Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
              if (text != null && text!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  text!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: actions),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Switching..." with the server's progress text.
class SwitchingNote extends StatelessWidget {
  const SwitchingNote({super.key, required this.status, this.actions = const []});

  final pb.SystemStatus status;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return CenteredNote(
      busy: true,
      title: '準備しています…',
      text: status.modeDetail.isEmpty ? '数秒かかります。そのままお待ちください' : '${status.modeDetail}\n数秒かかります。そのままお待ちください',
      actions: actions,
    );
  }
}

/// A map next to (windows that are wide or on their side) or above (upright
/// phones and tablets) a panel of controls.
///
/// The map gets the larger share. The panel can be folded away with a button
/// at the corner of the map, which then has all the room; what the panel
/// shows stays as it is meanwhile. Map and panel keep their state when the
/// arrangement changes (the device is turned).
class MapAndPanel extends StatefulWidget {
  const MapAndPanel({
    super.key,
    required this.map,
    required this.panel,
    this.mapFlex = 55,
    this.panelFlex = 45,
    this.panelMaxHeight,
    this.panelWidth,
    this.revealOn,
    this.floating,
  });

  final Widget map;
  final Widget panel;

  /// Shares of the height while the panel is below the map.
  final int mapFlex;
  final int panelFlex;

  /// The panel below the map is never higher than this (for panels with
  /// little in them).
  final double? panelMaxHeight;

  /// Width of the panel beside the map; null takes [WindowLayout.sidePanelWidth].
  /// It never gets more than half of the width.
  final double? panelWidth;

  /// When this value changes, a panel that is folded away opens again (for
  /// moments in which the user needs what is in it).
  final Object? revealOn;

  /// Something that lies on top of map and panel, such as a joystick. It is
  /// told where the map is and gets all the room (it must let touches through
  /// where it shows nothing).
  final Widget Function(BuildContext context, Rect mapArea)? floating;

  /// The keys of the button that folds the panel away and opens it, and of
  /// the room of the map and of the panel (for tests).
  static const Key toggleKey = ValueKey<String>('panel-toggle');
  static const Key mapSlotKey = ValueKey<String>('map-slot');
  static const Key panelSlotKey = ValueKey<String>('panel-slot');

  /// Whether a window of this size shows the panel beside the map.
  static bool isWide(Size size) => WindowLayout(size).sideBySide;

  @override
  State<MapAndPanel> createState() => _MapAndPanelState();
}

class _MapAndPanelState extends State<MapAndPanel> {
  bool _folded = false;

  @override
  void didUpdateWidget(MapAndPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revealOn != oldWidget.revealOn) _folded = false;
  }

  @override
  Widget build(BuildContext context) {
    final divider = Theme.of(context).colorScheme.outlineVariant;
    final layout = WindowLayout.of(context);
    final side = layout.sideBySide;
    return LayoutBuilder(
      builder: (context, constraints) {
        final all = constraints.biggest;
        // The panel always has its full size, also while it is folded away
        // (it is then merely not shown), so that it is never laid out in no
        // room at all.
        final Size panelSize;
        if (side) {
          panelSize = Size(math.min(widget.panelWidth ?? layout.sidePanelWidth, all.width / 2), all.height);
        } else {
          final share = all.height * widget.panelFlex / (widget.mapFlex + widget.panelFlex);
          panelSize = Size(all.width, math.min(share, widget.panelMaxHeight ?? double.infinity));
        }
        final shown = _folded ? Size.zero : panelSize;
        final line = _folded ? 0.0 : 1.0;
        final mapArea = side
            ? Rect.fromLTWH(0, 0, math.max(0, all.width - shown.width - line), all.height)
            : Rect.fromLTWH(0, 0, all.width, math.max(0, all.height - shown.height - line));
        final floating = widget.floating;

        // The same widgets in the same order for both arrangements: only
        // numbers change when the device is turned, no state is lost.
        return Stack(
          fit: StackFit.expand,
          children: [
            Flex(
              direction: side ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: KeyedSubtree(key: MapAndPanel.mapSlotKey, child: widget.map),
                ),
                SizedBox(
                  width: side ? line : null,
                  height: side ? null : line,
                  child: ColoredBox(color: divider),
                ),
                SizedBox(
                  key: MapAndPanel.panelSlotKey,
                  width: side ? shown.width : null,
                  height: side ? null : shown.height,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      minWidth: panelSize.width,
                      maxWidth: panelSize.width,
                      minHeight: panelSize.height,
                      maxHeight: panelSize.height,
                      child: ExcludeFocus(
                        excluding: _folded,
                        child: Offstage(offstage: _folded, child: widget.panel),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              right: (side ? shown.width + line : 0) + 8,
              bottom: (side ? 0 : shown.height + line) + 8,
              child: _PanelToggle(
                key: MapAndPanel.toggleKey,
                folded: _folded,
                side: side,
                onPressed: () => setState(() => _folded = !_folded),
              ),
            ),
            Positioned.fill(child: floating == null ? const SizedBox.shrink() : floating(context, mapArea)),
          ],
        );
      },
    );
  }
}

/// The button at the corner of the map that folds the panel away or opens it.
class _PanelToggle extends StatelessWidget {
  const _PanelToggle({super.key, required this.folded, required this.side, required this.onPressed});

  final bool folded;
  final bool side;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final IconData icon;
    if (side) {
      icon = folded ? Icons.chevron_left : Icons.chevron_right;
    } else {
      icon = folded ? Icons.expand_less : Icons.expand_more;
    }
    return Tooltip(
      message: folded ? 'パネルを開く' : 'パネルをたたんで地図を広くする',
      child: Material(
        color: scheme.surface.withValues(alpha: 0.96),
        elevation: 2,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: folded ? 12 : 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 24, color: scheme.onSurface),
                  if (folded) ...[
                    const SizedBox(width: 4),
                    Text(
                      'パネル',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: scheme.onSurface),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small preview of a saved map (`MapInfo.thumbnail_png`), recoloured
/// like the big map.
class MapThumbnail extends StatefulWidget {
  const MapThumbnail({super.key, required this.png, this.size = 72});

  final List<int> png;
  final double size;

  @override
  State<MapThumbnail> createState() => _MapThumbnailState();
}

class _MapThumbnailState extends State<MapThumbnail> {
  ui.Image? _image;
  int _generation = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      unawaited(_decode());
    }
  }

  @override
  void didUpdateWidget(MapThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.png, widget.png) && !_sameBytes(oldWidget.png, widget.png)) {
      unawaited(_decode());
    }
  }

  static bool _sameBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _decode() async {
    final generation = ++_generation;
    final decode = AppScope.of(context).decodeMap;
    ui.Image? image;
    if (widget.png.isNotEmpty) {
      try {
        image = await decode(Uint8List.fromList(widget.png));
      } catch (_) {
        image = null;
      }
    }
    if (!mounted || generation != _generation) {
      image?.dispose();
      return;
    }
    final old = _image;
    setState(() => _image = image);
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  @override
  void dispose() {
    _generation++;
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: widget.size,
        height: widget.size,
        color: MapColors.unknown,
        child: image == null
            ? const Icon(Icons.map_outlined, color: Color(0xFF7C8B93))
            : RawImage(image: image, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
      ),
    );
  }
}

/// A title above a group of controls.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A map with a hint line above it. The hint has room of its own, so it
/// never hides a part of the map (the robot may be anywhere on it).
class MapWithHint extends StatelessWidget {
  const MapWithHint({super.key, required this.map, this.hint});

  final Widget map;
  final Widget? hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?hint,
        Expanded(child: map),
      ],
    );
  }
}

/// The hint line of a map: what a tap on the map will do right now.
class MapBanner extends StatelessWidget {
  const MapBanner({super.key, required this.text, this.icon = Icons.touch_app, this.action});

  final String text;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primaryContainer,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, action == null ? 7 : 0, action == null ? 12 : 4, action == null ? 7 : 0),
        child: Row(
          children: [
            Icon(icon, size: 20, color: scheme.onPrimaryContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: TextStyle(color: scheme.onPrimaryContainer, fontSize: 14, height: 1.3)),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

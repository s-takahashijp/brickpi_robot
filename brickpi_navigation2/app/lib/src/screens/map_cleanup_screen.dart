import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../api/fake/png_encoder.dart';
import '../api/pb_ext.dart';
import '../api/robot_api.dart';
import '../geometry/map_geometry.dart';
import '../map/grey_png.dart';
import '../map/map_paint.dart';
import '../map/map_pixels.dart';
import '../map/map_raster.dart';
import '../map/map_view.dart';
import '../state/map_cleanup_model.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

/// "地図の掃除": cleaning up the picture of one saved map by hand. Specks are
/// rubbed out (or removed automatically), missing walls are drawn in, and
/// the result is saved on the server, which keeps the original.
class MapCleanupScreen extends StatefulWidget {
  const MapCleanupScreen({super.key, required this.mapName, this.makeImage});

  /// The saved map to clean up.
  final String? mapName;

  /// Makes the picture on screen from the cells; null means the usual way.
  final GreyImageMaker? makeImage;

  @override
  State<MapCleanupScreen> createState() => _MapCleanupScreenState();
}

class _MapCleanupScreenState extends State<MapCleanupScreen> with BusyState {
  /// A second finger that comes down this soon after the first means "move
  /// the map": what the first finger drew until then is taken back.
  static const Duration _twoFingerGrace = Duration(milliseconds: 500);

  final MapViewController _view = MapViewController();

  /// Where the brush is (inside the map view), null when it is not shown.
  final ValueNotifier<Offset?> _cursor = ValueNotifier(null);

  MapCleanupModel? _model;
  CleanupRaster? _raster;
  bool _loading = true;
  String? _error;
  bool _leaving = false;

  int _pointers = 0;
  Duration _firstDown = Duration.zero;

  String get _name => widget.mapName ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _raster?.dispose();
    _model?.dispose();
    _cursor.dispose();
    _view.dispose();
    super.dispose();
  }

  // ---- loading --------------------------------------------------------------

  /// The picture on screen is normally made straight from the cells. Where
  /// the app was given another decoder for map pictures (the widget tests),
  /// that one is used, by way of a PNG.
  GreyImageMaker _imageMaker(AppServices services) {
    final own = widget.makeImage;
    if (own != null) return own;
    if (services.decodeMap == decodeMapPng) return greyToMapImage;
    return (grey, width, height) => services.decodeMap(encodeGreyPng(width, height, grey));
  }

  Future<(MapGeometry, Uint8List)> _fetch(RobotApi api) async {
    final image = await api.getMap(_name);
    final png = Uint8List.fromList(image.png);
    final picture = decodeGreyPng(png) ?? await decodeGreyWithEngine(png);
    final geometry = geometryOf(image);
    if (!geometry.isValid || picture.width != geometry.width || picture.height != geometry.height) {
      throw const FormatException('the picture does not have the size of the map');
    }
    return (geometry, picture.pixels);
  }

  Future<void> _load() async {
    final services = AppScope.of(context);
    if (_name.isEmpty) {
      setState(() {
        _loading = false;
        _error = '地図が選ばれていません。「地図の管理」から開いてください。';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    // Whether the map was cleaned up before is told by the list of maps.
    unawaited(services.maps.refresh());
    try {
      final (geometry, pixels) = await _fetch(services.api);
      if (!mounted) return;
      final model = MapCleanupModel(geometry: geometry, pixels: pixels);
      final raster = CleanupRaster(model, name: _name, makeImage: _imageMaker(services));
      final oldRaster = _raster;
      final oldModel = _model;
      setState(() {
        _model = model;
        _raster = raster;
        _loading = false;
      });
      oldRaster?.dispose();
      oldModel?.dispose();
    } on ApiException catch (e) {
      if (mounted) setState(() => _fail(e.userMessage));
    } catch (_) {
      if (mounted) setState(() => _fail('地図の絵を読み取れませんでした。'));
    }
  }

  void _fail(String message) {
    _loading = false;
    _error = message;
  }

  // ---- actions --------------------------------------------------------------

  Future<void> _save() async {
    final model = _model;
    if (model == null) return;
    final services = AppScope.of(context);
    model.endStroke();
    // A copy: what is sent must not change while the call is under way.
    final grey = Uint8List.fromList(model.pixels);
    final g = model.geometry;
    final ok = await runAck(
      services,
      () => services.api.saveMapImage(_name, g.width, g.height, grey),
      success: '地図を保存しました',
    );
    if (!ok) return;
    // Only what was sent is saved; a change made meanwhile stays unsaved.
    if (_sameBytes(grey, model.pixels)) model.markSaved();
    await services.maps.refresh();
  }

  static bool _sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _restore() async {
    final model = _model;
    if (model == null) return;
    final services = AppScope.of(context);
    final yes = await confirm(
      context,
      title: '作った時の状態に戻しますか?',
      message: '「$_name」を、地図を作った時の絵に戻します。これまでの掃除(保存していない分も)はすべて消えます。',
      yes: '元の地図に戻す',
      danger: true,
    );
    if (!yes) return;
    final ok = await runAck(services, () => services.api.restoreMap(_name), success: '作った時の状態に戻しました');
    if (!ok) return;
    unawaited(services.maps.refresh());
    try {
      final (geometry, pixels) = await _fetch(services.api);
      if (!mounted) return;
      if (geometry == model.geometry) {
        model.reset(pixels);
      } else {
        await _load();
      }
    } on ApiException catch (e) {
      services.messenger.error(e.userMessage);
    } catch (_) {
      services.messenger.error('地図の絵を読み取れませんでした。');
    }
  }

  Future<void> _removeSpecks() async {
    final model = _model;
    if (model == null) return;
    final services = AppScope.of(context);
    model.endStroke();
    final strength = await showDialog<SpeckStrength>(
      context: context,
      builder: (context) => _SpeckDialog(model: model),
    );
    if (strength == null || !mounted) return;
    final removed = model.removeSpecks(strength);
    if (removed.isEmpty) {
      services.messenger.info('消せる小さなゴミは見つかりませんでした');
    } else {
      services.messenger.success('小さなゴミを ${removed.groups} か所(${removed.cells.length} マス)消しました');
    }
  }

  Future<void> _askToLeave() async {
    final yes = await confirm(
      context,
      title: '保存せずに戻りますか?',
      message: '保存していない変更は失われます。',
      yes: '保存せずに戻る',
      no: '掃除を続ける',
      danger: true,
    );
    if (!yes || !mounted) return;
    setState(() => _leaving = true);
    // The route may be left only once this screen was rebuilt without its
    // "do not leave" mark.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  // ---- drawing on the map ---------------------------------------------------

  void _onPointerDown(PointerDownEvent event) {
    _pointers++;
    if (_pointers == 1) {
      _firstDown = event.timeStamp;
      return;
    }
    // Two fingers move the map (the map view does that by itself).
    final model = _model;
    if (model == null || !model.strokeActive) return;
    if (event.timeStamp - _firstDown <= _twoFingerGrace) {
      model.cancelStroke();
    } else {
      model.endStroke();
    }
    _cursor.value = null;
  }

  void _onPointerUp(PointerEvent event) {
    _pointers = math.max(0, _pointers - 1);
    // A finger takes its brush along; the mouse pointer stays where it is.
    if (event.kind != PointerDeviceKind.mouse) _cursor.value = null;
  }

  MapDrag? _onDragStart(MapHit down) {
    final model = _model;
    if (model == null || !model.tool.draws) return null;
    model.beginStroke(down.map);
    _cursor.value = down.screen;
    return MapDrag(
      onUpdate: (hit) {
        if (!model.strokeActive) return;
        model.extendStroke(hit.map);
        _cursor.value = hit.screen;
      },
      onEnd: model.endStroke,
    );
  }

  void _onTap(MapHit hit) {
    final model = _model;
    if (model == null || !model.tool.draws) return;
    model
      ..beginStroke(hit.map)
      ..endStroke();
  }

  /// The outline of the brush under the finger or the mouse pointer.
  void _paintBrush(Canvas canvas, Size size, ViewTransform t, LabelCache labels) {
    final model = _model;
    final at = _cursor.value;
    if (model == null || at == null || !model.tool.draws) return;
    final radius = math.max(model.brush.diameter / 2 * t.scale, 3.0);
    canvas
      ..drawCircle(
        at,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = const Color(0xE6FFFFFF),
      )
      ..drawCircle(
        at,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFD84315),
      );
  }

  // ---- build ----------------------------------------------------------------

  static String _hintFor(CleanupTool tool) => switch (tool) {
    CleanupTool.move => '指でなぞると地図が動きます。2本指やホイールで拡大・縮小できます。',
    CleanupTool.erase => 'なぞった所が床(白)になります。2本指で地図を動かせます。',
    CleanupTool.wall => 'なぞった所が壁(黒)になります。2本指で地図を動かせます。',
    CleanupTool.unknown => 'なぞった所が未確認(灰色)に戻ります。2本指で地図を動かせます。',
  };

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final session = services.session;
    final model = _model;
    return ListenableBuilder(
      listenable: Listenable.merge([model, services.maps, session.status]),
      builder: (context, _) {
        final dirty = model?.dirty ?? false;
        final edited = services.maps.items.any((m) => m.name == _name && m.edited);
        final status = session.status.value;
        final inUse = status.isNavigation && status.activeMap == _name;
        return PopScope<void>(
          canPop: !dirty || _leaving,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !_leaving) unawaited(_askToLeave());
          },
          child: Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  const Text('地図の掃除'),
                  if (_name.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        _name,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                if (model != null) ...[
                  FilledButton.icon(
                    onPressed: dirty && !busy ? () => guard(_save) : null,
                    icon: const Icon(Icons.save),
                    label: const Text('保存'),
                  ),
                  PopupMenuButton<int>(
                    tooltip: 'その他',
                    onSelected: (_) => guard(_restore),
                    itemBuilder: (context) => [
                      PopupMenuItem<int>(
                        value: 0,
                        enabled: edited && !busy,
                        child: Text(edited ? '作った時の状態に戻す' : '作った時の状態に戻す(まだ変更されていません)'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(width: 4),
              ],
            ),
            body: _body(model, inUse: inUse),
          ),
        );
      },
    );
  }

  Widget _body(MapCleanupModel? model, {required bool inUse}) {
    if (_error != null) {
      return CenteredNote(
        icon: Icons.map_outlined,
        title: _error!,
        actions: [
          if (_name.isNotEmpty) FilledButton(onPressed: _load, child: const Text('もう一度読み込む')),
          OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('戻る')),
        ],
      );
    }
    if (_loading || model == null) return const CenteredNote(busy: true, title: '読み込んでいます…');

    final map = MapWithHint(
      hint: inUse
          ? const MapBanner(icon: Icons.warning_amber, text: 'この地図は移動に使用中です。保存するには、先に移動を終了してください。')
          : MapBanner(icon: model.tool.draws ? Icons.brush : Icons.pan_tool_alt, text: _hintFor(model.tool)),
      map: Listener(
        onPointerDown: _onPointerDown,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerUp,
        child: MouseRegion(
          onHover: (event) => _cursor.value = event.localPosition,
          onExit: (_) => _cursor.value = null,
          child: MapView(
            controller: _view,
            raster: _raster,
            overlay: _paintBrush,
            repaint: Listenable.merge([_cursor, model]),
            onTap: _onTap,
            onDragStart: _onDragStart,
            emptyText: '地図を準備しています…',
          ),
        ),
      ),
    );

    final divider = Theme.of(context).colorScheme.outlineVariant;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        // Beside the map where the screen is wider than high (a phone held
        // sideways, a tablet, a desktop), below it otherwise.
        final beside = size.width >= 840 || (size.width >= 480 && size.width > size.height);
        if (beside) {
          // A phone held sideways is low: there the panel is a little wider
          // and packed, so that every tool is on screen without scrolling.
          final low = size.height < 420;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: map),
              VerticalDivider(width: 1, thickness: 1, color: divider),
              SizedBox(
                width: low ? math.min(290.0, size.width * 0.46) : (size.width >= 840 ? 280 : 236),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                  child: _ToolPanel(
                    model: model,
                    layout: low ? _PanelLayout.besideLow : _PanelLayout.beside,
                    onRemoveSpecks: _removeSpecks,
                  ),
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: map),
            Divider(height: 1, thickness: 1, color: divider),
            ConstrainedBox(
              // On a very low screen the tools scroll and the map keeps a part.
              constraints: BoxConstraints(maxHeight: math.max(size.height * 0.6, 64)),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                child: _ToolPanel(model: model, layout: _PanelLayout.below, onRemoveSpecks: _removeSpecks),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Where the tool panel stands.
enum _PanelLayout {
  /// Below the map: wide and low.
  below,

  /// Beside the map, with room: narrow and high, with titles.
  beside,

  /// Beside the map on a low screen: packed.
  besideLow,
}

/// The tools: what the finger does, how wide the brush is, undo and redo,
/// and the automatic removal of specks.
class _ToolPanel extends StatelessWidget {
  const _ToolPanel({required this.model, required this.layout, required this.onRemoveSpecks});

  final MapCleanupModel model;

  final _PanelLayout layout;
  final VoidCallback onRemoveSpecks;

  static const List<(CleanupTool, IconData, String)> _tools = [
    (CleanupTool.move, Icons.pan_tool_alt, '地図を動かす'),
    (CleanupTool.erase, Icons.auto_fix_normal, '消しゴム'),
    (CleanupTool.wall, Icons.edit, '壁を描く'),
    (CleanupTool.unknown, Icons.blur_on, '未確認に戻す'),
  ];

  static const List<(BrushSize, double, String)> _brushes = [
    (BrushSize.small, 7, '小'),
    (BrushSize.medium, 12, '中'),
    (BrushSize.large, 18, '大'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const gap = SizedBox(width: 6, height: 6);

    Widget tool((CleanupTool, IconData, String) t) => Expanded(
      child: _Choice(
        icon: Icon(t.$2, size: 22),
        label: t.$3,
        selected: model.tool == t.$1,
        onTap: () => model.tool = t.$1,
      ),
    );

    Widget brush((BrushSize, double, String) b) {
      final selected = model.brush == b.$1;
      final enabled = model.tool.draws;
      final dot = !enabled
          ? scheme.onSurface.withValues(alpha: 0.38)
          : (selected ? scheme.onPrimary : scheme.onSurfaceVariant);
      return _Choice(
        icon: SizedBox(
          width: 22,
          height: 22,
          child: Center(
            child: Container(
              width: b.$2,
              height: b.$2,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
          ),
        ),
        label: b.$3,
        tooltip: '太さ:${b.$3}(${(b.$1.diameter * 100).round()} cm)',
        selected: selected,
        onTap: enabled ? () => model.brush = b.$1 : null,
      );
    }

    final undo = _Choice(
      icon: const Icon(Icons.undo, size: 22),
      label: '元に戻す',
      onTap: model.canUndo ? model.undo : null,
    );
    final redo = _Choice(
      icon: const Icon(Icons.redo, size: 22),
      label: 'やり直す',
      onTap: model.canRedo ? model.redo : null,
    );
    final specks = OutlinedButton.icon(
      onPressed: onRemoveSpecks,
      icon: const Icon(Icons.auto_awesome),
      label: const Text('小さなゴミを自動で消す'),
    );
    final brushLabel = Text('太さ', style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant));

    if (layout == _PanelLayout.beside) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SectionTitle('指やマウスですること'),
          Row(children: [tool(_tools[0]), gap, tool(_tools[1])]),
          gap,
          Row(children: [tool(_tools[2]), gap, tool(_tools[3])]),
          const SizedBox(height: 8),
          const SectionTitle('消しゴム・ペンの太さ'),
          Row(
            children: [
              for (final b in _brushes) ...[Expanded(child: brush(b)), if (b != _brushes.last) gap],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: undo),
              gap,
              Expanded(child: redo),
            ],
          ),
          const SizedBox(height: 12),
          specks,
        ],
      );
    }
    final low = layout == _PanelLayout.besideLow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (low) ...[
          Row(children: [tool(_tools[0]), gap, tool(_tools[1])]),
          gap,
          Row(children: [tool(_tools[2]), gap, tool(_tools[3])]),
        ] else
          Row(
            children: [
              for (final t in _tools) ...[tool(t), if (t != _tools.last) gap],
            ],
          ),
        gap,
        Row(
          children: [
            if (!low) ...[brushLabel, const SizedBox(width: 8)],
            for (final b in _brushes) ...[SizedBox(width: 48, child: brush(b)), gap],
            const SizedBox(width: 6),
            Expanded(child: undo),
            gap,
            Expanded(child: redo),
          ],
        ),
        gap,
        specks,
      ],
    );
  }
}

/// One choice of the tool panel: a picture above a short label. Filled while
/// it is the chosen one; grey and without effect while [onTap] is null.
class _Choice extends StatelessWidget {
  const _Choice({required this.icon, required this.label, this.selected = false, this.onTap, this.tooltip});

  final Widget icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    final background = selected && enabled ? scheme.primary : scheme.surfaceContainerHigh;
    final foreground = !enabled
        ? scheme.onSurface.withValues(alpha: 0.38)
        : (selected ? scheme.onPrimary : scheme.onSurface);
    Widget child = Material(
      color: enabled ? background : scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                IconTheme.merge(
                  data: IconThemeData(color: foreground),
                  child: icon,
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w700, color: foreground),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    child = Semantics(button: true, selected: selected, enabled: enabled, child: child);
    final tip = tooltip;
    return tip == null ? child : Tooltip(message: tip, child: child);
  }
}

/// Asks how large a group of wall cells may be to be removed as a speck, and
/// says for each answer how much would go.
class _SpeckDialog extends StatefulWidget {
  const _SpeckDialog({required this.model});

  final MapCleanupModel model;

  @override
  State<_SpeckDialog> createState() => _SpeckDialogState();
}

class _SpeckDialogState extends State<_SpeckDialog> {
  static const Map<SpeckStrength, String> _names = {
    SpeckStrength.weak: '弱',
    SpeckStrength.normal: '中',
    SpeckStrength.strong: '強',
  };

  SpeckStrength _strength = SpeckStrength.normal;
  late final Map<SpeckStrength, Specks> _found = {
    for (final s in SpeckStrength.values) s: widget.model.findSpecksFor(s),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chosen = _found[_strength]!;
    return AlertDialog(
      title: const Text('小さなゴミを自動で消す'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ほかの壁とつながっていない小さな黒い点を、床(白)に変えます。あとで「元に戻す」で取り消せます。'),
            const SizedBox(height: 8),
            for (final s in SpeckStrength.values)
              InkWell(
                onTap: () => setState(() => _strength = s),
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      Icon(
                        s == _strength ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                        color: s == _strength ? scheme.primary : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${_names[s]}:${s.smallerThan} マス未満の点(${_found[s]!.groups} か所)',
                          style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              chosen.isEmpty ? '消せる小さなゴミは見つかりませんでした。' : '${chosen.groups} か所(${chosen.cells.length} マス)が消えます。',
              style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('やめる')),
        FilledButton(
          onPressed: chosen.isEmpty ? null : () => Navigator.of(context).pop(_strength),
          child: const Text('消す'),
        ),
      ],
    );
  }
}

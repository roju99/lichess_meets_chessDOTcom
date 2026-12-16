import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Width of the mountain scene, in its own coordinates (as in the design).
const kMountainSceneWidth = 390.0;

/// Height of the mountain scene, in its own coordinates (as in the design).
const kMountainSceneHeight = 540.0;

/// Number of stage tiles on the way to the castle. The last one, in front of the castle, is the
/// castle gate: it has no label.
const kMountainStages = 9;

typedef _Tile = (Color top, Color side1, Color side2);

/// The colors of a mountain scene: the sunny day of the puzzles, or the night of the learn tab.
enum MountainTheme(
  final String background,
  final Color tower,
  final Color mortar,
  final Color flag,
  final _Tile bgLight,
  final _Tile bgDark,
  final _Tile pathLight,
  final _Tile pathDark,
  final _Tile lockLight,
  final _Tile lockDark,
  final _Tile done,
  final _Tile current,
  final Color labelDone,
  final Color labelLock,
) {
  day(
    'assets/images/mountain/day.png',
    Color(0xFFE8E4D8),
    Color(0xFFB8B2A0),
    Color(0xFFE07B2E),
    (Color(0xFFCFE3B4), Color(0xFFA9C48A), Color(0xFF98B47A)),
    (Color(0xFF94BF6A), Color(0xFF76A14E), Color(0xFF689244)),
    (Color(0xFFEEEED2), Color(0xFFC9C9A6), Color(0xFFB9B996)),
    (Color(0xFF769656), Color(0xFF5C7A40), Color(0xFF506C37)),
    (Color(0xFFD4D6CC), Color(0xFFB2B4AA), Color(0xFFA2A49A)),
    (Color(0xFFA6AA9C), Color(0xFF8A8E80), Color(0xFF7C8072)),
    (Color(0xFF7CC04A), Color(0xFF5A9A30), Color(0xFF4C8A28)),
    (Color(0xFFF0843C), Color(0xFFC8621F), Color(0xFFA95318)),
    Color(0xFFFFFFFF),
    Color(0xFF5A5E52),
  ),
  night(
    'assets/images/mountain/night.png',
    Color(0xFF4A4478),
    Color(0xFF2A2650),
    Color(0xFF9A8CFF),
    (Color(0xFF3C3868), Color(0xFF2C2850), Color(0xFF252244)),
    (Color(0xFF2E2A56), Color(0xFF221F44), Color(0xFF1D1A3A)),
    (Color(0xFFE9E4F5), Color(0xFFB9B0D8), Color(0xFFA49AC8)),
    (Color(0xFF9D92D4), Color(0xFF7468B4), Color(0xFF65599F)),
    (Color(0xFF77738A), Color(0xFF5D596E), Color(0xFF524E62)),
    (Color(0xFF5C586E), Color(0xFF48445A), Color(0xFF3E3A50)),
    (Color(0xFFE9E4F5), Color(0xFFB9B0D8), Color(0xFFA49AC8)),
    (Color(0xFF9A8CFF), Color(0xFF6F60D8), Color(0xFF5546B8)),
    Color(0xFF4F42B0),
    Color(0xFF2A2640),
  ),
}

/// The state of one stage tile of the mountain path.
enum MountainStageState() {
  done,
  current,
  locked,
}

/// One stage tile of the mountain path: a number, or an image (a chess piece, a lesson icon).
class const MountainStage({
  required final MountainStageState state,
  final String? text,
  final ImageProvider? image,

  /// Whether the [image] is a flat icon, tinted with the color of the labels.
  final bool tinted = false,
  final VoidCallback? onTap,
});

const _kGold = (Color(0xFFF5C032), Color(0xFFC99A1C), Color(0xFFA77F12));
const _kTw = 34.0;
const _kTh = 17.0;
const _kTd = 10.0;
const _kOrigin = Offset(150, 516);

Offset _iso(int i, int j) => Offset(_kOrigin.dx + (i - j) * _kTw, _kOrigin.dy - (i + j) * _kTh);

/// The cells of the path, from the start to the castle: 6 runs of 3 cells, turning left and right.
final List<(int, int)> _kCells = () {
  final cells = [(0, 0)];
  var i = 0;
  var j = 0;
  for (var run = 0; run < 6; run++) {
    for (var k = 0; k < 3; k++) {
      if (run.isEven) {
        i++;
      } else {
        j++;
      }
      cells.add((i, j));
    }
  }
  return cells;
}();

/// The index in [_kCells] of each stage tile: every second cell.
int _stageCell(int stage) => stage * 2;

/// The isometric chessboard path up to a castle, ported from the approved design: stage tiles
/// with numbers or pieces, a "Nächste" marker over the current one, a golden [milestone] tile with
/// a ribbon, the castle with its [summit] title and a sign to the [next] castle.
///
/// The scene is drawn in its own 390×540 coordinates and scaled to cover the available space.
class const MountainPath({
  required final MountainTheme theme,

  /// The stage tiles, from the bottom of the path; at most [kMountainStages] - 1.
  required final List<MountainStage> stages,

  /// The stage with a star and the [ribbon], or [kMountainStages] - 1 for the castle gate.
  required final int milestone,
  required final (String, String) ribbon,
  required final String summit,
  required final String next,
  super.key,
}) extends StatefulWidget {
  @override
  State<MountainPath> createState() => _MountainPathState();
}

class _MountainPathState() extends State<MountainPath> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _labelColor(MountainStageState state) => switch (state) {
    MountainStageState.done => widget.theme.labelDone,
    MountainStageState.current => Colors.white,
    MountainStageState.locked => widget.theme.labelLock,
  };

  @override
  Widget build(BuildContext context) {
    final current = widget.stages.indexWhere((s) => s.state == MountainStageState.current);
    final castle = _iso(_kCells.last.$1, _kCells.last.$2);
    final milestonePos = widget.milestone >= kMountainStages - 1
        ? castle
        : _iso(_kCells[_stageCell(widget.milestone)].$1, _kCells[_stageCell(widget.milestone)].$2);
    final ribbonCenter = Offset(
      milestonePos.dx > 195 ? milestonePos.dx - 120 : milestonePos.dx + 120,
      milestonePos.dy - (widget.milestone >= kMountainStages - 1 ? 70 : 40),
    );

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          width: kMountainSceneWidth,
          height: kMountainSceneHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: Image.asset(widget.theme.background, fit: BoxFit.fill)),
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _MountainPainter(
                      theme: widget.theme,
                      stages: widget.stages,
                      milestone: widget.milestone,
                      current: current,
                    ),
                  ),
                ),
              ),
              // Labels of the stage tiles, above all the tiles, the farthest first.
              for (final (index, stage) in widget.stages.indexed.toList().reversed)
                if (index < kMountainStages - 1)
                  ...() {
                    final cell = _kCells[_stageCell(index)];
                    final pos = _iso(cell.$1, cell.$2);
                    if (index == widget.milestone) {
                      return [
                        Positioned(
                          left: pos.dx - 30,
                          top: pos.dy - 40,
                          width: 60,
                          height: 60,
                          child: RotationTransition(
                            turns: _controller,
                            child: const CustomPaint(painter: _SparklePainter()),
                          ),
                        ),
                        Positioned(
                          left: pos.dx - 20,
                          top: pos.dy - 24,
                          width: 40,
                          height: 26,
                          child: const Center(
                            child: Icon(Icons.star_rounded, size: 22, color: Color(0xFF5A3D00)),
                          ),
                        ),
                      ];
                    }
                    final opacity = stage.state == MountainStageState.locked ? 0.35 : 1.0;
                    return [
                      if (stage.image != null) ...[
                        Positioned(
                          left: pos.dx - 13,
                          top: pos.dy - 13,
                          width: 26,
                          height: 10,
                          child: const DecoratedBox(
                            decoration: ShapeDecoration(
                              shape: OvalBorder(),
                              color: Color(0x40000000),
                            ),
                          ),
                        ),
                        Positioned(
                          left: pos.dx - 19,
                          top: pos.dy - 50,
                          width: 38,
                          height: 38,
                          child: Opacity(
                            opacity: opacity,
                            child: Image(
                              image: stage.image!,
                              filterQuality: FilterQuality.medium,
                              color: stage.tinted ? _labelColor(stage.state) : null,
                              colorBlendMode: stage.tinted ? BlendMode.srcIn : null,
                            ),
                          ),
                        ),
                      ] else if (stage.text != null)
                        Positioned(
                          left: pos.dx - 30,
                          top: pos.dy - 22,
                          width: 60,
                          height: 22,
                          child: Center(
                            child: Text(
                              stage.text!,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                height: 1,
                                color: _labelColor(stage.state),
                              ),
                            ),
                          ),
                        ),
                      if (stage.onTap != null)
                        Positioned(
                          left: pos.dx - _kTw,
                          top: pos.dy - 50,
                          width: _kTw * 2,
                          height: 70,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: stage.onTap,
                            child: Semantics(button: true, label: stage.text),
                          ),
                        ),
                    ];
                  }(),
              if (current >= 0 && current < kMountainStages - 1)
                () {
                  final cell = _kCells[_stageCell(current)];
                  final pos = _iso(cell.$1, cell.$2);
                  final top = pos.dy - (widget.stages[current].image != null ? 92 : 49);
                  return Positioned(
                    left: pos.dx - 40,
                    top: top,
                    width: 80,
                    height: 34,
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, -3 * math.sin(_controller.value * 2 * math.pi)),
                        child: child,
                      ),
                      child: const Column(
                        children: [
                          Text(
                            'Nächste',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              height: 1.1,
                              shadows: [Shadow(blurRadius: 3, offset: Offset(0, 1.5))],
                            ),
                          ),
                          SizedBox(height: 2),
                          CustomPaint(size: Size(14, 8), painter: _TrianglePainter()),
                        ],
                      ),
                    ),
                  );
                }(),
              // Ribbon of the milestone.
              Positioned(
                left: (ribbonCenter.dx - 100).clamp(6, kMountainSceneWidth - 206),
                top: ribbonCenter.dy,
                width: 200,
                child: Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CustomPaint(
                          size: Size(10, 24),
                          painter: _RibbonEndPainter(left: true),
                        ),
                        Container(
                          height: 24,
                          color: const Color(0xFFF5C032),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          child: Text(
                            widget.ribbon.$1,
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF4A3200),
                            ),
                          ),
                        ),
                        const CustomPaint(
                          size: Size(10, 24),
                          painter: _RibbonEndPainter(left: false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.ribbon.$2,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFFF3D6),
                        shadows: [Shadow(blurRadius: 3, offset: Offset(0, 1.5))],
                      ),
                    ),
                  ],
                ),
              ),
              // Title of the castle.
              Positioned(
                left: castle.dx - 120,
                top: castle.dy - 210,
                width: 240,
                child: Text(
                  widget.summit,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 3, offset: Offset(0, 1.5))],
                  ),
                ),
              ),
              // Sign to the next castle.
              Positioned(
                right: 6,
                top: 40,
                child: CustomPaint(
                  painter: const _SignPainter(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 22, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'DANACH',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: Color(0xCCF3DCC0),
                            height: 1.2,
                          ),
                        ),
                        Text(
                          '${widget.next} ›',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFFF6EA),
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class const _MountainPainter({
  required final MountainTheme theme,
  required final List<MountainStage> stages,
  required final int milestone,
  required final int current,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final castle = _iso(_kCells.last.$1, _kCells.last.$2);
    final cells = {for (final (index, cell) in _kCells.indexed) cell: index};

    _paintRook(canvas, castle.dx, castle.dy - 6);
    canvas.drawCircle(
      castle.translate(0, -12),
      42,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0xFFFFD27A).withValues(alpha: 0.85), const Color(0x00FFD27A)],
        ).createShader(Rect.fromCircle(center: castle.translate(0, -12), radius: 42)),
    );

    final all = [
      for (var a = -3; a < 10; a++)
        for (var b = -3; b < 10; b++) (a, b),
    ]..sort((x, y) => (y.$1 + y.$2).compareTo(x.$1 + x.$2));

    for (final (i, j) in all) {
      final light = (i + j).isEven;
      final pos = _iso(i, j);
      final index = cells[(i, j)];
      if (index == null) {
        // Faint board around the path, fading with the distance to it.
        if (pos.dy < castle.dy + 10 && (pos.dx - castle.dx).abs() < 60) continue;
        final dist = _kCells.map((c) => (i - c.$1).abs() + (j - c.$2).abs()).reduce(math.min);
        final opacity = math.max(0.0, 0.72 - 0.34 * (dist - 1));
        if (opacity > 0.05) {
          _paintTile(canvas, pos, light ? theme.bgLight : theme.bgDark, 5, opacity: opacity);
        }
        continue;
      }
      final stage = index.isEven && index ~/ 2 < kMountainStages ? index ~/ 2 : null;
      if (stage == null) {
        final passed = current < 0
            ? stages.every((s) => s.state == MountainStageState.done)
            : index < _stageCell(current);
        final colors = passed
            ? (light ? theme.pathLight : theme.pathDark)
            : (light ? theme.lockLight : theme.lockDark);
        _paintTile(canvas, pos, colors, _kTd);
        continue;
      }
      final state = stage < stages.length ? stages[stage].state : MountainStageState.locked;
      final colors = stage == milestone || stage == kMountainStages - 1
          ? _kGold
          : switch (state) {
              MountainStageState.done => theme.done,
              MountainStageState.current => theme.current,
              MountainStageState.locked => light ? theme.lockLight : theme.lockDark,
            };
      if (state == MountainStageState.current) {
        canvas.drawOval(
          Rect.fromCenter(center: pos.translate(0, -6), width: _kTw * 2 + 12, height: _kTh * 2 + 8),
          Paint()
            ..color = theme.current.$1.withValues(alpha: 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      _paintTile(canvas, pos.translate(0, -10), colors, _kTd + 10);
    }
  }

  void _paintTile(Canvas canvas, Offset pos, _Tile colors, double depth, {double opacity = 1}) {
    const gap = 2.8;
    final x = pos.dx;
    final y = pos.dy;
    Paint paint(Color c) => Paint()
      ..color = c.withValues(alpha: opacity)
      ..style = PaintingStyle.fill;
    Paint stroke(Color c) => Paint()
      ..color = c.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeJoin = StrokeJoin.round;
    void face(Path path, Color c) {
      canvas.drawPath(path, paint(c));
      canvas.drawPath(path, stroke(c));
    }

    if (opacity < 1) canvas.saveLayer(null, Paint());
    face(
      Path()
        ..moveTo(x - _kTw + gap, y)
        ..lineTo(x, y + _kTh - gap / 2)
        ..lineTo(x, y + _kTh - gap / 2 + depth)
        ..lineTo(x - _kTw + gap, y + depth)
        ..close(),
      colors.$2,
    );
    face(
      Path()
        ..moveTo(x + _kTw - gap, y)
        ..lineTo(x, y + _kTh - gap / 2)
        ..lineTo(x, y + _kTh - gap / 2 + depth)
        ..lineTo(x + _kTw - gap, y + depth)
        ..close(),
      colors.$3,
    );
    face(
      Path()
        ..moveTo(x, y - _kTh + gap / 2)
        ..lineTo(x + _kTw - gap, y)
        ..lineTo(x, y + _kTh - gap / 2)
        ..lineTo(x - _kTw + gap, y)
        ..close(),
      colors.$1,
    );
    if (opacity < 1) canvas.restore();
  }

  /// The castle keep, shaped like a rook: walls of bricks, a collar, three merlons, a door, a lit
  /// window and a flag.
  void _paintRook(Canvas canvas, double cx, double base) {
    const w = 70.0;
    const h = 150.0;
    final x0 = cx - w / 2;
    final top = base - h;
    final stone = Paint()..color = theme.tower;
    canvas.drawPath(
      Path()
        ..moveTo(x0 - 8, base)
        ..lineTo(x0, top + 40)
        ..lineTo(x0 + w, top + 40)
        ..lineTo(x0 + w + 8, base)
        ..close(),
      Paint()..color = theme.mortar,
    );
    final rows = ((h - 40) / 14).floor();
    for (var r = 0; r < rows; r++) {
      final y = top + 42 + r * 14;
      var x = x0 - 6 + (r.isOdd ? 0 : 11);
      while (x < x0 + w + 6) {
        final ww = math.min(22.0, x0 + w + 6 - x);
        if (ww > 4) {
          canvas.drawRect(
            Rect.fromLTWH(x, y, ww - 2, 12),
            Paint()..color = theme.tower.withValues(alpha: (r + x.floor()) % 3 != 0 ? 0.85 : 1),
          );
        }
        x += 22;
      }
    }
    canvas.drawRect(Rect.fromLTWH(x0 - 10, top + 24, w + 20, 18), stone);
    canvas.drawRect(
      Rect.fromLTWH(x0 - 10, top + 38, w + 20, 4),
      Paint()..color = const Color(0x40000000),
    );
    const mw = (w + 20) / 5;
    for (final k in const [0, 2, 4]) {
      canvas.drawRect(Rect.fromLTWH(x0 - 10 + k * mw, top, mw, 26), stone);
    }
    canvas.drawPath(
      Path()
        ..moveTo(cx - 9, base)
        ..lineTo(cx - 9, base - 26)
        ..arcToPoint(Offset(cx + 9, base - 26), radius: const Radius.circular(9))
        ..lineTo(cx + 9, base)
        ..close(),
      Paint()..color = const Color(0xFF1A1630),
    );
    canvas.drawPath(
      Path()
        ..moveTo(cx - 5, top + 64)
        ..lineTo(cx - 5, top + 54)
        ..arcToPoint(Offset(cx + 5, top + 54), radius: const Radius.circular(5))
        ..lineTo(cx + 5, top + 64)
        ..close(),
      Paint()..color = const Color(0xD9FFD27A),
    );
    canvas.drawLine(
      Offset(cx, top),
      Offset(cx, top - 30),
      Paint()
        ..color = const Color(0xFFE8E6F2)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(cx + 1, top - 29)
        ..lineTo(cx + 28, top - 22)
        ..lineTo(cx + 1, top - 14)
        ..close(),
      Paint()..color = theme.flag,
    );
  }

  @override
  bool shouldRepaint(_MountainPainter oldDelegate) =>
      oldDelegate.theme != theme ||
      oldDelegate.milestone != milestone ||
      oldDelegate.current != current ||
      !_sameStates(oldDelegate.stages, stages);

  static bool _sameStates(List<MountainStage> a, List<MountainStage> b) =>
      a.length == b.length &&
      [for (var k = 0; k < a.length; k++) a[k].state == b[k].state].every((s) => s);
}

/// The golden sparkle turning behind the star of the milestone tile.
class const _SparklePainter() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final x = c.dx;
    final y = c.dy;
    canvas.drawPath(
      Path()
        ..moveTo(x, y - 30)
        ..lineTo(x + 5, y - 6)
        ..lineTo(x + 28, y)
        ..lineTo(x + 5, y + 5)
        ..lineTo(x, y + 28)
        ..lineTo(x - 5, y + 5)
        ..lineTo(x - 28, y)
        ..lineTo(x - 5, y - 6)
        ..close(),
      Paint()..color = const Color(0x59F5C032),
    );
  }

  @override
  bool shouldRepaint(_SparklePainter oldDelegate) => false;
}

class const _TrianglePainter() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0)
        ..close(),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_TrianglePainter oldDelegate) => false;
}

class const _RibbonEndPainter({required final bool left}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // The folded end hangs a little lower than the banner, with a notch on the outer side.
    final path = left
        ? (Path()
            ..moveTo(w, 6)
            ..lineTo(-4, 6)
            ..lineTo(2, h / 2 + 5)
            ..lineTo(-4, h + 4)
            ..lineTo(w, h + 4)
            ..close())
        : (Path()
            ..moveTo(0, 6)
            ..lineTo(w + 4, 6)
            ..lineTo(w - 2, h / 2 + 5)
            ..lineTo(w + 4, h + 4)
            ..lineTo(0, h + 4)
            ..close());
    canvas.drawPath(path, Paint()..color = const Color(0xFFB8860B));
    canvas.drawRect(
      left ? Rect.fromLTWH(w - 1, 0, 1, h) : Rect.fromLTWH(0, 0, 1, h),
      Paint()..color = const Color(0xFFF5C032),
    );
  }

  @override
  bool shouldRepaint(_RibbonEndPainter oldDelegate) => oldDelegate.left != left;
}

/// The wooden sign post, pointing right, behind the text of the next castle.
class const _SignPainter() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const h = 34.0;
    canvas.drawLine(
      const Offset(18, h),
      const Offset(18, h + 28),
      Paint()
        ..color = const Color(0xFF5A3E28)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(w - 10, 0)
        ..lineTo(w, h / 2)
        ..lineTo(w - 10, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = const Color(0xFF8A5F3C),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(w - 10, 0)
        ..lineTo(w - 5, 8)
        ..lineTo(0, 8)
        ..close(),
      Paint()..color = const Color(0xFFA8774E),
    );
  }

  @override
  bool shouldRepaint(_SignPainter oldDelegate) => false;
}

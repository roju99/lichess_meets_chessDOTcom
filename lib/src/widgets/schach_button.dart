import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:material_ui/material_ui.dart';

/// The big green button of the "Schach" design ("Spielen", "Partie starten", "Rätsel lösen"), with
/// a darker edge below it that makes it look raised, and that it sinks into when pressed.
class const SchachBigButton({
  required final String label,

  /// Called when the button is tapped; the button is shown disabled when null.
  required final VoidCallback? onPressed,
  final double height = 58.0,
  final double fontSize = 24.0,
  final Color color = SchachColors.green,
  final Color edgeColor = SchachColors.greenEdge,
  super.key,
}) extends StatefulWidget {
  @override
  State<SchachBigButton> createState() => _SchachBigButtonState();
}

const _kEdgeHeight = 4.0;
const _kRadius = BorderRadius.all(Radius.circular(10.0));

class _SchachBigButtonState() extends State<SchachBigButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final offset = _pressed ? _kEdgeHeight : 0.0;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTap: widget.onPressed,
        child: Opacity(
          opacity: enabled ? 1.0 : 0.5,
          child: SizedBox(
            height: widget.height + _kEdgeHeight,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: widget.height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: widget.edgeColor, borderRadius: _kRadius),
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 60),
                  left: 0,
                  right: 0,
                  top: offset,
                  height: widget.height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: widget.color, borderRadius: _kRadius),
                    child: Center(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontWeight: FontWeight.w800,
                          fontSize: widget.fontSize,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

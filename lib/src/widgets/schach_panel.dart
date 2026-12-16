import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:material_ui/material_ui.dart';

/// The dark panel at the bottom of the Puzzles and Learn tabs, below the mountain path, with a
/// soft shadow over the scene instead of a border.
class const SchachPanel({required final List<Widget> children, super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SchachColors.background,
        boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, -2))],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }
}

/// A small square button with an icon and a short label below it, next to a big button: Storm,
/// Streak, Kurse.
class const SchachSquareButton({
  required final IconData icon,
  required final String label,
  required final VoidCallback? onPressed,
  final Color iconColor = SchachColors.orange,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed != null ? 1 : 0.5,
      child: Material(
        color: SchachColors.cardHigh,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        child: InkWell(
          borderRadius: const BorderRadius.all(Radius.circular(8)),
          onTap: onPressed,
          child: SizedBox(
            width: 56,
            height: 54,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: iconColor),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: SchachColors.text,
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

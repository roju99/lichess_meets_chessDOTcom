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

/// The colored square behind the icon of a list row, as in the menus of the "Schach" design.
class const SchachIconBadge({required final IconData icon, required final Color color, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.all(Radius.circular(7)),
      ),
      child: SizedBox(width: 32, height: 32, child: Icon(icon, size: 19, color: Colors.white)),
    );
  }
}

/// Colors of the [SchachIconBadge]s, one per kind of entry.
abstract class SchachBadgeColors() {
  static const blue = Color(0xFF4A8FE0);
  static const green = Color(0xFF5E9A35);
  static const yellow = Color(0xFFE0A82E);
  static const red = Color(0xFFD9534F);
  static const purple = Color(0xFF8E6BE0);
  static const orange = Color(0xFFE07B2E);
  static const teal = Color(0xFF2FA59A);
  static const grey = Color(0xFF7D7A75);
  static const brown = Color(0xFFA0754A);
}

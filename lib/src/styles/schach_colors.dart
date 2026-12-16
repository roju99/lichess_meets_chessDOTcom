import 'package:material_ui/material_ui.dart';

/// Colors of the "Schach" design ("Waldgrün"), approved for version 1.
///
/// A dark, warm grey background with slightly brighter cards and a forest green accent.
abstract class SchachColors() {
  /// Background of the screens.
  static const background = Color(0xFF262421);

  /// Slightly darker background, e.g. behind the screens and for pressed states.
  static const backgroundDim = Color(0xFF211F1C);

  /// Darkest background: the bottom navigation bar.
  static const bar = Color(0xFF1D1B19);

  /// Background of the cards.
  static const card = Color(0xFF34312C);

  /// Background of elevated elements on cards (chips, inputs, selected rows).
  static const cardHigh = Color(0xFF3A3732);

  /// Main accent: the "Spielen" button, links and selected elements.
  static const green = Color(0xFF5E9A35);

  /// Lighter green, e.g. for progress bars.
  static const greenLight = Color(0xFF6FAE3E);

  /// Darker edge under the green buttons (3D effect).
  static const greenEdge = Color(0xFF3F6D20);

  /// Main text.
  static const text = Color(0xFFF2F0EA);

  /// Secondary text.
  static const textSecondary = Color(0xFFB9B5AE);

  /// Muted text, e.g. hints and inactive tab labels.
  static const textMuted = Color(0xFF8F8B84);

  /// Dividers and outlines, used sparingly: the design prefers shadows to borders.
  static const outline = Color(0xFF5A5650);

  /// Orange accent, e.g. the streak flame.
  static const orange = Color(0xFFF0A64A);
}

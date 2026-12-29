import 'package:flutter/material.dart';

/// Colours from Nova's outfit and artboard.
abstract final class NovaColors {
  /// The artboard's own background, so no box shows around her.
  static const background = Color(0xFF282828);
  static const orange = Color(0xFFFF8A12);
  static const blue = Color(0xFF97C2E3);
  static const purple = Color(0xFF352F56);
  static const text = Color(0xFFF6F1EA);
  static const dimText = Color(0xFFB4AEBD);

  /// Text and icons on orange or blue.
  static const ink = Color(0xFF1B1930);
}

/// A round button with a 48 px tap target.
class NovaIconButton extends StatelessWidget {
  const NovaIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color = NovaColors.purple,
    this.iconColor = NovaColors.text,
  });

  final IconData icon;

  /// Read by screen readers.
  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 48,
        height: 48,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Material(
          type: MaterialType.transparency,
          child: InkResponse(
            onTap: onPressed,
            radius: 24,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Icon(icon, key: ValueKey(icon), color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

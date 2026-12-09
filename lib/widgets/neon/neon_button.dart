import 'package:flutter/material.dart';

import '../../core/theme/neon_palette.dart';
import 'neon_pressable.dart';

/// Botón principal de QueueGo: degradado violeta y aro neón al presionar.
class NeonButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget? child;
  final Widget? icon;
  final bool outlined;
  final bool compact;
  final bool expand;

  const NeonButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.outlined = false,
  })  : icon = null,
        compact = false,
        expand = true;

  const NeonButton.compact({
    super.key,
    required this.onPressed,
    required this.child,
    this.outlined = false,
  })  : icon = null,
        compact = true,
        expand = false;

  NeonButton.compactIcon({
    super.key,
    required this.onPressed,
    required Widget icon,
    required Widget label,
    this.outlined = false,
  })  : icon = icon,
        child = label,
        compact = true,
        expand = false;

  NeonButton.icon({
    super.key,
    required this.onPressed,
    required Widget icon,
    required Widget label,
    this.outlined = false,
  })  : icon = icon,
        child = label,
        compact = false,
        expand = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onPressed != null;

    final height = compact ? 40.0 : 54.0;
    final radius = compact ? 12.0 : 16.0;

    final fg = !enabled
        ? Colors.white54
        : outlined
            ? theme.colorScheme.onSurface
            : Colors.white;

    final labelStyle = TextStyle(
      color: fg,
      fontWeight: FontWeight.w800,
      fontSize: compact ? 13 : 15,
      letterSpacing: 0.3,
    );

    final Widget row;
    if (compact) {
      // Botón compacto: nunca parte el texto en dos líneas (se reduce si hace falta).
      row = FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              IconTheme(
                data: IconThemeData(color: fg, size: 18),
                child: icon!,
              ),
              const SizedBox(width: 6),
            ],
            if (child != null)
              DefaultTextStyle.merge(
                style: labelStyle,
                maxLines: 1,
                softWrap: false,
                child: child!,
              ),
          ],
        ),
      );
    } else {
      row = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            IconTheme(
              data: IconThemeData(color: fg, size: 20),
              child: icon!,
            ),
            const SizedBox(width: 8),
          ],
          if (child != null)
            Flexible(
              child: DefaultTextStyle.merge(
                style: labelStyle,
                child: child!,
              ),
            ),
        ],
      );
    }

    final content = ProgressIndicatorTheme(
      data: ProgressIndicatorThemeData(color: fg),
      child: row,
    );

    final body = Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: (outlined || !enabled) ? null : Neon.brand,
        color: outlined
            ? Colors.transparent
            : (!enabled ? const Color(0xFF3A3556) : null),
        borderRadius: BorderRadius.circular(radius),
        border: outlined
            ? Border.all(color: Neon.violet.withValues(alpha: 0.75), width: 1.5)
            : null,
        boxShadow: (enabled && !outlined)
            ? [
                BoxShadow(
                  color: Neon.glowPink.withValues(alpha: 0.42),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: content,
    );

    return NeonPressable(
      radius: radius,
      enabled: enabled,
      onTap: onPressed,
      child: expand ? SizedBox(width: double.infinity, child: body) : body,
    );
  }
}

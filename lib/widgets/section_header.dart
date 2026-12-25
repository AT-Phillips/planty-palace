import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import '../styles/thicket_icons.dart';

/// The heading that opens a section, in the serif the app uses for its own
/// voice, with an optional trailing action.
class SectionHeader extends StatelessWidget {
  final String title;

  /// Optional trailing control, e.g. an "Add" button.
  final Widget? action;

  /// Drawn before the title, in [color].
  final IconData? icon;
  final Color? color;

  /// How many things the section holds.
  final int? count;

  final EdgeInsetsGeometry padding;

  const SectionHeader(
    this.title, {
    super.key,
    this.action,
    this.icon,
    this.color,
    this.count,
    this.padding = const EdgeInsets.only(bottom: 10),
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 22, color: color ?? p.fern),
            const SizedBox(width: 9),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Text.rich(
                TextSpan(
                  text: title,
                  children: [
                    if (count != null)
                      TextSpan(
                        text: '  $count',
                        style: TextStyle(color: p.inkFaint),
                      ),
                  ],
                ),
                style: AppTheme.plantNameStyle(context, size: 20),
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}

/// A compact text action for a [SectionHeader]'s trailing slot.
class SectionAction extends StatelessWidget {
  final String label;

  /// Null for a plain link.
  final IconData? icon;
  final VoidCallback onPressed;

  const SectionAction({
    super.key,
    required this.label,
    this.icon = ThicketIcons.add,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final fern = context.palette.fern;
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        // Reaches past the text, to be easy to hit.
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: fern),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: fern,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import '../styles/thicket_icons.dart';
import 'primitives.dart';

/// True lilies and daylilies give cats kidney failure, from as little as the
/// pollen on their fur. Whole genera, so this holds for species the library
/// doesn't have. Source: FDA, "Lovely Lilies and Curious Cats".
bool isDeadlyToCats(String species) {
  final genus = species.trim().split(RegExp(r'\s+')).first.toLowerCase();
  return genus == 'lilium' || genus == 'hemerocallis';
}

/// A warning for plants that can hurt a cat or dog, or nothing at all.
class PetWarning extends StatelessWidget {
  final String species;
  final bool? toxic;
  final EdgeInsetsGeometry padding;

  /// Leaves out plants that are merely toxic, where that is said elsewhere.
  final bool deadlyOnly;

  const PetWarning({
    super.key,
    required this.species,
    required this.toxic,
    this.padding = EdgeInsets.zero,
    this.deadlyOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final deadly = isDeadlyToCats(species);
    if (!deadly && (toxic != true || deadlyOnly)) {
      return const SizedBox.shrink();
    }
    final p = context.palette;
    final color = deadly ? p.coral : p.amber;
    return Padding(
      padding: padding,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 13),
        decoration: BoxDecoration(
          color: deadly ? p.coralSoft : p.amberSoft,
          borderRadius: AppRadius.control,
        ),
        child: MergeSemantics(
          child: Row(
            crossAxisAlignment:
                deadly ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Icon(ThicketIcons.pets, size: 20, color: color),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deadly
                          ? 'This plant can kill a cat'
                          : 'Toxic to pets if eaten',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: p.ink,
                      ),
                    ),
                    if (deadly) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Even its pollen or vase water can cause kidney '
                        'failure. Keep it out of any home with a cat. If a '
                        'cat has touched it, call a vet right away.',
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: p.ink,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

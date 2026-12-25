import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import 'pet_warning.dart';
import 'primitives.dart';

/// Reference facts about a species: a pet warning, a description, then rows.
class SpeciesFacts extends StatelessWidget {
  final String species;
  final String? description;
  final String? family;
  final String? origin;
  final bool? toxicToPets;
  final bool? toxicToHumans;

  const SpeciesFacts({
    super.key,
    required this.species,
    this.description,
    this.family,
    this.origin,
    this.toxicToPets,
    this.toxicToHumans,
  });

  static String _safety(bool? toxic) => switch (toxic) {
    true => 'Toxic if eaten',
    false => 'Not known to be toxic',
    // Say so when we don't know: a missing row is easily read as "safe".
    null => 'Not confirmed',
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rows = <(String, String, bool)>[
      if (isDeadlyToCats(species))
        ('Pets', 'Deadly to cats', true)
      else
        ('Pets', _safety(toxicToPets), toxicToPets == true),
      if (toxicToHumans != null)
        ('People', _safety(toxicToHumans), toxicToHumans == true),
      if (family != null) ('Family', family!, false),
      if (origin != null) ('Origin', origin!, false),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (description != null && description!.isNotEmpty) ...[
          Text(
            description!,
            style: TextStyle(fontSize: 14.5, height: 1.6, color: p.inkSoft),
          ),
          Gap.md,
        ],
        PetWarning(
          species: species,
          toxic: toxicToPets,
          deadlyOnly: true,
          padding: const EdgeInsets.only(bottom: 14),
        ),
        RowCard(
          dividerIndent: 16,
          children: [
            for (final (label, value, warn) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(fontSize: 14, color: p.inkSoft),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Text(
                        value,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: warn ? p.amber : p.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import '../styles/thicket_icons.dart';

/// Care notes. The library writes them as "Watering: ..." lines, which are
/// shown as a list with an icon each; anything typed by hand is shown as is.
class CareNotes extends StatelessWidget {
  final String text;

  const CareNotes(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final looks = <String, (IconData, Color)>{
      'Watering': (ThicketIcons.water, p.water),
      'Light': (ThicketIcons.sun, p.amber),
      'Care level': (ThicketIcons.sprout, p.fern),
    };
    final body = TextStyle(fontSize: 15, height: 1.5, color: p.ink);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in text.split('\n'))
          if (line.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: switch (line.split(': ')) {
                [final label, ...final rest]
                    when rest.isNotEmpty && looks.containsKey(label) =>
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          looks[label]!.$1,
                          size: 21,
                          color: looks[label]!.$2,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: TextStyle(fontSize: 13, color: p.inkSoft),
                            ),
                            Text(rest.join(': '), style: body),
                          ],
                        ),
                      ),
                    ],
                  ),
                _ => Text(line, style: body),
              },
            ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../services/species_library.dart';
import 'plant_thumbnail.dart';

/// A species' picture: the one that ships with the app if there is one, then
/// [imageUrl], then a leaf tile.
///
/// [sharp] loads the larger online copy over the bundled one, for a picture
/// that fills the width of the screen.
class SpeciesPicture extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final bool sharp;

  const SpeciesPicture({
    super.key,
    required this.name,
    this.imageUrl,
    this.sharp = false,
  });

  @override
  Widget build(BuildContext context) {
    final photo = SpeciesLibrary.ready?.photo(name);
    final online = photo == null ? imageUrl : (sharp ? photo.url : null);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                .clamp(64, 1200)
                .round();
        return Stack(
          fit: StackFit.expand,
          children: [
            if (photo == null)
              BotanicalPlaceholder(seed: name.hashCode)
            else
              Image.asset(
                photo.asset,
                fit: BoxFit.cover,
                cacheWidth: width < 480 ? width : null,
                gaplessPlayback: true,
                errorBuilder:
                    (_, __, ___) => BotanicalPlaceholder(seed: name.hashCode),
              ),
            if (online != null && online.isNotEmpty)
              Image.network(
                online,
                fit: BoxFit.cover,
                cacheWidth: width,
                frameBuilder:
                    (_, child, frame, wasSync) =>
                        wasSync
                            ? child
                            : AnimatedOpacity(
                              opacity: frame == null ? 0 : 1,
                              duration: const Duration(milliseconds: 260),
                              child: child,
                            ),
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
          ],
        );
      },
    );
  }
}

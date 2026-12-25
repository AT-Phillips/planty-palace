import 'dart:io';

import 'package:flutter/material.dart';

import '../models/propagation.dart';
import '../services/photo_storage_service.dart';
import '../services/species_library.dart';
import 'plant_thumbnail.dart';
import 'primitives.dart';
import 'species_photo.dart';

/// Shows a cutting's photo, or its parent's species until it has one. Mirrors [PlantThumbnail]'s resolution logic
/// exactly (local-first, download-fallback via PhotoStorageService).
class PropagationThumbnail extends StatefulWidget {
  final Propagation propagation;
  final double size;

  /// A leaf's shape unless given.
  final BorderRadius? borderRadius;

  const PropagationThumbnail({
    super.key,
    required this.propagation,
    this.size = 58,
    this.borderRadius,
  });

  @override
  State<PropagationThumbnail> createState() => _PropagationThumbnailState();
}

class _PropagationThumbnailState extends State<PropagationThumbnail> {
  late Future<File?> _resolvedFile;

  @override
  void initState() {
    super.initState();
    _resolvedFile = _resolve();
  }

  @override
  void didUpdateWidget(PropagationThumbnail old) {
    super.didUpdateWidget(old);
    if (old.propagation.id != widget.propagation.id ||
        old.propagation.imagePath != widget.propagation.imagePath ||
        old.propagation.photoUrl != widget.propagation.photoUrl) {
      _resolvedFile = _resolve();
    }
  }

  Future<File?> _resolve() async {
    final localPath = widget.propagation.imagePath;
    if (localPath.isNotEmpty && await File(localPath).exists()) {
      return File(localPath);
    }

    final photoUrl = widget.propagation.photoUrl;
    if (photoUrl == null || photoUrl.isEmpty) return null;

    try {
      return await PhotoStorageService().ensureLocalCopy(
        widget.propagation.id!,
        photoUrl,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius:
          widget.borderRadius ??
          AppRadius.leaf(widget.size.isFinite ? widget.size : 200),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: FutureBuilder<File?>(
          future: _resolvedFile,
          builder: (context, snapshot) {
            final species = widget.propagation.parentSpeciesSnapshot;
            final placeholder =
                species != null && SpeciesLibrary.ready?.photo(species) != null
                    ? SpeciesPicture(name: species)
                    : BotanicalPlaceholder(
                      seed: widget.propagation.name.hashCode,
                    );
            final file = snapshot.data;
            if (file == null) return placeholder;
            return Image.file(
              file,
              fit: BoxFit.cover,
              // Decode at display size, not full camera resolution - see the
              // same treatment in PlantThumbnail.
              cacheWidth:
                  widget.size.isFinite
                      ? (widget.size * MediaQuery.devicePixelRatioOf(context))
                          .round()
                          .clamp(64, 2048)
                      : 1080,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => placeholder,
            );
          },
        ),
      ),
    );
  }
}

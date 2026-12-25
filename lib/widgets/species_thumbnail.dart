import 'package:flutter/material.dart';

import '../services/species_library.dart';
import '../services/wikimedia_image_service.dart';
import 'primitives.dart';
import 'species_photo.dart';

/// A small picture of a species: the app's own photo of it, otherwise
/// [imageUrl] if that works, otherwise one from Wikimedia Commons.
class SpeciesThumbnail extends StatefulWidget {
  final String scientificName;
  final String? imageUrl;
  final double size;

  const SpeciesThumbnail({
    super.key,
    required this.scientificName,
    this.imageUrl,
    this.size = 56,
  });

  @override
  State<SpeciesThumbnail> createState() => _SpeciesThumbnailState();
}

class _SpeciesThumbnailState extends State<SpeciesThumbnail> {
  late String? _url = widget.imageUrl;

  @override
  void initState() {
    super.initState();
    if (SpeciesLibrary.ready?.photo(widget.scientificName) == null &&
        (_url ?? '').isEmpty) {
      _lookUp();
    }
  }

  Future<void> _lookUp() async {
    // Rows flicked past are gone by now, and never ask.
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;
    final image = await WikimediaImageService().fetchImage(
      widget.scientificName,
    );
    if (mounted) setState(() => _url = image?.url);
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.leaf(widget.size),
      child: SizedBox.square(
        dimension: widget.size,
        child: SpeciesPicture(name: widget.scientificName, imageUrl: _url),
      ),
    );
  }
}

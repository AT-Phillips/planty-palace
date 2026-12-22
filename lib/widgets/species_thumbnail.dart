import 'package:flutter/material.dart';

import '../services/wikimedia_image_service.dart';
import '../styles/app_theme.dart';
import 'primitives.dart';

/// A small picture of a species: [imageUrl] if it has one that works,
/// otherwise one from Wikimedia Commons, otherwise a leaf tile.
class SpeciesThumbnail extends StatefulWidget {
  final String scientificName;
  final String? imageUrl;
  final double size;

  const SpeciesThumbnail({
    super.key,
    required this.scientificName,
    this.imageUrl,
    this.size = 48,
  });

  @override
  State<SpeciesThumbnail> createState() => _SpeciesThumbnailState();
}

class _SpeciesThumbnailState extends State<SpeciesThumbnail> {
  String? _url;
  bool _lookedUp = false;

  @override
  void initState() {
    super.initState();
    final given = widget.imageUrl;
    if (given != null && given.isNotEmpty) {
      _url = given;
    } else {
      _lookUp();
    }
  }

  Future<void> _lookUp() async {
    if (_lookedUp) return;
    _lookedUp = true;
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
    final p = context.palette;
    final size = widget.size;
    final tile = ColoredBox(
      color: p.fernSoft,
      child: Icon(
        Icons.local_florist_outlined,
        size: size * 0.44,
        color: p.fern,
      ),
    );
    return ClipRRect(
      borderRadius: AppRadius.smAll,
      child: SizedBox(
        width: size,
        height: size,
        child:
            _url == null
                ? tile
                : Image.network(
                  _url!,
                  fit: BoxFit.cover,
                  cacheWidth: (size * 3).round(),
                  errorBuilder: (_, __, ___) {
                    // A dead link in the catalog: try Wikimedia instead.
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _lookUp();
                    });
                    return tile;
                  },
                ),
      ),
    );
  }
}

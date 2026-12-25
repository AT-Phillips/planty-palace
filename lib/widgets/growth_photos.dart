import 'package:flutter/material.dart';

import '../models/plant_photo.dart';
import '../styles/app_theme.dart';
import '../utils/friendly_date.dart';
import 'app_bottom_sheet.dart';
import 'plant_thumbnail.dart';
import 'primitives.dart';

enum PhotoAction { cover, delete }

/// A plant's photos over time, three to a row, newest first.
class GrowthPhotos extends StatelessWidget {
  final List<PlantPhoto> photos;
  final String? coverUrl;
  final void Function(PlantPhoto photo, PhotoAction action) onAction;

  const GrowthPhotos({
    super.key,
    required this.photos,
    required this.coverUrl,
    required this.onAction,
  });

  Future<void> _open(BuildContext context, PlantPhoto photo) async {
    final action = await showAppSheet<PhotoAction>(
      context,
      builder: (context) {
        final p = context.palette;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: AppRadius.lgAll,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                    ),
                    child: _image(context, photo, BoxFit.contain, 1080),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  friendlyDate(photo.takenAt),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: p.inkSoft),
                ),
                const SizedBox(height: 14),
                if (photo.photoUrl != coverUrl)
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, PhotoAction.cover),
                    child: const Text('Use as main photo'),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(context, PhotoAction.delete),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: const Text('Delete photo'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (action != null) onAction(photo, action);
  }

  Widget _image(BuildContext context, PlantPhoto photo, BoxFit fit, int width) {
    return Image.network(
      photo.photoUrl,
      fit: fit,
      cacheWidth: width,
      filterQuality: FilterQuality.low,
      errorBuilder:
          (_, __, ___) => BotanicalPlaceholder(seed: photo.photoUrl.hashCode),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: photos.length,
      itemBuilder: (context, i) {
        final photo = photos[i];
        return Semantics(
          button: true,
          label: 'Photo from ${friendlyDate(photo.takenAt)}',
          child: GestureDetector(
            onTap: () => _open(context, photo),
            child: ClipRRect(
              borderRadius: AppRadius.leaf(110),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _image(context, photo, BoxFit.cover, 360),
                  if (photo.photoUrl == coverUrl)
                    const Positioned(
                      top: 6,
                      right: 6,
                      child: Icon(
                        Icons.star_rounded,
                        size: 18,
                        color: Colors.white,
                        shadows: [Shadow(blurRadius: 4)],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

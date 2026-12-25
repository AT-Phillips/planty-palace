import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/species_library.dart';
import '../styles/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/primitives.dart';
import '../widgets/species_photo.dart';
import '../widgets/top_bar.dart';

/// Who took each of the library's photos, as their licences ask. Tapping one
/// opens the original.
class PhotoCreditsScreen extends StatelessWidget {
  const PhotoCreditsScreen({super.key});

  Future<void> _open(BuildContext context, String page) async {
    try {
      if (await launchUrl(
        Uri.parse(page),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (e) {
      debugPrint('Could not open $page: $e');
    }
    if (context.mounted) {
      showAppSnack(context, "Couldn't open your browser.", error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = SpeciesLibrary.ready?.photos ?? const [];
    return Scaffold(
      appBar: const TopBar(title: 'Photo credits'),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: photos.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(Gap.screen, 8, Gap.screen, 14),
              child: Text(
                'The plant photos in Thicket were shared by the people below, '
                'on iNaturalist and Wikimedia Commons. They have been cropped '
                'to a square. Tap one to see the original and its licence.',
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.5,
                  color: context.palette.inkSoft,
                ),
              ),
            );
          }
          final (plant, species, photo) = photos[i - 1];
          return AppRow(
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.screen,
              vertical: 8,
            ),
            leading: ClipRRect(
              borderRadius: AppRadius.leaf(46),
              child: SizedBox.square(
                dimension: 46,
                child: SpeciesPicture(name: species),
              ),
            ),
            title: plant,
            subtitle: photo.credit,
            chevron: true,
            onTap: () => _open(context, photo.page),
          );
        },
      ),
    );
  }
}

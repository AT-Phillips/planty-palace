import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import 'primitives.dart';
import '../styles/thicket_icons.dart';

/// The photo at the top of a form: tap to add one or change it.
class PhotoField extends StatelessWidget {
  /// The current picture, or null if there isn't one.
  final Widget? photo;

  /// Stands in while there is no [photo], such as a library picture.
  final Widget? placeholder;
  final VoidCallback onTap;
  final double height;

  const PhotoField({
    super.key,
    required this.photo,
    this.placeholder,
    required this.onTap,
    this.height = 200,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shown = photo ?? placeholder;
    return Semantics(
      button: true,
      label: photo == null ? 'Add a photo' : 'Change photo',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: AppRadius.leaf(height),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child:
                shown == null
                    ? ColoredBox(
                      color: p.ground2,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(ThicketIcons.camera, size: 30, color: p.inkSoft),
                          const SizedBox(height: 8),
                          Text(
                            'Add a photo',
                            style: TextStyle(color: p.inkSoft),
                          ),
                        ],
                      ),
                    )
                    : Stack(
                      fit: StackFit.expand,
                      children: [
                        shown,
                        Positioned(
                          left: 14,
                          bottom: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              photo == null
                                  ? 'Add your own photo'
                                  : 'Change photo',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import 'primitives.dart';

/// The photo at the top of a form: tap to add one or change it.
class PhotoField extends StatelessWidget {
  /// The current picture, or null if there isn't one.
  final Widget? photo;
  final VoidCallback onTap;
  final double height;

  const PhotoField({
    super.key,
    required this.photo,
    required this.onTap,
    this.height = 180,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: photo == null ? 'Add a photo' : 'Change photo',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: AppRadius.lgAll,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child:
                photo == null
                    ? ColoredBox(
                      color: p.ground2,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            size: 30,
                            color: p.inkSoft,
                          ),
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
                        photo!,
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Change photo',
                              style: TextStyle(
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

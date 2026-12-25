import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'app_bottom_sheet.dart';
import 'app_dialogs.dart';
import '../styles/thicket_icons.dart';

/// What came back from [choosePhoto]: a new [file], or a request to remove
/// the current one.
typedef PhotoChoice = ({File? file, bool remove});

/// Asks where a photo should come from, then gets it. Null if cancelled.
Future<PhotoChoice?> choosePhoto(
  BuildContext context, {
  required String title,
  bool canRemove = false,
}) async {
  final choice = await showAppActionSheet<String>(
    context,
    title: title,
    actions: [
      const AppSheetAction(
        icon: ThicketIcons.camera,
        label: 'Take a photo',
        value: 'camera',
      ),
      const AppSheetAction(
        icon: ThicketIcons.gallery,
        label: 'Choose from library',
        value: 'library',
      ),
      if (canRemove)
        const AppSheetAction(
          icon: ThicketIcons.trash,
          label: 'Remove photo',
          value: 'remove',
          destructive: true,
        ),
    ],
  );
  if (choice == null || !context.mounted) return null;
  if (choice == 'remove') return (file: null, remove: true);
  final file = await pickPhoto(
    context,
    choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
  );
  return file == null ? null : (file: file, remove: false);
}

/// Gets one photo, scaled down so it uploads quickly and doesn't fill up
/// storage. Null if cancelled or not allowed.
Future<File?> pickPhoto(BuildContext context, ImageSource source) async {
  try {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    return picked == null ? null : File(picked.path);
  } on PlatformException catch (e) {
    debugPrint('Could not get a photo: $e');
    if (context.mounted) {
      final thing = source == ImageSource.camera ? 'the camera' : 'your photos';
      showAppSnack(
        context,
        "Thicket can't open $thing. Check its permissions in your phone's "
        'settings.',
        error: true,
      );
    }
    return null;
  }
}

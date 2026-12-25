import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Android's back, home and recents buttons, drawn straight onto whatever the
/// app has at the bottom of the screen instead of on a gray strip of their
/// own. Phones without those buttons, and iPhones, are unaffected.
SystemUiOverlayStyle bottomButtons({required bool onDark}) =>
    SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemNavigationBarIconBrightness:
          onDark ? Brightness.light : Brightness.dark,
    );

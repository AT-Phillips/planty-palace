import 'package:flutter/material.dart';

import '../styles/app_theme.dart';

/// The app bar on every screen. A fixed height and a plain background: it
/// doesn't collapse, blur or change as the content scrolls.
class TopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;

  const TopBar({super.key, required this.title, this.actions});

  /// Slightly taller than [kToolbarHeight], for the large serif title.
  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 64,
      // Lines the title up with the page below it, or tucks it by the arrow.
      titleSpacing:
          ModalRoute.of(context)?.impliesAppBarDismissal ?? false ? 0 : 20,
      title: Text(title),
      actions: actions,
      backgroundColor: context.palette.ground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    );
  }
}

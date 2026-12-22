import 'package:flutter/material.dart';

import '../screens/account_screen.dart';
import '../services/auth_service.dart';
import 'profile_avatar.dart';
import '../utils/app_page_route.dart';

/// The profile picture in Today's app bar, which opens Settings.
class AccountButton extends StatelessWidget {
  const AccountButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Tooltip(
        message: 'Settings',
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.push(context, appRoute(const AccountScreen())),
          child: ProfileAvatar(
            photoUrl: AuthService.instance.photoUrl,
            size: 36,
          ),
        ),
      ),
    );
  }
}

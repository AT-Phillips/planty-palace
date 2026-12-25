import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../content/app_links.dart';
import '../content/faq_content.dart';
import '../content/legal_content.dart';
import '../screens/info_screen.dart';
import '../screens/photo_credits_screen.dart';
import '../services/notification_preferences.dart';
import '../services/notification_service.dart';
import '../services/theme_controller.dart';
import '../services/weather_preferences.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import 'app_dialogs.dart';
import 'inset_group.dart';
import 'interval_picker.dart';
import 'primitives.dart';
import '../styles/thicket_icons.dart';

/// All former Settings-tab content, as a plain widget (no Scaffold/AppBar of
/// its own) so it can be embedded inline at the bottom of the Account screen
/// instead of living in a separate tab.
///
/// Deliberately three short sections rather than a header per setting, and
/// no accent-color picker - see [ThemeController] for why the brand accent
/// is fixed.
class SettingsSections extends StatelessWidget {
  const SettingsSections({super.key});

  Future<void> _rateApp(BuildContext context) async {
    try {
      final launched = await launchUrl(
        Uri.parse(appStoreReviewUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        showAppSnack(context, "Couldn't open the App Store.", error: true);
      }
    } catch (_) {
      if (context.mounted) {
        showAppSnack(context, "Couldn't open the App Store.", error: true);
      }
    }
  }

  Future<void> _shareApp() async {
    await Share.share(
      'Check out Thicket, the plant-care app I use: $appStoreUrl',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _TodaySection(),
        const _AppearanceSection(),
        InsetGroup(
          header: 'Support',
          dividerIndent: 56,
          children: [
            InsetRow(
              icon: Icons.help_outline,
              title: 'Help',
              onTap:
                  () => Navigator.push(
                    context,
                    appRoute(
                      const InfoScreen(
                        title: 'Help',
                        qaEntries: faqEntries,
                        showContactButton: true,
                      ),
                    ),
                  ),
            ),
            // Both deep-link to the App Store listing, which does not exist
            // while the app is TestFlight-only - see app_links.dart.
            if (hasAppStoreListing) ...[
              InsetRow(
                icon: Icons.star_outline,
                title: 'Rate Thicket',
                onTap: () => _rateApp(context),
              ),
              InsetRow(
                icon: Icons.share_outlined,
                title: 'Share Thicket',
                onTap: _shareApp,
              ),
            ],
          ],
        ),
        InsetGroup(
          header: 'About',
          children: [
            InsetRow(
              title: 'Photo credits',
              onTap:
                  () => Navigator.push(
                    context,
                    appRoute(const PhotoCreditsScreen()),
                  ),
            ),
            InsetRow(
              title: 'Privacy Policy',
              onTap:
                  () => Navigator.push(
                    context,
                    appRoute(
                      const InfoScreen(
                        title: 'Privacy Policy',
                        body: privacyPolicyText,
                      ),
                    ),
                  ),
            ),
            InsetRow(
              title: 'Terms & Conditions',
              onTap:
                  () => Navigator.push(
                    context,
                    appRoute(
                      const InfoScreen(
                        title: 'Terms & Conditions',
                        body: termsAndConditionsText,
                      ),
                    ),
                  ),
            ),
          ],
        ),
        Gap.sm,
      ],
    );
  }
}

/// The daily reminder, and what shows at the top of Today.
class _TodaySection extends StatefulWidget {
  const _TodaySection();

  @override
  State<_TodaySection> createState() => _TodaySectionState();
}

class _TodaySectionState extends State<_TodaySection> {
  /// Checked again on the way back from the phone's settings.
  late final AppLifecycleListener _lifecycle;
  bool _blocked = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
    NotificationPreferences.instance.enabled.addListener(_check);
    _check();
  }

  @override
  void dispose() {
    NotificationPreferences.instance.enabled.removeListener(_check);
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final blocked = await NotificationService().isBlocked();
    if (!mounted || blocked == _blocked) return;
    setState(() => _blocked = blocked);
    if (!blocked) await NotificationService().refresh();
  }

  Future<void> _pickTime(BuildContext context, TimeOfDay current) async {
    final picked = await pickTime(
      context,
      title: 'Remind me at',
      current: current,
    );
    if (picked != null) {
      await NotificationPreferences.instance.setReminderTime(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reminders = NotificationPreferences.instance;
    final weather = WeatherPreferences.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([
        reminders.enabled,
        reminders.reminderTime,
        weather.enabled,
      ]),
      builder: (context, _) {
        final time = reminders.reminderTime.value;
        return InsetGroup(
          header: 'Reminders and weather',
          dividerIndent: 56,
          children: [
            InsetSwitchRow(
              icon: ThicketIcons.bell,
              title: 'Care reminder',
              subtitle: 'Once a day, only when something is due',
              value: reminders.enabled.value,
              onChanged: reminders.setEnabled,
            ),
            if (reminders.enabled.value && _blocked)
              InsetRow(
                icon: ThicketIcons.bell,
                iconColor: context.palette.coral,
                title: "Blocked in your phone's settings",
                titleColor: context.palette.coral,
                value: 'Fix',
                onTap: Geolocator.openAppSettings,
              ),
            if (reminders.enabled.value)
              InsetRow(
                icon: ThicketIcons.clock,
                title: 'Remind me at',
                value: time.format(context),
                onTap: () => _pickTime(context, time),
              ),
            InsetSwitchRow(
              icon: ThicketIcons.sun,
              title: 'Local weather',
              subtitle: 'Shown at the top of Today',
              value: weather.enabled.value,
              onChanged: weather.setEnabled,
            ),
          ],
        );
      },
    );
  }
}

/// Theme mode and ground palette.
///
/// The two settings that change how the app looks, presented as what they
/// actually are - a mode switch and a set of named looks - rather than as
/// rows of unlabelled colored dots.
class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return InsetGroup(
      header: 'Appearance',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Theme',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 10),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.instance.themeMode,
                builder: (context, mode, _) {
                  const modes = [
                    ThemeMode.system,
                    ThemeMode.light,
                    ThemeMode.dark,
                  ];
                  return SegmentedTabs(
                    labels: const ['System', 'Light', 'Dark'],
                    selected: modes.indexOf(mode),
                    onChanged:
                        (i) => ThemeController.instance.setThemeMode(modes[i]),
                  );
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Background',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<int>(
                valueListenable:
                    ThemeController.instance.backgroundPaletteIndex,
                builder: (context, selectedIndex, _) {
                  final brightness = Theme.of(context).brightness;
                  final palettes = ThemeController.backgroundPalettes;
                  return Row(
                    children: [
                      for (var i = 0; i < palettes.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _PaletteSwatch(
                            name: palettes[i].name,
                            color: palettes[i].swatchFor(brightness),
                            selected: i == selectedIndex,
                            onTap:
                                () => ThemeController.instance
                                    .setBackgroundPalette(i),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A named background option: the tone itself as a tall rounded tile with its
/// name beneath, instead of a bare 28px dot. Several grounds are near-black
/// or near-white, so the tile always carries a hairline and the selected one
/// gets a fern ring - otherwise the current choice is invisible against the
/// card it sits on.
class _PaletteSwatch extends StatelessWidget {
  final String name;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _PaletteSwatch({
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 44,
            decoration: BoxDecoration(
              color: color,
              borderRadius: AppRadius.smAll,
              border: Border.all(
                color: selected ? p.fern : p.line,
                width: selected ? 2.5 : 1,
              ),
            ),
            child:
                selected
                    ? Center(
                      child: Icon(ThicketIcons.check, size: 18, color: p.fern),
                    )
                    : null,
          ),
          const SizedBox(height: 6),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? p.fern : p.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}

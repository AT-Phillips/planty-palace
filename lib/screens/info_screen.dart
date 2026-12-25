import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../content/app_links.dart';
import '../styles/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/top_bar.dart';
import '../widgets/primitives.dart';
import '../widgets/foliage.dart';
import '../widgets/symptom_drawing.dart';

/// Generic static-content screen, reused for Help & Support, FAQ, Privacy
/// Policy, Terms & Conditions, Billing Terms, and every Guide - instead of
/// several near-duplicate screens.
///
/// Long-form reading is the one place in the app where measure and leading
/// matter more than chrome, so this sets a comfortable line height and a
/// serif question heading rather than reusing the dense body defaults.
class InfoScreen extends StatelessWidget {
  final String title;
  final String? body;
  final List<(String, String)>? qaEntries;
  final bool showContactButton;

  /// A picture and a line to open the page with.
  final Symptom? drawing;
  final IconData? icon;
  final String? summary;

  const InfoScreen({
    super.key,
    required this.title,
    this.body,
    this.qaEntries,
    this.showContactButton = false,
    this.drawing,
    this.icon,
    this.summary,
  });

  Future<void> _contactSupport(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: supportEmail,
      query: 'subject=${Uri.encodeComponent('Thicket Support')}',
    );
    // launchUrl throws when no mail client is configured; without this the
    // button simply appeared to do nothing.
    try {
      final launched = await launchUrl(uri);
      if (!launched && context.mounted) {
        showAppSnack(
          context,
          'No email app is set up on this device.',
          error: true,
        );
      }
    } catch (_) {
      if (context.mounted) {
        showAppSnack(context, 'Could not open your email app.', error: true);
      }
    }
  }

  /// The picture on the canopy, with the short answer beside it.
  Widget _opening(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(
        bottom: 28 + MediaQuery.paddingOf(context).bottom,
      ),
      child: CanopyPanel(
        borderRadius: AppRadius.leaf(130),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 96,
              height: 96,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.onCanopy,
                borderRadius: AppRadius.leaf(96),
              ),
              child:
                  drawing != null
                      ? SymptomDrawing(drawing!)
                      : Icon(icon, size: 44, color: p.canopy),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Text(
                summary!,
                style: AppTheme.plantNameStyle(
                  context,
                  size: 20,
                ).copyWith(color: p.onCanopy, height: 1.3),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bodyStyle = TextStyle(fontSize: 14.5, height: 1.62, color: p.inkSoft);

    return Scaffold(
      appBar: TopBar(title: title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 40),
        children: [
          if (summary != null) _opening(context),
          if (body != null) Text(body!, style: bodyStyle),
          if (qaEntries != null)
            for (final (question, answer) in qaEntries!)
              Padding(
                padding: const EdgeInsets.only(bottom: 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // "What you see: what it is" reads as a sign and its cause.
                    if (question.split(': ') case [
                      final sign,
                      final cause,
                    ]) ...[
                      Text(
                        sign,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: p.fern,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        cause[0].toUpperCase() + cause.substring(1),
                        style: AppTheme.plantNameStyle(context, size: 21),
                      ),
                    ] else
                      Text(
                        question,
                        style: AppTheme.plantNameStyle(context, size: 19),
                      ),
                    const SizedBox(height: 7),
                    Text(answer, style: bodyStyle),
                  ],
                ),
              ),
          if (showContactButton) ...[
            Gap.sm,
            OutlinedButton.icon(
              onPressed: () => _contactSupport(context),
              icon: const Icon(Icons.email_outlined, size: 18),
              label: const Text('Contact us'),
            ),
          ],
        ],
      ),
    );
  }
}

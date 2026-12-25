import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import '../styles/thicket_icons.dart';
import 'primitives.dart';

/// The app's search input: a soft filled pill with a leading magnifier and a
/// clear button that appears once there is text.
///
/// Deliberately does *not* use the global [InputDecorationTheme] the forms
/// use. That theme is an outlined 20dp-radius box, which is right for a text
/// field you fill in but reads as a form control rather than a search affordance -
/// the outline draws as much attention as the content. A borderless filled
/// pill is the shape search has settled on across modern mobile apps, and it
/// lets the results below carry the visual weight.
class SearchField extends StatefulWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;

  const SearchField({
    super.key,
    required this.controller,
    required this.hintText,
    this.onChanged,
  });

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() => setState(() {});

  void _clear() {
    widget.controller.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasText = widget.controller.text.isNotEmpty;

    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: p.ground2,
        borderRadius: AppRadius.control,
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(ThicketIcons.explore, size: 19, color: p.inkFaint),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: widget.controller,
              onChanged: widget.onChanged,
              textInputAction: TextInputAction.search,
              style: TextStyle(fontSize: 14.5, color: p.ink),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: TextStyle(fontSize: 14.5, color: p.inkFaint),
                // Strip the global outlined/filled decoration entirely - the
                // surrounding pill is the visual, the field itself is bare.
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (hasText)
            GestureDetector(
              onTap: _clear,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Icon(Icons.cancel_rounded, size: 17, color: p.inkFaint),
              ),
            )
          else
            const SizedBox(width: 14),
        ],
      ),
    );
  }
}

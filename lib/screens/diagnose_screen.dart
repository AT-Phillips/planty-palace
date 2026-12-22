import 'dart:async';

import 'package:flutter/material.dart';

import '../content/problems_content.dart';
import '../services/pest_disease_service.dart';
import '../utils/app_page_route.dart';
import '../widgets/empty_state.dart';
import '../widgets/top_bar.dart';
import '../widgets/primitives.dart';
import '../widgets/search_field.dart';
import '../widgets/section_header.dart';
import '../widgets/shimmer.dart';
import 'info_screen.dart';

/// Something looks wrong with a plant: start from what you can see, or look
/// up a pest or disease by name.
class DiagnoseScreen extends StatefulWidget {
  const DiagnoseScreen({super.key});

  @override
  State<DiagnoseScreen> createState() => _DiagnoseScreenState();
}

class _DiagnoseScreenState extends State<DiagnoseScreen> {
  final _search = TextEditingController();
  Timer? _pause;
  List<PestDiseaseInfo> _online = const [];
  bool _searching = false;
  bool _failed = false;

  @override
  void dispose() {
    _pause?.cancel();
    _search.dispose();
    super.dispose();
  }

  List<Problem> _matching(String query) => [
    for (final problem in [...symptoms, ...pestsAndDiseases])
      if (problem.matches(query)) problem,
  ];

  /// The app's own answers show as you type. The online list, which is
  /// limited, is only asked about things the app knows nothing of.
  void _onChanged(String text) {
    _pause?.cancel();
    final query = text.trim();
    final goOnline = query.length >= 3 && _matching(query).isEmpty;
    setState(() {
      _online = const [];
      _failed = false;
      _searching = goOnline;
    });
    if (!goOnline) return;
    _pause = Timer(const Duration(milliseconds: 600), () async {
      List<PestDiseaseInfo>? found;
      try {
        found = await PestDiseaseService().search(query);
      } catch (e) {
        debugPrint('Problem search failed: $e');
      }
      if (!mounted || query != _search.text.trim()) return;
      setState(() {
        _online = found ?? const [];
        _failed = found == null;
        _searching = false;
      });
    });
  }

  void _open(String title, List<(String, String)> sections) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.push(
      context,
      appRoute<void>(InfoScreen(title: title, qaEntries: sections)),
    );
  }

  Widget _card(List<Problem> problems) => RowCard(
    children: [
      for (final problem in problems)
        AppRow(
          leading: IconTile(problem.icon),
          title: problem.name,
          subtitle: problem.summary,
          chevron: true,
          onTap: () => _open(problem.name, problem.sections),
        ),
    ],
  );

  Widget _list(List<Widget> children) => ListView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(Gap.screen, 10, Gap.screen, 28),
    children: children,
  );

  Widget _body() {
    final query = _search.text.trim();
    if (query.isEmpty) {
      return _list([
        const SectionHeader('What do you see?'),
        _card(symptoms),
        Gap.lg,
        const SectionHeader('Pests and diseases'),
        _card(pestsAndDiseases),
      ]);
    }
    final matches = _matching(query);
    if (matches.isNotEmpty) return _list([_card(matches)]);
    if (_searching) return const SearchSkeletonList();
    if (_online.isNotEmpty) {
      return _list([
        RowCard(
          children: [
            for (final info in _online)
              AppRow(
                leading: const IconTile(Icons.bug_report_outlined),
                title: info.commonName,
                subtitle: info.scientificName,
                subtitleItalic: true,
                chevron: true,
                onTap:
                    () => _open(info.commonName, [
                      if (info.description != null)
                        ('What it is', info.description!),
                      if (info.solution != null) ('What to do', info.solution!),
                      if (info.hostPlants.isNotEmpty)
                        ('Often seen on', info.hostPlants.join(', ')),
                      if (info.description == null && info.solution == null)
                        (
                          'No details yet',
                          'There is no advice on file for this one.',
                        ),
                    ]),
              ),
          ],
        ),
      ]);
    }
    return EmptyState(
      icon: _failed ? Icons.cloud_off_rounded : Icons.search_off,
      title: _failed ? "Couldn't search online" : 'No matches',
      message:
          _failed
              ? 'Check your connection, or pick what you see from the list.'
              : 'Describe what you see, like "yellow leaves" or "white fuzz".',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const TopBar(title: 'Diagnose'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 4, Gap.screen, 8),
            child: SearchField(
              controller: _search,
              hintText: 'Search a symptom or pest',
              onChanged: _onChanged,
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }
}

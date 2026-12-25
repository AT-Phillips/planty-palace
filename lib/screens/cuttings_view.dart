import 'package:flutter/material.dart';

import '../models/propagation.dart';
import '../services/propagation_repository.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import '../utils/relative_time.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/empty_state.dart';
import '../widgets/primitives.dart';
import '../widgets/propagation_thumbnail.dart';
import '../widgets/shimmer.dart';
import 'cutting_detail_screen.dart';
import '../styles/thicket_icons.dart';

/// The Cuttings part of the Plants tab: cuttings and divisions still rooting.
/// Once one is potted up it becomes a plant.
class CuttingsView extends StatefulWidget {
  final VoidCallback onAdd;

  const CuttingsView({super.key, required this.onAdd});

  @override
  State<CuttingsView> createState() => CuttingsViewState();
}

class CuttingsViewState extends State<CuttingsView> {
  final _repository = PropagationRepository();
  List<Propagation> _cuttings = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    List<Propagation>? loaded;
    try {
      loaded = await _repository.getPropagations();
    } catch (e) {
      debugPrint('Failed to load cuttings: $e');
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = loaded == null && _cuttings.isEmpty;
      if (loaded != null) {
        // Still rooting first; the ones that made it after.
        _cuttings = [
          ...loaded.where((c) => !c.isPromoted),
          ...loaded.where((c) => c.isPromoted),
        ];
      }
    });
  }

  Future<void> _open(Propagation cutting) async {
    await Navigator.push(
      context,
      appRoute<void>(CuttingDetailScreen(cutting: cutting)),
    );
    if (mounted) load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const CareListSkeleton(rows: 5);
    if (_failed) {
      return AppErrorView(
        message:
            'Your cuttings could not be loaded. Check your connection and '
            'try again.',
        onRetry: load,
      );
    }
    if (_cuttings.isEmpty) {
      return EmptyState(
        icon: ThicketIcons.prune,
        title: 'No cuttings yet',
        message:
            'Keep track of cuttings and divisions while they root, then turn '
            'them into plants.',
        actionLabel: 'Add a cutting',
        onAction: widget.onAdd,
      );
    }
    final p = context.palette;
    return RefreshIndicator.adaptive(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 24),
        children: [
          Column(
            children: [
              for (final c in _cuttings)
                AppRow(
                  key: ValueKey(c.id),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  leading: PropagationThumbnail(propagation: c),
                  title: c.name,
                  serifTitle: true,
                  subtitle: '${c.method} · ${startedAgoText(c.startedAt)}',
                  trailing:
                      c.isPromoted
                          ? Text(
                            'Now a plant',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: p.fern,
                            ),
                          )
                          : null,
                  chevron: true,
                  onTap: () => _open(c),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

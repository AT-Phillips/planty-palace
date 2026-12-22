import 'dart:io';

import 'package:flutter/material.dart';

import '../models/propagation.dart';
import '../services/plant_store.dart';
import '../services/propagation_repository.dart';
import '../utils/friendly_date.dart';
import '../utils/haptics.dart';
import '../utils/permanent_image.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/top_bar.dart';
import '../widgets/inset_group.dart';
import '../widgets/photo_field.dart';
import '../widgets/photo_picker.dart';
import '../widgets/plant_thumbnail.dart';
import '../widgets/primitives.dart';
import '../widgets/propagation_thumbnail.dart';

const _methods = ['Water', 'Soil', 'Air Layering', 'Division', 'Other'];

/// Adds or edits a cutting. Returns the saved [Propagation].
class CuttingFormScreen extends StatefulWidget {
  final Propagation? cutting;

  const CuttingFormScreen({super.key, this.cutting});

  @override
  State<CuttingFormScreen> createState() => _CuttingFormScreenState();
}

class _CuttingFormScreenState extends State<CuttingFormScreen> {
  final _repository = PropagationRepository();
  late final _name = TextEditingController(text: widget.cutting?.name);
  late final _notes = TextEditingController(text: widget.cutting?.notes);
  late String _method = widget.cutting?.method ?? _methods.first;
  late DateTime _started =
      DateTime.tryParse(widget.cutting?.startedAt ?? '') ?? DateTime.now();
  late String? _parentId = widget.cutting?.parentPlantId;
  File? _newPhoto;
  bool _photoRemoved = false;
  bool _saving = false;

  PlantStore get _store => PlantStore.instance;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool get _hasSavedPhoto =>
      !_photoRemoved &&
      widget.cutting != null &&
      (widget.cutting!.photoUrl != null ||
          widget.cutting!.imagePath.isNotEmpty);

  Future<void> _changePhoto() async {
    final choice = await choosePhoto(
      context,
      title: 'Cutting photo',
      canRemove: _newPhoto != null || _hasSavedPhoto,
    );
    if (choice == null || !mounted) return;
    setState(() {
      _newPhoto = choice.file;
      _photoRemoved = choice.remove;
    });
  }

  Future<void> _pickMethod() async {
    final choice = await showAppActionSheet<String>(
      context,
      title: 'How is it rooting?',
      actions: [
        for (final m in _methods)
          AppSheetAction(
            icon:
                m == _method
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
            label: m,
            value: m,
          ),
      ],
    );
    if (choice != null) setState(() => _method = choice);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final earliest = DateTime(now.year - 5);
    final picked = await showDatePicker(
      context: context,
      initialDate: _started.isBefore(earliest) ? earliest : _started,
      firstDate: earliest,
      lastDate: now,
    );
    if (picked != null) setState(() => _started = picked);
  }

  Future<void> _pickParent() async {
    const none = '';
    final plants = [..._store.plants]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final choice = await showAppActionSheet<String>(
      context,
      title: 'Which plant is it from?',
      actions: [
        const AppSheetAction(
          icon: Icons.close_rounded,
          label: 'None of mine',
          value: none,
        ),
        for (final p in plants)
          AppSheetAction(
            icon:
                p.id == _parentId
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
            label: p.name,
            value: p.id!,
          ),
      ],
    );
    if (choice == null || !mounted) return;
    setState(() {
      _parentId = choice == none ? null : choice;
      final parent = _store.plant(_parentId);
      if (_name.text.trim().isEmpty && parent != null) {
        _name.text = '${parent.name} cutting';
      }
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showAppSnack(context, 'Give it a name first');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _saving = true);
    try {
      final before = widget.cutting;
      final photo =
          _newPhoto == null
              ? null
              : await ensurePermanentPlantImage(_newPhoto!);
      final parent = _store.plant(_parentId);
      // Starts from everything already saved, so a cutting that became a plant
      // stays one after an edit.
      var cutting = Propagation.fromMap({
        ...?before?.toMap(),
        'name': name,
        'method': _method,
        'startedAt': _started.toIso8601String(),
        'notes': _notes.text.trim(),
        'parentPlantId': _parentId,
        'parentSpeciesSnapshot':
            parent?.species ??
            (_parentId == null ? null : before?.parentSpeciesSnapshot),
        'imagePath':
            photo?.path ?? (_photoRemoved ? '' : before?.imagePath ?? ''),
        if (_photoRemoved) 'photoUrl': null,
      }, id: before?.id);

      if (before == null) {
        final id = await _repository.insertPropagation(cutting);
        cutting = cutting.copyWith(id: id);
      } else {
        await _repository.updatePropagation(cutting);
      }
      if (photo != null) {
        try {
          final added = await _repository.addPhoto(cutting.id!, photo);
          cutting = cutting.copyWith(photoUrl: added.photoUrl);
        } catch (e) {
          // Still on this phone, so not worth failing the save over.
          debugPrint('Cutting photo upload failed: $e');
        }
      }
      if (!mounted) return;
      Haptics.medium();
      Navigator.pop(context, cutting);
    } catch (e) {
      debugPrint('Failed to save cutting: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnack(
        context,
        "Couldn't save this cutting. Check your connection and try again.",
        error: true,
      );
    }
  }

  Widget? _photo() {
    if (_newPhoto != null) {
      return Image.file(
        _newPhoto!,
        fit: BoxFit.cover,
        cacheWidth: 1080,
        errorBuilder: (_, __, ___) => const BotanicalPlaceholder(seed: 1),
      );
    }
    if (!_hasSavedPhoto) return null;
    return PropagationThumbnail(
      propagation: widget.cutting!,
      size: double.infinity,
      borderRadius: BorderRadius.zero,
    );
  }

  Widget _field(
    TextEditingController controller,
    String hint, {
    bool multiline = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: TextField(
        controller: controller,
        minLines: multiline ? 3 : 1,
        maxLines: multiline ? null : 1,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          hintText: hint,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adding = widget.cutting == null;
    return Scaffold(
      appBar: TopBar(title: adding ? 'New cutting' : 'Edit cutting'),
      bottomNavigationBar: BottomAction(
        label: adding ? 'Add cutting' : 'Save changes',
        busy: _saving,
        onPressed: _save,
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, 18),
            child: PhotoField(photo: _photo(), onTap: _changePhoto),
          ),
          InsetGroup(
            dividerIndent: 56,
            children: [
              _field(_name, 'Name'),
              InsetRow(
                icon: Icons.local_florist_outlined,
                title: 'From',
                value: _store.plant(_parentId)?.name ?? 'None of mine',
                onTap: _pickParent,
              ),
              InsetRow(
                icon: Icons.content_cut,
                title: 'Rooting in',
                value: _method,
                onTap: _pickMethod,
              ),
              InsetRow(
                icon: Icons.calendar_today_outlined,
                title: 'Started',
                value: friendlyDate(_started.toIso8601String()),
                onTap: _pickDate,
              ),
            ],
          ),
          InsetGroup(
            header: 'Notes',
            children: [_field(_notes, 'Optional', multiline: true)],
          ),
        ],
      ),
    );
  }
}

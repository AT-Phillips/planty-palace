import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../models/plant.dart';
import '../models/plant_photo.dart';
import '../models/propagation.dart';
import '../services/photo_storage_service.dart';
import '../services/plant_store.dart';
import '../services/propagation_repository.dart';
import '../services/species_library.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import '../utils/permanent_image.dart';
import '../utils/relative_time.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/top_bar.dart';
import '../widgets/growth_photos.dart';
import '../widgets/photo_picker.dart';
import '../widgets/primitives.dart';
import '../widgets/propagation_thumbnail.dart';
import '../widgets/section_header.dart';
import 'cutting_form_screen.dart';
import 'main_shell.dart';
import 'plant_form_screen.dart';
import '../styles/thicket_icons.dart';

/// One cutting, until it is ready to be a plant.
class CuttingDetailScreen extends StatefulWidget {
  final Propagation cutting;

  const CuttingDetailScreen({super.key, required this.cutting});

  @override
  State<CuttingDetailScreen> createState() => _CuttingDetailScreenState();
}

class _CuttingDetailScreenState extends State<CuttingDetailScreen> {
  final _repository = PropagationRepository();
  late Propagation _cutting = widget.cutting;
  List<PlantPhoto> _photos = const [];
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    try {
      final photos = await _repository.getPhotos(_cutting.id!);
      if (mounted) setState(() => _photos = photos);
    } catch (e) {
      debugPrint('Failed to load cutting photos: $e');
    }
  }

  void _setCover(String? photoUrl) => setState(() {
    // Built as a map because copyWith can't set a field back to null.
    _cutting = Propagation.fromMap({
      ..._cutting.toMap(),
      'photoUrl': photoUrl,
      'imagePath': '',
    }, id: _cutting.id);
  });

  Future<void> _edit() async {
    final saved = await Navigator.of(
      context,
      rootNavigator: true,
    ).push(appRoute<Propagation>(CuttingFormScreen(cutting: _cutting)));
    if (saved == null || !mounted) return;
    setState(() => _cutting = saved);
    _loadPhotos();
  }

  Future<void> _delete() async {
    final confirmed = await showAppConfirm(
      context,
      title: 'Delete ${_cutting.name}?',
      message: 'Its photos and notes go too. This cannot be undone.',
      confirmLabel: 'Delete cutting',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await _repository.deletePropagation(_cutting.id!);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Failed to delete a cutting: $e');
      if (mounted) {
        showAppSnack(context, "Couldn't delete this cutting.", error: true);
      }
    }
  }

  Future<void> _menu() async {
    final choice = await showAppActionSheet<String>(
      context,
      title: _cutting.name,
      actions: const [
        AppSheetAction(icon: ThicketIcons.edit, label: 'Edit', value: 'edit'),
        AppSheetAction(
          icon: ThicketIcons.trash,
          label: 'Delete cutting',
          value: 'delete',
          destructive: true,
        ),
      ],
    );
    if (!mounted) return;
    if (choice == 'edit') await _edit();
    if (choice == 'delete') await _delete();
  }

  /// The cutting's picture as a file, to start the new plant off with.
  Future<File?> _photoFile() async {
    final local = File(_cutting.imagePath);
    if (_cutting.imagePath.isNotEmpty && await local.exists()) return local;
    final url = _cutting.photoUrl;
    if (url == null) return null;
    try {
      return await PhotoStorageService().ensureLocalCopy(_cutting.id!, url);
    } catch (_) {
      return null;
    }
  }

  Future<void> _makePlant() async {
    final photo = await _photoFile();
    final species = _cutting.parentSpeciesSnapshot ?? _cutting.name;
    final known = (await SpeciesLibrary.load()).find(species);
    if (!mounted) return;
    final plant = await Navigator.of(context, rootNavigator: true).push(
      appRoute<Plant>(
        PlantFormScreen(
          species: known?.scientificName ?? species,
          commonName: known?.commonName,
          photo: photo,
          // "Pothos cutting" stops being true the moment it is a plant.
          nickname:
              _cutting.name.toLowerCase().contains('cutting')
                  ? null
                  : _cutting.name,
        ),
      ),
    );
    if (plant == null || !mounted) return;
    setState(
      () =>
          _cutting = _cutting.copyWith(
            isPromoted: true,
            promotedPlantId: plant.id,
          ),
    );
    unawaited(
      _repository
          .markPromoted(_cutting.id!, plant.id!)
          .catchError((Object e) => debugPrint('Marking potted failed: $e')),
    );
    MainShell.of(context)?.openPlant(plant.id!);
  }

  Future<void> _addPhoto() async {
    final choice = await choosePhoto(context, title: 'Add a photo');
    if (choice?.file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final file = await ensurePermanentPlantImage(choice!.file!);
      final photo = await _repository.addPhoto(_cutting.id!, file);
      if (!mounted) return;
      setState(() {
        _photos = [photo, ..._photos];
        _cutting = _cutting.copyWith(
          photoUrl: photo.photoUrl,
          imagePath: file.path,
        );
      });
    } catch (e) {
      debugPrint('Failed to add a photo: $e');
      if (mounted) {
        showAppSnack(
          context,
          "Couldn't add that photo. Check your connection.",
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _onPhoto(PlantPhoto photo, PhotoAction action) async {
    try {
      switch (action) {
        case PhotoAction.cover:
          await _repository.setCoverPhoto(_cutting.id!, photo);
          if (mounted) _setCover(photo.photoUrl);
        case PhotoAction.delete:
          await _repository.deletePhoto(_cutting.id!, photo);
          if (!mounted) return;
          _photos = _photos.where((p) => p.id != photo.id).toList();
          _setCover(
            photo.photoUrl != _cutting.photoUrl
                ? _cutting.photoUrl
                : _photos.isEmpty
                ? null
                : _photos.first.photoUrl,
          );
      }
    } catch (e) {
      debugPrint('Failed to change a photo: $e');
      if (mounted) {
        showAppSnack(context, "Couldn't change that photo.", error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final store = PlantStore.instance;
    final parent = store.plant(_cutting.parentPlantId);
    final grown = store.plant(_cutting.promotedPlantId);

    return Scaffold(
      appBar: TopBar(
        title: _cutting.name,
        actions: [
          IconButton(
            onPressed: _menu,
            tooltip: 'More',
            icon: const Icon(ThicketIcons.more),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar:
          _cutting.isPromoted
              ? grown == null
                  ? null
                  : BottomAction(
                    label: 'Go to ${grown.name}',
                    onPressed:
                        () => MainShell.of(context)?.openPlant(grown.id!),
                  )
              : BottomAction(
                label: "It's rooted: make it a plant",
                onPressed: _makePlant,
              ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.screen, 4, Gap.screen, 28),
        children: [
          SizedBox(
            height: 220,
            child: PropagationThumbnail(
              propagation: _cutting,
              size: double.infinity,
              borderRadius: AppRadius.leaf(220),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            [
              _cutting.method,
              startedAgoText(_cutting.startedAt),
              if (parent != null) 'from ${parent.name}',
            ].join(' · '),
            style: TextStyle(fontSize: 14, color: p.inkSoft),
          ),
          if (_cutting.notes.isNotEmpty) ...[
            Gap.lg,
            const SectionHeader('Notes'),
            Text(
              _cutting.notes,
              style: const TextStyle(fontSize: 14.5, height: 1.55),
            ),
          ],
          Gap.lg,
          SectionHeader(
            'Photos',
            action:
                _uploading
                    ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                    )
                    : SectionAction(label: 'Add photo', onPressed: _addPhoto),
          ),
          if (_photos.isEmpty)
            Text(
              'Add one now and then to see the roots come in.',
              style: TextStyle(fontSize: 14, height: 1.5, color: p.inkSoft),
            )
          else
            GrowthPhotos(
              photos: _photos,
              coverUrl: _cutting.photoUrl,
              onAction: _onPhoto,
            ),
        ],
      ),
    );
  }
}

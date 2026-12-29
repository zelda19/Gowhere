import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../services/photo_service.dart';
import '../theme/gowhere_theme.dart';
import '../utils/external_url_policy.dart';
import '../utils/maps_parser.dart';
import 'photo_upload_field.dart';

class PlaceFormResult {
  const PlaceFormResult.saved({
    required this.place,
    this.visit,
    this.warning,
  }) : deletedPlaceId = null;

  const PlaceFormResult.deleted(this.deletedPlaceId)
      : place = null,
        visit = null,
        warning = null;

  final Place? place;
  final PlaceVisit? visit;
  final String? warning;
  final String? deletedPlaceId;
}

Future<PlaceFormResult?> showPlaceFormSheet({
  required BuildContext context,
  required String shareCode,
  required String memberId,
  String? sessionToken,
  required BoardMode initialMode,
  required GoWhereApi api,
  Place? existingPlace,
  double? initialLat,
  double? initialLng,
  String? initialName,
  String? initialMapsUrl,
  String? initialSourceUrl,
  VoidCallback? onUnauthorized,
}) {
  return showModalBottomSheet<PlaceFormResult>(
    context: context,
    sheetAnimationStyle: GoWhereTheme.sheetAnimation(context),
    isScrollControlled: true,
    backgroundColor: GoWhereColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(GoWhereRadii.sheet),
      ),
    ),
    builder: (ctx) => _PlaceFormSheetBody(
      shareCode: shareCode,
      memberId: memberId,
      sessionToken: sessionToken,
      initialMode: initialMode,
      api: api,
      existingPlace: existingPlace,
      initialLat: initialLat,
      initialLng: initialLng,
      initialName: initialName,
      initialMapsUrl: initialMapsUrl,
      initialSourceUrl: initialSourceUrl,
      onUnauthorized: onUnauthorized,
    ),
  );
}

class _PlaceFormSheetBody extends StatefulWidget {
  const _PlaceFormSheetBody({
    required this.shareCode,
    required this.memberId,
    this.sessionToken,
    required this.initialMode,
    required this.api,
    this.existingPlace,
    this.initialLat,
    this.initialLng,
    this.initialName,
    this.initialMapsUrl,
    this.initialSourceUrl,
    this.onUnauthorized,
  });

  final String shareCode;
  final String memberId;
  final String? sessionToken;
  final BoardMode initialMode;
  final GoWhereApi api;
  final Place? existingPlace;
  final double? initialLat;
  final double? initialLng;
  final String? initialName;
  final String? initialMapsUrl;
  final String? initialSourceUrl;
  final VoidCallback? onUnauthorized;

  @override
  State<_PlaceFormSheetBody> createState() => _PlaceFormSheetBodyState();
}

class _PlaceFormSheetBodyState extends State<_PlaceFormSheetBody> {
  late final TextEditingController _nameController;
  late final TextEditingController _costController;
  late final TextEditingController _customTagController;
  late final TextEditingController _mapsUrlController;
  late final TextEditingController _sourceUrlController;
  late final TextEditingController _addressController;
  late final TextEditingController _imageUrlController;
  late final TextEditingController _notesController;

  PendingPhoto? _pendingPhoto;

  late BoardMode _mode;
  late int _budgetTier;
  late List<String> _tags;
  double? _lat;
  double? _lng;
  bool _coordsDetected = false;
  bool _shortMapsHint = false;

  bool _markVisited = false;
  int? _rating;
  bool _confirmingDelete = false;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existingPlace != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingPlace;
    _mode = existing?.boardMode ?? widget.initialMode;
    _budgetTier = existing?.budgetTier ?? 2;
    _tags = existing != null ? List<String>.from(existing.tags) : [];
    _lat = existing?.lat ?? widget.initialLat;
    _lng = existing?.lng ?? widget.initialLng;
    _coordsDetected = existing == null &&
        widget.initialLat != null &&
        widget.initialLng != null;

    _nameController = TextEditingController(
      text: existing?.name ?? widget.initialName ?? '',
    );
    _costController = TextEditingController(
      text: existing?.estCostPhp?.toString() ?? '',
    );
    _customTagController = TextEditingController();
    _mapsUrlController = TextEditingController(
      text: existing?.mapsUrl ?? widget.initialMapsUrl ?? '',
    );
    _sourceUrlController = TextEditingController(
      text: existing?.sourceUrl ?? widget.initialSourceUrl ?? '',
    );
    _addressController = TextEditingController(text: existing?.address ?? '');
    _imageUrlController = TextEditingController(text: existing?.imageUrl ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');

    if (existing == null &&
        widget.initialMapsUrl != null &&
        widget.initialMapsUrl!.trim().isNotEmpty) {
      final parsed = parseGoogleMapsCoords(widget.initialMapsUrl!);
      if (parsed != null) {
        _lat = parsed.lat;
        _lng = parsed.lng;
        _coordsDetected = true;
      } else {
        _shortMapsHint = isShortMapsUrl(widget.initialMapsUrl!);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _costController.dispose();
    _customTagController.dispose();
    _mapsUrlController.dispose();
    _sourceUrlController.dispose();
    _addressController.dispose();
    _imageUrlController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onMapsUrlChanged(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _coordsDetected = false;
        _shortMapsHint = false;
      });
      return;
    }

    final parsed = parseGoogleMapsCoords(trimmed);
    if (parsed != null) {
      setState(() {
        _lat = parsed.lat;
        _lng = parsed.lng;
        _coordsDetected = true;
        _shortMapsHint = false;
      });
      return;
    }

    setState(() {
      _coordsDetected = false;
      _shortMapsHint = isShortMapsUrl(trimmed);
    });
  }

  void _toggleTag(String tag) {
    final normalized = tag.trim().toLowerCase();
    if (normalized.isEmpty) return;
    setState(() {
      if (_tags.contains(normalized)) {
        _tags.remove(normalized);
      } else if (_tags.length < 20) {
        _tags.add(normalized);
      }
    });
  }

  void _addCustomTag() {
    final tag = _customTagController.text.trim().toLowerCase();
    if (tag.isEmpty) return;
    if (!_tags.contains(tag) && _tags.length < 20) {
      setState(() => _tags.add(tag));
    }
    _customTagController.clear();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a spot name.');
      return;
    }

    int? estCost;
    final rawCost = _costController.text.trim();
    if (rawCost.isNotEmpty) {
      final parsed = int.tryParse(rawCost);
      if (parsed == null || parsed < 0) {
        setState(() => _error = 'Estimated cost must be a whole number.');
        return;
      }
      estCost = parsed;
    }

    final rawMaps = _mapsUrlController.text.trim();
    if (rawMaps.isNotEmpty && ExternalUrlPolicy.validateMapsUrl(rawMaps) == null) {
      setState(() => _error = 'Maps URL must be a valid HTTPS Google Maps link.');
      return;
    }
    final rawSource = _sourceUrlController.text.trim();
    if (rawSource.isNotEmpty &&
        ExternalUrlPolicy.validateExternalLaunchUrl(rawSource) == null) {
      setState(() => _error = 'Source URL must be a valid HTTPS link.');
      return;
    }
    final rawImage = _imageUrlController.text.trim();
    if (_pendingPhoto == null &&
        rawImage.isNotEmpty &&
        ExternalUrlPolicy.validateImageUrl(rawImage) == null) {
      setState(() => _error = 'Photo URL must be a valid HTTPS link.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final photoService = PhotoService(widget.api);
    String? uploadedRef;
    try {
      String? effectiveImageUrl = rawImage.isEmpty ? null : rawImage;
      if (_pendingPhoto != null) {
        final uploaded = await photoService.upload(
          widget.shareCode,
          _pendingPhoto!,
          sessionToken: widget.sessionToken,
        );
        uploadedRef = uploaded.storageRef;
        effectiveImageUrl = uploaded.storageRef;
      }

      if (_isEditing) {
        final updated = await widget.api.updatePlace(
          shareCode: widget.shareCode,
          placeId: widget.existingPlace!.id,
          sessionToken: widget.sessionToken,
          boardMode: _mode,
          name: name,
          budgetTier: _budgetTier,
          estCostPhp: estCost,
          tags: _tags,
          imageUrl: effectiveImageUrl,
          mapsUrl: rawMaps,
          sourceUrl: rawSource,
          notes: _notesController.text,
          address: _addressController.text,
          lat: _lat,
          lng: _lng,
        );
        if (!mounted) return;
        Navigator.of(context).pop(PlaceFormResult.saved(place: updated));
      } else {
        final created = await widget.api.createPlace(
          shareCode: widget.shareCode,
          sessionToken: widget.sessionToken,
          boardMode: _mode,
          name: name,
          budgetTier: _budgetTier,
          estCostPhp: estCost,
          tags: _tags,
          imageUrl: effectiveImageUrl,
          mapsUrl: rawMaps,
          sourceUrl: rawSource,
          notes: _notesController.text,
          address: _addressController.text,
          lat: _lat,
          lng: _lng,
          markVisited: _markVisited,
          rating: _markVisited ? _rating : null,
        );
        if (!mounted) return;
        Navigator.of(context).pop(
          PlaceFormResult.saved(
            place: created.place,
            visit: created.visit,
            warning: created.warning,
          ),
        );
      }
    } on UnauthorizedException catch (e) {
      if (uploadedRef != null) {
        await photoService.cleanupOrphan(
          widget.shareCode,
          uploadedRef,
          sessionToken: widget.sessionToken,
        );
      }
      widget.onUnauthorized?.call();
      if (!mounted) return;
      setState(() => _error = e.message);
    } on ApiException catch (e) {
      if (uploadedRef != null) {
        await photoService.cleanupOrphan(
          widget.shareCode,
          uploadedRef,
          sessionToken: widget.sessionToken,
        );
      }
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final existing = widget.existingPlace;
    if (existing == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final deletedId = await widget.api.deletePlace(
        shareCode: widget.shareCode,
        placeId: existing.id,
        sessionToken: widget.sessionToken,
      );
      if (!mounted) return;
      Navigator.of(context).pop(PlaceFormResult.deleted(deletedId));
    } on UnauthorizedException catch (e) {
      widget.onUnauthorized?.call();
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _confirmingDelete = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _confirmingDelete = false;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: GoWhereColors.canvas,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GoWhereRadii.button),
        borderSide: const BorderSide(color: GoWhereColors.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GoWhereRadii.button),
        borderSide: const BorderSide(color: GoWhereColors.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GoWhereRadii.button),
        borderSide: const BorderSide(color: GoWhereColors.primary, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final presets = presetTags[_mode.value] ?? const <String>[];
    final displayTags = <String>{...presets, ..._tags}.toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: GoWhereColors.hairline,
                    borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditing ? 'Edit spot' : 'Add spot',
                      style: textTheme.headlineMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<BoardMode>(
                segments: const [
                  ButtonSegment(
                    value: BoardMode.eat,
                    label: Text('Eat'),
                    icon: Icon(Icons.restaurant_rounded),
                  ),
                  ButtonSegment(
                    value: BoardMode.trip,
                    label: Text('Trip'),
                    icon: Icon(Icons.landscape_rounded),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (selection) =>
                    setState(() => _mode = selection.first),
                style: ButtonStyle(
                  minimumSize:
                      WidgetStateProperty.all(const Size.fromHeight(44)),
                  backgroundColor: WidgetStateProperty.resolveWith((states) =>
                      states.contains(WidgetState.selected)
                          ? GoWhereColors.mist
                          : GoWhereColors.card),
                  foregroundColor: WidgetStateProperty.resolveWith((states) =>
                      states.contains(WidgetState.selected)
                          ? GoWhereColors.primary
                          : GoWhereColors.ink),
                ),
              ),
              const SizedBox(height: 14),
              Text('Name', style: textTheme.titleMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: _decoration('e.g. Mendokoro Ramenba'),
              ),
              const SizedBox(height: 14),
              Text('Budget', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 3.4,
                children: budgetLabels.entries.map((entry) {
                  final selected = _budgetTier == entry.key;
                  return InkWell(
                    onTap: () => setState(() => _budgetTier = entry.key),
                    borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color:
                            selected ? GoWhereColors.mist : GoWhereColors.sand,
                        borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                        border: Border.all(
                          color: selected
                              ? GoWhereColors.primary
                              : GoWhereColors.hairline,
                        ),
                      ),
                      child: Text(
                        entry.value,
                        softWrap: false,
                        style: TextStyle(
                          color: selected
                              ? GoWhereColors.primary
                              : GoWhereColors.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text('Est. cost (PHP/person, optional)',
                  style: textTheme.titleMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _costController,
                keyboardType: TextInputType.number,
                decoration: _decoration('e.g. 450'),
              ),
              const SizedBox(height: 14),
              Text('Tags', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: displayTags.map((tag) {
                  final selected = _tags.contains(tag);
                  return FilterChip(
                    label: Text(tag),
                    selected: selected,
                    onSelected: (_) => _toggleTag(tag),
                    showCheckmark: false,
                    selectedColor: GoWhereColors.mist,
                    side: BorderSide(
                      color: selected
                          ? GoWhereColors.primary
                          : GoWhereColors.hairline,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customTagController,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addCustomTag(),
                      decoration: _decoration('Add custom tag'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(64, 44),
                    ),
                    onPressed: _addCustomTag,
                    child: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Google Maps URL', style: textTheme.titleMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _mapsUrlController,
                keyboardType: TextInputType.url,
                onChanged: _onMapsUrlChanged,
                decoration: _decoration('Paste full Google Maps link'),
              ),
              if (_coordsDetected && _lat != null && _lng != null) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    avatar: const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: GoWhereColors.sage,
                    ),
                    label: Text(
                      'Coordinates detected (${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)})',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
              if (_shortMapsHint) ...[
                const SizedBox(height: 6),
                Text(
                  'Short maps.app.goo.gl links need to be opened in a browser to copy the full URL for automatic coordinates.',
                  style: textTheme.bodySmall?.copyWith(color: GoWhereColors.star),
                ),
              ],
              const SizedBox(height: 14),
              Text('Source URL (optional)', style: textTheme.titleMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _sourceUrlController,
                keyboardType: TextInputType.url,
                decoration: _decoration('https:// TikTok, IG, or article link'),
              ),
              const SizedBox(height: 14),
              Text('Address', style: textTheme.titleMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _addressController,
                decoration: _decoration('Neighborhood or street address'),
              ),
              const SizedBox(height: 14),
              PhotoUploadField(
                controller: _imageUrlController,
                pendingPhoto: _pendingPhoto,
                onPendingPhotoChanged: (photo) =>
                    setState(() => _pendingPhoto = photo),
                enabled: !_saving,
                label: 'Photo',
              ),
              const SizedBox(height: 14),
              Text('Notes', style: textTheme.titleMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: _decoration('Best order, parking tips, vibe...'),
              ),
              if (!_isEditing) ...[
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text("I've been here already"),
                  value: _markVisited,
                  onChanged: (value) => setState(() => _markVisited = value),
                ),
                if (_markVisited)
                  Row(
                    children: [
                      Text('Rating:', style: textTheme.bodyMedium),
                      const SizedBox(width: 8),
                      for (var star = 1; star <= 5; star += 1)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(
                            () => _rating = _rating == star ? null : star,
                          ),
                          icon: Icon(
                            (_rating ?? 0) >= star
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: GoWhereColors.star,
                          ),
                        ),
                    ],
                  ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: GoWhereColors.error,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(_isEditing ? 'Save changes' : 'Add spot'),
              ),
              if (_isEditing) ...[
                const SizedBox(height: 12),
                if (!_confirmingDelete)
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() => _confirmingDelete = true),
                    style: TextButton.styleFrom(
                      foregroundColor: GoWhereColors.error,
                      minimumSize: const Size.fromHeight(44),
                    ),
                    child: const Text('Delete spot'),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _saving
                              ? null
                              : () => setState(() => _confirmingDelete = false),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GoWhereColors.error,
                          ),
                          onPressed: _saving ? null : _delete,
                          child: const Text('Confirm delete'),
                        ),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

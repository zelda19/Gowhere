import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';
import '../utils/external_url_policy.dart';
import '../utils/haversine.dart';

import 'place_card.dart';

const LatLng _defaultCenter = LatLng(14.5995, 120.9842);

class MapTab extends StatefulWidget {
  const MapTab({
    super.key,
    required this.places,
    required this.visitedPlaceIds,
    required this.onOpenSpot,
    this.visitCounts = const {},
    required this.onAddAtPin,
  });

  final List<Place> places;
  final Set<String> visitedPlaceIds;
  final ValueChanged<Place> onOpenSpot;
  final Map<String, int> visitCounts;
  final void Function(double lat, double lng) onAddAtPin;

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> {
  final MapController _mapController = MapController();

  String _filter = 'all';
  String? _selectedPlaceId;
  LatLng? _draftPin;
  LatLng? _userAnchor;
  bool _locating = false;
  bool _showUnpinned = false;

  List<Place> get _pinnedPlaces {
    return widget.places.where((place) {
      if (place.lat == null || place.lng == null) return false;
      final isVisited = widget.visitedPlaceIds.contains(place.id);
      if (_filter == 'visited' && !isVisited) return false;
      if (_filter == 'want' && isVisited) return false;
      return true;
    }).toList();
  }

  List<Place> get _unpinnedPlaces =>
      widget.places.where((p) => p.lat == null || p.lng == null).toList();

  LatLng _initialCenter() {
    final pinned = _pinnedPlaces;
    if (pinned.isNotEmpty) {
      return LatLng(pinned.first.lat!, pinned.first.lng!);
    }
    return _defaultCenter;
  }

  Future<void> _locateMe() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showSnack('Location services are disabled.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showSnack('Location permission denied. Tap the map to pin instead.');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      final anchor = LatLng(position.latitude, position.longitude);
      setState(() {
        _userAnchor = anchor;
        _draftPin = anchor;
        _selectedPlaceId = null;
      });
      _mapController.move(anchor, 14);
    } catch (_) {
      _showSnack('Could not get your location. Tap the map to pin.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _openInMaps(Place place) async {
    final urlString = (place.mapsUrl != null && place.mapsUrl!.isNotEmpty)
        ? place.mapsUrl!
        : 'https://www.google.com/maps/search/?api=1&query=${place.lat},${place.lng}';
    final uri = ExternalUrlPolicy.validateExternalLaunchUrl(urlString);
    if (uri == null) {
      _showSnack('Invalid or unsafe Maps link.');
      return;
    }
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      _showSnack('Could not open Maps link.');
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  double? _distanceKm(Place place) {
    if (_userAnchor == null || place.lat == null || place.lng == null) {
      return null;
    }
    return haversineKm(
      _userAnchor!.latitude,
      _userAnchor!.longitude,
      place.lat!,
      place.lng!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final pinned = _pinnedPlaces;
    final unpinned = _unpinnedPlaces;
    final selected = pinned
        .where((place) => place.id == _selectedPlaceId)
        .firstOrNull;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _initialCenter(),
            initialZoom: pinned.isNotEmpty ? 13 : 11,
            onTap: (_, point) {
              setState(() {
                _selectedPlaceId = null;
                _draftPin = point;
              });
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'app.gowhere.mobile',
            ),
            MarkerLayer(
              markers: [
                for (final place in pinned)
                  if (place.id != selected?.id) _marker(place, selected: false),
                if (selected != null) _marker(selected, selected: true),
                if (_draftPin != null)
                  Marker(
                    point: _draftPin!,
                    width: 42,
                    height: 42,
                    child: const Icon(
                      Icons.add_location_alt_rounded,
                      size: 38,
                      color: GoWhereColors.error,
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          left: 8,
          bottom: 4,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: GoWhereColors.card.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '© OpenStreetMap',
                style: TextStyle(fontSize: 10, color: GoWhereColors.muted),
              ),
            ),
          ),
        ),
        Positioned(
          top: 10,
          left: 16,
          right: 16,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: GoWhereColors.card,
                          borderRadius: BorderRadius.circular(
                            GoWhereRadii.pill,
                          ),
                          border: Border.all(color: GoWhereColors.hairline),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Row(
                            children: [
                              for (final (value, label, dot) in const [
                                ('all', 'All', null),
                                ('visited', 'Visited', GoWhereColors.sage),
                                ('want', 'Want to try', GoWhereColors.primary),
                              ])
                                _FilterPill(
                                  label: label,
                                  dotColor: dot,
                                  selected: _filter == value,
                                  onTap: () => setState(() {
                                    _filter = value;
                                    _selectedPlaceId = null;
                                  }),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    onPressed: _locating ? null : _locateMe,
                    icon: _locating
                        ? const SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.my_location_rounded,
                            size: 15,
                            color: GoWhereColors.primary,
                          ),
                    label: const Text('Near me'),
                  ),
                ],
              ),
              if (unpinned.isNotEmpty) ...[
                const SizedBox(height: 6),
                ActionChip(
                  backgroundColor: GoWhereColors.card,
                  avatar: const Icon(Icons.location_off_outlined, size: 16),
                  label: Text('${unpinned.length} unpinned'),
                  onPressed: () => setState(() {
                    _showUnpinned = !_showUnpinned;
                    _selectedPlaceId = null;
                    _draftPin = null;
                  }),
                ),
              ],
            ],
          ),
        ),
        if (selected != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 92 + MediaQuery.paddingOf(context).bottom,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        SpotThumbnail(place: selected, size: 64),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selected.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium,
                              ),
                              Text(
                                [
                                  budgetLabels[selected.budgetTier] ?? 'Budget',
                                  if (_distanceKm(selected) case final km?)
                                    '${km.toStringAsFixed(1)} km away',
                                ].join(' · '),
                                style: textTheme.bodySmall,
                              ),
                              if (widget.visitCounts[selected.id]
                                  case final count?)
                                Text(
                                  'Visited by $count',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: GoWhereColors.onSageTint,
                                  ),
                                )
                              else
                                Text(
                                  widget.visitedPlaceIds.contains(selected.id)
                                      ? 'Visited'
                                      : 'Want to try',
                                  style: textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close preview',
                          onPressed: () =>
                              setState(() => _selectedPlaceId = null),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => _openInMaps(selected),
                          child: const Text('Maps'),
                        ),
                        TextButton(
                          onPressed: () => widget.onOpenSpot(selected),
                          child: const Text('Details →'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (_draftPin != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 92 + MediaQuery.paddingOf(context).bottom,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_draftPin!.latitude.toStringAsFixed(4)}, ${_draftPin!.longitude.toStringAsFixed(4)}',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                      ),
                      onPressed: () => widget.onAddAtPin(
                        _draftPin!.latitude,
                        _draftPin!.longitude,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add spot here'),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _draftPin = null),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (_showUnpinned && unpinned.isNotEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: 92 + MediaQuery.paddingOf(context).bottom,
            child: Card(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(10),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Unpinned spots (${unpinned.length})',
                            style: textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              setState(() => _showUnpinned = false),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    for (final place in unpinned)
                      ListTile(
                        dense: true,
                        title: Text(place.name),
                        subtitle: Text(
                          budgetLabels[place.budgetTier] ?? 'Budget',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => widget.onOpenSpot(place),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Marker _marker(Place place, {required bool selected}) {
    final visited = widget.visitedPlaceIds.contains(place.id);
    final color = visited ? GoWhereColors.sage : GoWhereColors.primary;
    final icon = place.boardMode == BoardMode.eat
        ? Icons.restaurant_rounded
        : Icons.landscape_rounded;
    return Marker(
      point: LatLng(place.lat!, place.lng!),
      width: selected ? 140 : 44,
      height: 44,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _draftPin = null;
          _showUnpinned = false;
          _selectedPlaceId = place.id;
        }),
        child: Center(
          child: Container(
            width: selected ? null : 34,
            height: selected ? 40 : 34,
            padding: EdgeInsets.symmetric(horizontal: selected ? 10 : 0),
            decoration: BoxDecoration(
              color: selected ? GoWhereColors.card : color,
              borderRadius: BorderRadius.circular(GoWhereRadii.pill),
              border: Border.all(
                color: selected ? color : Colors.white,
                width: 2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: selected ? color : Colors.white, size: 16),
                if (selected) ...[
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      place.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        foregroundColor: selected
            ? GoWhereColors.primaryActive
            : GoWhereColors.ink,
        backgroundColor: selected ? GoWhereColors.mist : Colors.transparent,
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Icon(Icons.circle, size: 7, color: dotColor),
            const SizedBox(width: 4),
          ],
          Text(label),
        ],
      ),
    );
  }
}

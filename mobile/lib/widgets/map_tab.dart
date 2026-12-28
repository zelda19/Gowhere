import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';
import '../utils/haversine.dart';

const LatLng _defaultCenter = LatLng(14.5995, 120.9842);

class MapTab extends StatefulWidget {
  const MapTab({
    super.key,
    required this.places,
    required this.visitedPlaceIds,
    required this.onOpenSpot,
    required this.onAddAtPin,
  });

  final List<Place> places;
  final Set<String> visitedPlaceIds;
  final ValueChanged<Place> onOpenSpot;
  final void Function(double lat, double lng) onAddAtPin;

  @override
  State<MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<MapTab> {
  final MapController _mapController = MapController();

  String _filter = 'all';
  Place? _selectedPlace;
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

  List<Place> get _unpinnedPlaces => widget.places
      .where((p) => p.lat == null || p.lng == null)
      .toList();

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
        _selectedPlace = null;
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
    final uri = Uri.tryParse(urlString);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      _showSnack('Could not open Maps link.');
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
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
    final selected = _selectedPlace != null &&
            pinned.any((p) => p.id == _selectedPlace!.id)
        ? _selectedPlace
        : null;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _initialCenter(),
            initialZoom: pinned.isNotEmpty ? 13 : 11,
            onTap: (_, point) {
              setState(() {
                _selectedPlace = null;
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
                  Marker(
                    point: LatLng(place.lat!, place.lng!),
                    width: 44,
                    height: 44,
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _draftPin = null;
                          _selectedPlace = place;
                        });
                      },
                      child: _SpotPin(
                        visited: widget.visitedPlaceIds.contains(place.id),
                        selected: selected?.id == place.id,
                      ),
                    ),
                  ),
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
                style: TextStyle(
                  fontSize: 10,
                  color: GoWhereColors.muted,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 10,
          left: 12,
          right: 12,
          child: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterPill(
                      label: 'All',
                      selected: _filter == 'all',
                      onTap: () => setState(() {
                        _filter = 'all';
                        _selectedPlace = null;
                      }),
                    ),
                    const SizedBox(width: 6),
                    _FilterPill(
                      label: 'Visited',
                      dotColor: GoWhereColors.sage,
                      selected: _filter == 'visited',
                      onTap: () => setState(() {
                        _filter = 'visited';
                        _selectedPlace = null;
                      }),
                    ),
                    const SizedBox(width: 6),
                    _FilterPill(
                      label: 'Want to try',
                      dotColor: GoWhereColors.primary,
                      selected: _filter == 'want',
                      onTap: () => setState(() {
                        _filter = 'want';
                        _selectedPlace = null;
                      }),
                    ),
                    const SizedBox(width: 6),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: GoWhereColors.card,
                        foregroundColor: GoWhereColors.ink,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: _locating ? null : _locateMe,
                      icon: _locating
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded, size: 16),
                      label: const Text('Near me'),
                    ),
                  ],
                ),
              ),
              if (unpinned.isNotEmpty) ...[
                const SizedBox(height: 6),
                ActionChip(
                  backgroundColor: GoWhereColors.card,
                  avatar: const Icon(Icons.location_off_outlined, size: 16),
                  label: Text('${unpinned.length} unpinned'),
                  onPressed: () =>
                      setState(() => _showUnpinned = !_showUnpinned),
                ),
              ],
            ],
          ),
        ),
        if (selected != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 92 + MediaQuery.paddingOf(context).bottom,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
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
                              const SizedBox(height: 2),
                              Text(
                                [
                                  budgetLabels[selected.budgetTier] ?? 'Budget',
                                  if (_distanceKm(selected) != null)
                                    '${_distanceKm(selected)!.toStringAsFixed(1)} km away',
                                ].join(' · '),
                                style: textTheme.bodySmall?.copyWith(
                                  color: GoWhereColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              setState(() => _selectedPlace = null),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 42),
                            ),
                            onPressed: () => widget.onOpenSpot(selected),
                            child: const Text('Details'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 42),
                            ),
                            onPressed: () => _openInMaps(selected),
                            icon: const Icon(Icons.directions_outlined, size: 18),
                            label: const Text('Maps'),
                          ),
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
            left: 12,
            right: 12,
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
            left: 12,
            right: 12,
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
}

class _SpotPin extends StatelessWidget {
  const _SpotPin({
    required this.visited,
    required this.selected,
  });

  final bool visited;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = visited ? GoWhereColors.sage : GoWhereColors.primary;
    return Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: selected ? 34 : 26,
        height: selected ? 34 : 26,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          visited ? Icons.check_rounded : Icons.place_rounded,
          color: Colors.white,
          size: selected ? 18 : 14,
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
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(label),
        ],
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: GoWhereColors.card,
      selectedColor: GoWhereColors.mist,
    );
  }
}

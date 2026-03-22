import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// Formats distance in meters as "X.X km" or "XXX m".
String _formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}
import 'package:latlong2/latlong.dart';

import '../core/app_config.dart';

import '../auth/network_guard.dart';
import '../ride/ride_api.dart';
import '../ride/ride_map_screen.dart';
import '../ride/set_ride_price_modal.dart';

class PassengerDashboard extends StatefulWidget {
  const PassengerDashboard({super.key});

  @override
  State<PassengerDashboard> createState() => _PassengerDashboardState();
}

class _PassengerDashboardState extends State<PassengerDashboard> {
  int _index = 0;

  void _openRequestRideModal() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _RequestRideSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final pages = <Widget>[
      _HomeTab(colorScheme: colorScheme),
      const _RidesTab(),
      const _AddRidePlaceholderTab(),
      const _ProfileTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Passenger dashboard'),
        actions: [
          TextButton(
            onPressed: () {
              context.go('/home');
            },
            child: const Text('Logout'),
          ),
        ],
      ),
      body: SafeArea(child: pages[_index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) {
          if (value == 2) {
            _openRequestRideModal();
            return;
          }
          setState(() => _index = value);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Rides',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_road_outlined),
            selectedIcon: Icon(Icons.add_road),
            label: 'Add Vehicle',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
      floatingActionButton: _index == 0
          ? FloatingActionButton.extended(
              onPressed: _openRequestRideModal,
              icon: const Icon(Icons.add),
              label: const Text('Request ride'),
            )
          : null,
    );
  }
}

class _RequestRideSheet extends StatefulWidget {
  const _RequestRideSheet();

  @override
  State<_RequestRideSheet> createState() => _RequestRideSheetState();
}

class _RequestRideSheetState extends State<_RequestRideSheet> {
  final _formKey = GlobalKey<FormState>();
  final _pickupController = TextEditingController();
  final _destinationController = TextEditingController();
  bool _submitting = false;
  final _networkGuard = NetworkGuard();

  List<Marker> _markers = [];
  List<LatLng> _polylinePoints = [];
  bool _mapLoading = false;
  final MapController _mapController = MapController();
  static const LatLng _defaultCenter = LatLng(-17.8292, 31.0522);
  static const String _regionBias = ', Harare, Zimbabwe';
  Timer? _geocodeDebounce;
  Timer? _searchDebounce;
  bool _settingFrom = true;
  List<_LocationSuggestion> _fromSuggestions = [];
  bool _fromSearching = false;
  final _fromFocusNode = FocusNode();
  final _fromKey = GlobalKey();

  String _withRegionBias(String address) {
    if (address.isEmpty) return address;
    if (address.contains(',') || address.length > 40) return address;
    return '$address$_regionBias';
  }

  @override
  void initState() {
    super.initState();
    _pickupController.addListener(_onAddressChanged);
    _destinationController.addListener(_onAddressChanged);
    _fromFocusNode.addListener(() {
      if (!_fromFocusNode.hasFocus && mounted) {
        Future.delayed(const Duration(milliseconds: 200), () {
          if (mounted) setState(() => _fromSuggestions = []);
        });
      }
    });
  }

  void _onAddressChanged() {
    _geocodeDebounce?.cancel();
    _geocodeDebounce = Timer(const Duration(milliseconds: 600), _updateMarkers);

    // Trigger From search suggestions
    final query = _pickupController.text.trim();
    _searchDebounce?.cancel();
    if (query.length >= 2) {
      _searchDebounce = Timer(const Duration(milliseconds: 400), () => _searchFromLocations(query));
    } else {
      if (mounted) setState(() => _fromSuggestions = []);
    }
  }

  Future<void> _searchFromLocations(String query) async {
    if (!mounted) return;
    setState(() => _fromSearching = true);
    try {
      final searchAddr = _withRegionBias(query);
      final locs = await locationFromAddress(searchAddr);
      if (!mounted) return;
      if (locs.isEmpty) {
        setState(() {
          _fromSuggestions = [];
          _fromSearching = false;
        });
        return;
      }
      final suggestions = <_LocationSuggestion>[];
      for (var i = 0; i < locs.length && i < 4; i++) {
        final pos = locs[i];
        try {
          final places = await placemarkFromCoordinates(pos.latitude, pos.longitude);
          final p = places.isNotEmpty ? places.first : null;
          final addr = p != null
              ? [p.street, p.locality, p.subAdministrativeArea]
                  .where((x) => x != null && x.toString().isNotEmpty)
                  .join(', ')
              : '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}';
          suggestions.add(_LocationSuggestion(
            address: addr.isEmpty ? '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}' : addr,
            lat: pos.latitude,
            lng: pos.longitude,
          ));
        } catch (_) {
          suggestions.add(_LocationSuggestion(
            address: '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}',
            lat: pos.latitude,
            lng: pos.longitude,
          ));
        }
      }
      if (mounted) setState(() {
        _fromSuggestions = suggestions;
        _fromSearching = false;
      });
    } catch (_) {
      if (mounted) setState(() {
        _fromSuggestions = [];
        _fromSearching = false;
      });
    }
  }

  void _selectFromSuggestion(_LocationSuggestion s) {
    _pickupController.text = s.address;
    setState(() => _fromSuggestions = []);
    _fromFocusNode.unfocus();
    _geocodeDebounce?.cancel();
    _updateMarkers();
  }

  Future<void> _useCurrentLocation() async {
    if (!mounted) return;
    setState(() => _mapLoading = true);
    try {
      // On web, skip location service check (browser handles it)
      if (!kIsWeb) {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          if (mounted) {
            setState(() => _mapLoading = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Location services are disabled. Please enable in Settings.'),
                duration: Duration(seconds: 4),
              ),
            );
          }
          return;
        }
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            setState(() => _mapLoading = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Location permission denied. Click Allow when the browser prompts, or use "Use Harare" below.'),
                duration: Duration(seconds: 5),
              ),
            );
          }
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() => _mapLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                kIsWeb
                    ? 'Location blocked. Click the lock icon in the address bar → Site settings → Location → Allow.'
                    : 'Location permanently denied. Open Settings to allow.',
              ),
              duration: const Duration(seconds: 6),
              action: kIsWeb ? null : SnackBarAction(
                label: 'Settings',
                onPressed: () => Geolocator.openLocationSettings(),
              ),
            ),
          );
        }
        return;
      }

      // Get position: on web use low accuracy (faster) and long timeout
      Position pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: kIsWeb ? LocationAccuracy.lowest : LocationAccuracy.medium,
            timeLimit: Duration(seconds: kIsWeb ? 20 : 10),
          ),
        );
      } catch (e) {
        // Retry without custom settings (some browsers work better with defaults)
        if (kIsWeb) {
          pos = await Geolocator.getCurrentPosition();
        } else {
          rethrow;
        }
      }
      final places = await placemarkFromCoordinates(pos.latitude, pos.longitude);
      String addr = '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}';
      if (places.isNotEmpty) {
        final p = places.first;
        final parts = [p.street, p.locality ?? p.subAdministrativeArea].where((x) => x != null && x.isNotEmpty).toList();
        if (parts.isNotEmpty) addr = parts.join(', ');
      }
      if (mounted) {
        _pickupController.text = addr;
        _geocodeDebounce?.cancel();
        _updateMarkers(); // Keeps _mapLoading until geocode completes
      }
    } catch (e) {
      if (mounted) {
        setState(() => _mapLoading = false);
        final msg = kIsWeb
            ? 'Location unavailable. Use "Use Harare" below or tap the map to set pickup. (Chrome needs localhost or HTTPS.)'
            : 'Could not get location: ${e.toString().replaceFirst('Exception: ', '')}';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Use Harare',
              onPressed: () {
                if (mounted) {
                  _pickupController.text = 'Harare, Zimbabwe';
                  _geocodeDebounce?.cancel();
                  _updateMarkers();
                }
              },
            ),
          ),
        );
      }
    }
  }

  Future<void> _onMapTap(TapPosition pos, LatLng latLng) async {
    if (_mapLoading) return;
    setState(() => _mapLoading = true);
    try {
      final places = await placemarkFromCoordinates(latLng.latitude, latLng.longitude);
      final addr = places.isNotEmpty
          ? '${places.first.street ?? ''}, ${places.first.locality ?? places.first.subAdministrativeArea ?? ''}'.trim()
          : '${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)}';
      final text = addr.isEmpty || addr == ', ' ? '${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)}' : addr;
      if (_settingFrom) {
        _pickupController.text = text;
      } else {
        _destinationController.text = text;
      }
      _geocodeDebounce?.cancel();
      await _updateMarkers();
    } catch (_) {}
    if (mounted) setState(() => _mapLoading = false);
  }

  void _fitMapToMarkers(List<LatLng> points) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      // Single point: zoom in to street level (15 = ~500m view)
      _mapController.move(points.first, 15);
    } else {
      // Multiple points: fit both markers with zoomed-in max
      _mapController.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.all(48),
          maxZoom: 16, // Zoom in closer when showing route
        ),
      );
    }
  }

  Future<void> _updateMarkers() async {
    final from = _pickupController.text.trim();
    final to = _destinationController.text.trim();
    if (from.isEmpty && to.isEmpty) {
      if (mounted) setState(() {
        _markers = [];
        _polylinePoints = [];
      });
      return;
    }
    if (mounted) setState(() => _mapLoading = true);
    try {
      final markers = <Marker>[];
      final points = <LatLng>[];
      if (from.isNotEmpty) {
        final searchAddr = _withRegionBias(from);
        final locs = await locationFromAddress(searchAddr);
        if (locs.isNotEmpty && mounted) {
          final pos = locs.first;
          final pt = LatLng(pos.latitude, pos.longitude);
          points.add(pt);
          markers.add(
            Marker(
              point: pt,
              width: 56,
              height: 72,
              child: _LocationPin(
                label: 'A',
                color: Colors.green,
                isFrom: true,
              ),
            ),
          );
        }
      }
      if (to.isNotEmpty) {
        final searchAddr = _withRegionBias(to);
        final locs = await locationFromAddress(searchAddr);
        if (locs.isNotEmpty && mounted) {
          final pos = locs.first;
          final pt = LatLng(pos.latitude, pos.longitude);
          points.add(pt);
          markers.add(
            Marker(
              point: pt,
              width: 56,
              height: 72,
              child: _LocationPin(
                label: 'B',
                color: Colors.red,
                isFrom: false,
              ),
            ),
          );
        }
      }
      if (mounted) {
        setState(() {
          _markers = markers;
          _polylinePoints = points;
          _mapLoading = false;
        });
        if (points.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _fitMapToMarkers(points);
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _mapLoading = false);
    }
  }

  @override
  void dispose() {
    _geocodeDebounce?.cancel();
    _searchDebounce?.cancel();
    _pickupController.removeListener(_onAddressChanged);
    _destinationController.removeListener(_onAddressChanged);
    _pickupController.dispose();
    _destinationController.dispose();
    _fromFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!await _networkGuard.ensureOnline(context)) return;

    setState(() => _submitting = true);
    try {
      const baseUrl = apiBaseUrl;
      final api = RideApi(baseUrl: baseUrl);
      final result = await api.requestRide(
        from: _pickupController.text.trim(),
        to: _destinationController.text.trim(),
      );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ride request sent')),
      );
      _showSetPriceModal(result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showSetPriceModal(RideRequestResponse result) {
    final distanceMeters = _polylinePoints.length >= 2
        ? Geolocator.distanceBetween(_polylinePoints[0].latitude, _polylinePoints[0].longitude, _polylinePoints[1].latitude, _polylinePoints[1].longitude)
        : null;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SetRidePriceModal(
        rideId: result.id,
        fromLocation: result.fromLocation,
        toLocation: result.toLocation,
        distanceMeters: distanceMeters,
        onConfirm: (price) async {
          final api = RideApi(baseUrl: apiBaseUrl);
          try {
            await api.setRidePrice(rideId: result.id, price: price);
          } catch (_) {
            // Backend may not support it yet; continue with local price
          }
          if (!mounted) return;
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RideMapScreen(
                fromLocation: result.fromLocation,
                toLocation: result.toLocation,
                offeredPrice: price,
                distanceMeters: distanceMeters,
              ),
            ),
          );
        },
      ),
    );
  }

  InputDecoration _pillDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final height = MediaQuery.sizeOf(context).height;
    return SizedBox(
      height: height * 0.85,
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _LocationSearchField(
                              key: _fromKey,
                              controller: _pickupController,
                              focusNode: _fromFocusNode,
                              label: 'From',
                              icon: Icons.trip_origin,
                              suggestions: _fromSuggestions,
                              searching: _fromSearching,
                              onSuggestionSelected: _selectFromSuggestion,
                              validator: (v) =>
                                  v == null || v.trim().isEmpty ? 'Enter pickup' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _destinationController,
                              textInputAction: TextInputAction.done,
                              decoration: _pillDecoration(
                                label: 'To',
                                icon: Icons.place,
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Enter destination';
                                }
                                return null;
                              },
                              onFieldSubmitted: (_) => _submit(),
                            ),
                          ),
                        ],
                      ),
                      if (_polylinePoints.length >= 2) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.straighten, size: 18, color: Theme.of(context).colorScheme.primary),
                            const SizedBox(width: 8),
                            Text(
                              'Distance: ${_formatDistance(Geolocator.distanceBetween(_polylinePoints[0].latitude, _polylinePoints[0].longitude, _polylinePoints[1].latitude, _polylinePoints[1].longitude))}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: _useCurrentLocation,
                            icon: const Icon(Icons.my_location, size: 18),
                            label: const Text('My location'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              minimumSize: Size.zero,
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () {
                              _pickupController.text = 'Harare, Zimbabwe';
                              _geocodeDebounce?.cancel();
                              _updateMarkers();
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              minimumSize: Size.zero,
                            ),
                            child: const Text('Use Harare'),
                          ),
                          Text('Tap map to set:', style: Theme.of(context).textTheme.bodySmall),
                          ChoiceChip(
                            label: const Text('A (From)'),
                            selected: _settingFrom,
                            onSelected: (_) => setState(() => _settingFrom = true),
                            selectedColor: Colors.green.withOpacity(0.3),
                          ),
                          ChoiceChip(
                            label: const Text('B (To)'),
                            selected: !_settingFrom,
                            onSelected: (_) => setState(() => _settingFrom = false),
                            selectedColor: Colors.red.withOpacity(0.3),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ClipRect(
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _defaultCenter,
                          initialZoom: 12,
                          onTap: _onMapTap,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.all,
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'Zimdrive',
                          ),
                          if (_polylinePoints.length >= 2)
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: _polylinePoints,
                                  color: Colors.blue,
                                  strokeWidth: 4,
                                ),
                              ],
                            ),
                          MarkerLayer(markers: _markers),
                        ],
                      ),
                      if (_mapLoading)
                        Container(
                          color: Colors.black12,
                          child: const Center(
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: Text(_submitting ? 'Requesting...' : 'Request ride'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          color: colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ready to go?',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Request a ride and get offers from drivers.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                      ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: const [
            Expanded(
              child: _InfoCard(
                title: 'Saved places',
                value: '0',
                icon: Icons.place_outlined,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _InfoCard(
                title: 'Completed rides',
                value: '0',
                icon: Icons.done_all,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const _SectionTitle(title: 'Quick actions'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Set pickup (coming soon)')),
            );
          },
          icon: const Icon(Icons.my_location_outlined),
          label: const Text('Set pickup location'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Set destination (coming soon)')),
            );
          },
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Set destination'),
        ),
      ],
    );
  }
}

class _AddRidePlaceholderTab extends StatelessWidget {
  const _AddRidePlaceholderTab();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

class _RidesTab extends StatelessWidget {
  const _RidesTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        _SectionTitle(title: 'Ride history'),
        SizedBox(height: 8),
        Text('No rides yet. Your ride history will appear here.'),
      ],
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        _SectionTitle(title: 'Profile'),
        SizedBox(height: 8),
        Text('Passenger profile details will appear here.'),
      ],
    );
  }
}

/// inDrive-style location pin with pointed shape and A/B label.
class _LocationSuggestion {
  _LocationSuggestion({
    required this.address,
    required this.lat,
    required this.lng,
  });
  final String address;
  final double lat;
  final double lng;
}

class _LocationSearchField extends StatelessWidget {
  const _LocationSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.icon,
    required this.suggestions,
    required this.searching,
  required this.onSuggestionSelected,
  required this.validator,
});

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final IconData icon;
  final List<_LocationSuggestion> suggestions;
  final bool searching;
  final ValueChanged<_LocationSuggestion> onSuggestionSelected;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
            controller: controller,
            focusNode: focusNode,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: label,
              prefixIcon: Icon(icon),
              filled: true,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              suffixIcon: searching
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : null,
            ),
            validator: validator,
          ),
        if (suggestions.isNotEmpty)
          Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: suggestions.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final s = suggestions[i];
                  return ListTile(
                    dense: true,
                    leading: Icon(Icons.place, size: 20, color: Colors.grey[600]),
                    title: Text(
                      s.address,
                      style: const TextStyle(fontSize: 13),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => onSuggestionSelected(s),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class _LocationPin extends StatelessWidget {
  const _LocationPin({
    required this.label,
    required this.color,
    required this.isFrom,
  });

  final String label;
  final Color color;
  final bool isFrom;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        CustomPaint(
          size: const Size(20, 12),
          painter: _PinTailPainter(color: color),
        ),
      ],
    );
  }
}

class _PinTailPainter extends CustomPainter {
  _PinTailPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = ui.Path()
      ..moveTo(size.width * 0.5, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, paint);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withOpacity(0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: colorScheme.surfaceVariant.withOpacity(0.4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.labelLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}


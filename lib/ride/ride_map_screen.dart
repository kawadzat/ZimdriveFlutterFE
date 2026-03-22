import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Formats distance in meters as "X.X km" or "XXX m".
String _formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}

class RideMapScreen extends StatefulWidget {
  const RideMapScreen({
    super.key,
    required this.fromLocation,
    required this.toLocation,
    this.offeredPrice,
    this.distanceMeters,
  });

  final String fromLocation;
  final String toLocation;
  final num? offeredPrice;
  final double? distanceMeters;

  @override
  State<RideMapScreen> createState() => _RideMapScreenState();
}

class _RideMapScreenState extends State<RideMapScreen> {
  final Completer<GoogleMapController> _mapController = Completer();
  Set<Marker> _markers = {};
  bool _loading = true;
  String? _error;
  double? _computedDistanceMeters;
  static const LatLng _harareCenter = LatLng(-17.8292, 31.0522);

  @override
  void initState() {
    super.initState();
    _loadMarkers();
  }

  Future<void> _loadMarkers() async {
    try {
      final fromLocations = await locationFromAddress(widget.fromLocation);
      final toLocations = await locationFromAddress(widget.toLocation);

      if (!mounted) return;

      final markers = <Marker>{};
      double? distanceMeters = widget.distanceMeters;
      Location? fromPos;
      Location? toPos;

      if (fromLocations.isNotEmpty) {
        fromPos = fromLocations.first;
        markers.add(
          Marker(
            markerId: const MarkerId('from'),
            position: LatLng(fromPos.latitude, fromPos.longitude),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
            infoWindow: InfoWindow(title: 'From', snippet: widget.fromLocation),
          ),
        );
      }

      if (toLocations.isNotEmpty) {
        toPos = toLocations.first;
        markers.add(
          Marker(
            markerId: const MarkerId('to'),
            position: LatLng(toPos.latitude, toPos.longitude),
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
            infoWindow: InfoWindow(title: 'To', snippet: widget.toLocation),
          ),
        );
      }

      if (markers.isEmpty) {
        _addFallbackMarkers(markers);
      }

      if (distanceMeters == null && fromPos != null && toPos != null) {
        distanceMeters = Geolocator.distanceBetween(
          fromPos.latitude, fromPos.longitude,
          toPos.latitude, toPos.longitude,
        );
      }

      setState(() {
        _markers = markers;
        _computedDistanceMeters = distanceMeters;
        _loading = false;
      });

      if (markers.isNotEmpty && _mapController.isCompleted) {
        final controller = await _mapController.future;
        final bounds = _computeBounds(markers);
        if (bounds != null) {
          controller.animateCamera(
            CameraUpdate.newLatLngBounds(bounds, 80),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final fallbackMarkers = <Marker>{};
        _addFallbackMarkers(fallbackMarkers);
        setState(() {
          _error = e.toString();
          _loading = false;
          _markers = fallbackMarkers;
        });
      }
    }
  }

  void _addFallbackMarkers(Set<Marker> markers) {
    markers.add(
      Marker(
        markerId: const MarkerId('from'),
        position: _harareCenter,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: InfoWindow(title: 'From', snippet: widget.fromLocation),
      ),
    );
    markers.add(
      Marker(
        markerId: const MarkerId('to'),
        position: LatLng(
          _harareCenter.latitude + 0.02,
          _harareCenter.longitude + 0.02,
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: InfoWindow(title: 'To', snippet: widget.toLocation),
      ),
    );
  }

  LatLngBounds? _computeBounds(Set<Marker> markers) {
    if (markers.isEmpty) return null;
    double minLat = 90, maxLat = -90, minLng = 180, maxLng = -180;
    for (final m in markers) {
      minLat = m.position.latitude < minLat ? m.position.latitude : minLat;
      maxLat = m.position.latitude > maxLat ? m.position.latitude : maxLat;
      minLng = m.position.longitude < minLng ? m.position.longitude : minLng;
      maxLng = m.position.longitude > maxLng ? m.position.longitude : maxLng;
    }
    return LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ride requested'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: const CameraPosition(
              target: _harareCenter,
              zoom: 12,
            ),
            markers: _markers,
            onMapCreated: (controller) {
              _mapController.complete(controller);
              if (_markers.isNotEmpty) {
                final bounds = _computeBounds(_markers);
                if (bounds != null) {
                  controller.animateCamera(
                    CameraUpdate.newLatLngBounds(bounds, 80),
                  );
                }
              }
            },
            myLocationButtonEnabled: true,
            zoomControlsEnabled: true,
          ),
          if (_loading)
            Container(
              color: Colors.black26,
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
          if (_error != null)
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Material(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber, color: Theme.of(context).colorScheme.onErrorContainer),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Could not geocode addresses. Showing approximate locations.',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onErrorContainer,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _LocationRow(
                      icon: Icons.trip_origin,
                      color: Colors.green,
                      label: 'From',
                      value: widget.fromLocation,
                    ),
                    const SizedBox(height: 8),
                    _LocationRow(
                      icon: Icons.place,
                      color: Colors.red,
                      label: 'To',
                      value: widget.toLocation,
                    ),
                    if (_computedDistanceMeters != null) ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.straighten, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 12),
                          Text(
                            'Distance: ${_formatDistance(_computedDistanceMeters!)}',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ],
                      ),
                    ],
                    if (widget.offeredPrice != null) ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.payments, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 12),
                          Text(
                            'Your offer: \$${widget.offeredPrice!.toStringAsFixed(2)} USD',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.grey[600],
                    ),
              ),
              Text(value, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}

import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:free_map/free_map.dart';
import 'package:geolocator/geolocator.dart';

class HotelLocation {
  final String name;
  final double latitude;
  final double longitude;
  final num pricePerNight;

  const HotelLocation({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.pricePerNight,
  });
}

class MapPage extends StatefulWidget {
  final FirebaseFirestore? firestore;

  const MapPage({super.key, this.firestore});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  static const LatLng _fcsitCenter = LatLng(1.4648, 110.4267);
  final MapController _mapController = MapController();

  List<HotelLocation> _hotels = [];
  LatLng? _userLocation;
  String? _statusMessage;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _loadHotels();
  }

  Future<void> _loadHotels() async {
    try {
      final db = widget.firestore ?? FirebaseFirestore.instance;
      final snapshot = await db.collection('hotels').get();
      final loaded = snapshot.docs.map((doc) {
        final data = doc.data();
        return HotelLocation(
          name: (data['name'] ?? 'Hotel') as String,
          latitude: (data['latitude'] as num).toDouble(),
          longitude: (data['longitude'] as num).toDouble(),
          pricePerNight: (data['pricePerNight'] ?? 0) as num,
        );
      }).toList();

      if (mounted && loaded.isNotEmpty) {
        setState(() => _hotels = loaded);
      }
    } catch (_) {
      // Fallback sample hotels if offline or in unit tests
      if (mounted) {
        setState(() {
          _hotels = const [
            HotelLocation(
              name: 'Samarahan Grand Hotel',
              latitude: 1.4685,
              longitude: 110.4290,
              pricePerNight: 180,
            ),
            HotelLocation(
              name: 'UNIMAS Riverside Inn',
              latitude: 1.4612,
              longitude: 110.4225,
              pricePerNight: 135,
            ),
          ];
        });
      }
    }
  }

  double _distanceKm(LatLng a, LatLng b) {
    const r = 6371.0;
    final dLat = (b.latitude - a.latitude) * pi / 180;
    final dLon = (b.longitude - a.longitude) * pi / 180;
    final lat1 = a.latitude * pi / 180;
    final lat2 = b.latitude * pi / 180;
    final h =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);
    return 2 * r * asin(sqrt(h));
  }

  Future<void> _locateMe() async {
    setState(() {
      _locating = true;
      _statusMessage = null;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _statusMessage = 'Location services are disabled.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _statusMessage = 'Location permission denied. Enable location access in Settings to find the nearest hotel.';
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      final current = LatLng(pos.latitude, pos.longitude);
      _mapController.move(current, 15.0);

      String nearestText =
          'Location found (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}).';
      if (_hotels.isNotEmpty) {
        HotelLocation nearest = _hotels.first;
        double minDist = _distanceKm(
          current,
          LatLng(nearest.latitude, nearest.longitude),
        );
        for (final h in _hotels.skip(1)) {
          final d = _distanceKm(current, LatLng(h.latitude, h.longitude));
          if (d < minDist) {
            minDist = d;
            nearest = h;
          }
        }
        nearestText =
            'Nearest hotel: ${nearest.name} (${minDist.toStringAsFixed(2)} km away)';
      }

      if (mounted) {
        setState(() {
          _userLocation = current;
          _statusMessage = nearestText;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _statusMessage = 'Unable to get location: $e');
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mapTilerKey = dotenv.env['MAPTILER_KEY'] ?? '';
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby Hotels Map'),
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
        actions: [
          IconButton(
            tooltip: 'Center on FCSIT',
            icon: const Icon(Icons.school),
            onPressed: () => _mapController.move(_fcsitCenter, 15.0),
          ),
          IconButton(
            tooltip: 'Locate me',
            icon: const Icon(Icons.my_location),
            onPressed: _locating ? null : _locateMe,
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: const MapOptions(
              initialCenter: _fcsitCenter,
              initialZoom: 15.0,
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://api.maptiler.com/maps/openstreetmap/{z}/{x}/{y}.jpg?key=$mapTilerKey',
                userAgentPackageName: 'com.example.hotel_reservation_app',
              ),
              MarkerLayer(
                markers: [
                  // FCSIT marker
                  Marker(
                    point: _fcsitCenter,
                    width: 110,
                    height: 60,
                    child: const Column(
                      children: [
                        Icon(Icons.school, color: Colors.indigo, size: 30),
                        Text(
                          'FCSIT',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                            backgroundColor: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Firestore Hotel markers
                  ..._hotels.map(
                    (hotel) => Marker(
                      point: LatLng(hotel.latitude, hotel.longitude),
                      width: 130,
                      height: 65,
                      child: Tooltip(
                        message: '${hotel.name} (RM ${hotel.pricePerNight})',
                        child: Column(
                          children: [
                            const Icon(
                              Icons.hotel,
                              color: Colors.red,
                              size: 30,
                            ),
                            Text(
                              hotel.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 10,
                                backgroundColor: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // User marker
                  if (_userLocation != null)
                    Marker(
                      point: _userLocation!,
                      width: 80,
                      height: 55,
                      child: const Column(
                        children: [
                          Icon(
                            Icons.person_pin_circle,
                            color: Colors.teal,
                            size: 32,
                          ),
                          Text(
                            'You',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              backgroundColor: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (_statusMessage != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 20,
              child: Card(
                elevation: 3,
                color: colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: 'Locate me',
        onPressed: _locating ? null : _locateMe,
        icon: const Icon(Icons.my_location),
        label: Text(_locating ? 'Locating...' : 'Locate me'),
      ),
    );
  }
}

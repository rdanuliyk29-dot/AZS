import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'stations.dart';

// Публічні тайли OSM лише для розробки
const _tileUrl = String.fromEnvironment('TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
const _prague = LatLng(50.0755, 14.4378);

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _map = MapController();
  Timer? _debounce;
  Fuel _fuel = Fuel.natural95;
  List<Station> _stations = [];
  bool _loading = false;
  int _request = 0; // відкидаємо застарілі відповіді

  @override
  void dispose() {
    _debounce?.cancel();
    _map.dispose();
    super.dispose();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _load);
  }

  Future<void> _load() async {
    final request = ++_request;
    final camera = _map.camera;
    final radius = const Distance()
        .as(LengthUnit.Meter, camera.center, camera.visibleBounds.northEast)
        .round()
        .clamp(1000, 50000);
    setState(() => _loading = true);
    try {
      final result = await fetchStations(camera.center, _fuel, radius);
      if (!mounted || request != _request) return;
      setState(() => _stations = result);
    } catch (e) {
      debugPrint('stations_nearby: $e');
      if (mounted && request == _request) {
        _snack('Не вдалося завантажити АЗС');
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return _snack('Увімкніть геолокацію');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return _snack('Немає доступу до геолокації');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10)),
      );
      if (!mounted) return;
      _map.move(LatLng(pos.latitude, pos.longitude), 13);
      _schedule();
    } catch (e) {
      debugPrint('geolocator: $e');
      _snack('Не вдалося визначити місце');
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  void _selectFuel(Fuel fuel) {
    setState(() {
      _fuel = fuel;
      _stations = []; // не показувати ціни іншого пального
    });
    _load();
  }

  void _showStation(Station s) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: ListTile(
          title: Text(s.title),
          subtitle: Text('${_fuel.label} · ${s.ageText}'),
          trailing: Text(s.price == null
              ? '—'
              : '${s.price!.toStringAsFixed(2)} ${_fuel.unit}'),
        ),
      ),
    );
  }

  Marker _marker(Station s) => Marker(
        key: ValueKey(s.id),
        point: s.point,
        width: 64,
        height: 32,
        child: GestureDetector(
          onTap: () => _showStation(s),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: s.freshness,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              s.price?.toStringAsFixed(2) ?? '?',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _prague,
              initialZoom: 12,
              minZoom: 7,
              maxZoom: 18,
              onMapReady: () {
                _load();
                _locate();
              },
              onPositionChanged: (_, __) => _schedule(),
            ),
            children: [
              TileLayer(
                urlTemplate: _tileUrl,
                userAgentPackageName: 'cz.example.fuel_cz',
              ),
              MarkerClusterLayerWidget(
                options: MarkerClusterLayerOptions(
                  markers: _stations.map(_marker).toList(),
                  maxClusterRadius: 50,
                  disableClusteringAtZoom: 13,
                  size: const Size(40, 40),
                  builder: (_, markers) =>
                      CircleAvatar(child: Text('${markers.length}')),
                ),
              ),
              const SimpleAttributionWidget(
                source: Text('OpenStreetMap contributors'),
              ),
            ],
          ),
          SafeArea(
            child: Column(
              children: [
                if (_loading) const LinearProgressIndicator(),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      for (final f in Fuel.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(f.label),
                            selected: f == _fuel,
                            onSelected: (_) => _selectFuel(f),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: FloatingActionButton(
          onPressed: _locate,
          child: const Icon(Icons.my_location),
        ),
      ),
    );
  }
}

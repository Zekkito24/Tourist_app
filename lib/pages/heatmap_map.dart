import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_heatmap/flutter_map_heatmap.dart';
import 'package:latlong2/latlong.dart';
import 'package:rxdart/rxdart.dart';
import '../services/pocketbase_service.dart';

class HeatmapMapPage extends StatefulWidget {
  const HeatmapMapPage({super.key});
  @override
  State<HeatmapMapPage> createState() => _HeatmapMapPageState();
}

class _HeatmapMapPageState extends State<HeatmapMapPage> {
  final MapController _mapController = MapController();

  StreamSubscription<List<SensorReading>>? _pointsSub;
  StreamSubscription<int>? _laitlumSub;

  List<WeightedLatLng> _points = const [];
  int? _laitlumVisitors;
  bool _showHeatmap = false;

  static const Map<String, LatLng> _emphasizedPlaces = {
    'Shillong City': LatLng(25.5747, 91.8937),
    'Laitlum': LatLng(25.44885, 91.90896),
    'Sohra': LatLng(25.2841, 91.7308),
    'Dawki': LatLng(25.2010, 92.0250),
    'Guwahati City': LatLng(26.1445, 91.7362),
    'Nongpoh': LatLng(25.9024, 91.8783),
    'Umsning': LatLng(25.7478, 91.8889),
    'Umiam Lake': LatLng(25.6500, 91.8889),
    'Mawphlang': LatLng(25.4646, 91.7305),
  };

  static const Map<String, double> _labelFontSizes = {
    'Shillong City': 30,
    'Laitlum': 28,
    'Sohra': 28,
    'Dawki': 28,
    'Guwahati City': 30,
    'Nongpoh': 24,
    'Umsning': 24,
    'Umiam Lake': 26,
    'Mawphlang': 24,
  };

  final List<Marker> _labelMarkers = [];

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _listenPoints();
    _listenLaitlumVisitors();
    _buildLabelMarkers();
  }

  @override
  void dispose() {
    _pointsSub?.cancel();
    _laitlumSub?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _listenPoints() {
    _pointsSub =
        PocketBaseService.instance.heatmapStream('LAITLUM').listen((readings) {
      final pts = readings
          .where((r) => r.hasGeo)
          .map((r) => WeightedLatLng(LatLng(r.lat!, r.lng!), r.weight ?? 1.0))
          .toList();
      setState(() => _points = pts);
    });
  }

  void _listenLaitlumVisitors() {
    _laitlumSub = PocketBaseService.instance
        .countStream('LAITLUM')
        .debounceTime(const Duration(milliseconds: 250))
        .listen((count) {
      if (count != _laitlumVisitors) {
        setState(() => _laitlumVisitors = count);
        _buildLabelMarkers();
      }
    });
  }

  void _buildLabelMarkers() {
    final markers = <Marker>[];
    for (final entry in _emphasizedPlaces.entries) {
      final name = entry.key;
      final fontSize = _labelFontSizes[name] ?? 36;
      markers.add(
        Marker(
          point: entry.value,
          width: (name.length * (fontSize * 0.6)).clamp(120, 420).toDouble(),
          height: fontSize + 18,
          rotate: false,
          child: Center(
            child: Text(
              name,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
                shadows: const [
                  Shadow(color: Colors.white, blurRadius: 6),
                  Shadow(color: Colors.white, blurRadius: 6),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.visible,
            ),
          ),
        ),
      );
    }
    setState(() {
      _labelMarkers
        ..clear()
        ..addAll(markers);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      floatingActionButton: FloatingActionButton.small(
        onPressed: () => setState(() => _showHeatmap = !_showHeatmap),
        child: Icon(_showHeatmap ? Icons.blur_off : Icons.blur_on),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(25.5747, 91.8937),
              initialZoom: 9.8,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.tourist_app',
              ),
              MarkerLayer(markers: _labelMarkers),
              if (_showHeatmap && _points.isNotEmpty)
                HeatMapLayer(
                  heatMapDataSource: InMemoryHeatMapDataSource(data: _points),
                  heatMapOptions:
                      HeatMapOptions(minOpacity: 0.15, radius: 25.0),
                ),
            ],
          ),
          Positioned(
            top: 12,
            left: 12,
            child: SafeArea(
              child: GestureDetector(
                onTap: () {
                  if (Navigator.of(context).canPop())
                    Navigator.of(context).pop();
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.70),
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(10),
                  child: const Icon(Icons.arrow_back,
                      color: Colors.white, size: 24),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

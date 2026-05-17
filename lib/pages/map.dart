import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:rxdart/rxdart.dart';
import '../services/pocketbase_service.dart';
import 'route_api_v1.dart';

enum _Metric { people, vehicles }

class MapPage extends StatefulWidget {
  const MapPage({super.key});
  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  Set<Polyline> _polylines = {};
  bool _showTrafficRoute = false;
  final Completer<GoogleMapController> _controller = Completer();
  String? _mapStyle;

  static const Map<String, LatLng> _places = {
    'LAITLUM': LatLng(25.44885, 91.90896),
    'SOHRA': LatLng(25.2841, 91.7308),
    'DAWKI': LatLng(25.2010, 92.0250),
  };

  static const Map<String, LatLng> _labelPlaces = {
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
    'Shillong City': 40,
    'Laitlum': 38,
    'Sohra': 38,
    'Dawki': 38,
    'Guwahati City': 40,
    'Nongpoh': 34,
    'Umsning': 34,
    'Umiam Lake': 36,
    'Mawphlang': 34,
  };

  final Map<String, int> _counts = {
    for (final k in ['LAITLUM', 'SOHRA', 'DAWKI']) k: 0
  };
  final List<StreamSubscription<int>> _subs = [];
  Set<Marker> _markers = {};
  final Set<Marker> _labelMarkers = {};
  _Metric _metric = _Metric.people;

  static const CameraPosition _initialCamera = CameraPosition(
    target: LatLng(25.5747, 91.8937),
    zoom: 10.5,
  );

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _loadStyle();
    _listenCounts();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _listenCounts() {
    for (final place in _places.keys) {
      final sub = PocketBaseService.instance
          .countStream(place)
          .debounceTime(const Duration(milliseconds: 250))
          .listen((count) {
        _counts[place] = count;
        _rebuildMarkers();
      });
      _subs.add(sub);
    }
  }

  Future<void> _fetchAndDrawRoute() async {
    final apiKey = dotenv.env['MAPS_API_KEY'] ?? '';
    if (apiKey.isEmpty) {
      debugPrint('[MapPage] MAPS_API_KEY not set');
      return;
    }
    const originLat = 25.571640748292545;
    const originLng = 91.87114536797505;

    final newPolylines = <Polyline>{};
    final steps = await fetchRouteStepsWithTraffic(
      apiKey: apiKey,
      originLat: originLat,
      originLng: originLng,
      destLat: 25.44885,
      destLng: 91.90896,
      waypoints: [],
    );
    int seg = 0;
    for (final step in steps) {
      final polyline = step['polyline'] as String?;
      if (polyline == null) continue;
      newPolylines.add(
        Polyline(
          polylineId: PolylineId('laitlum_seg_${seg++}'),
          color: const Color(0xFF22B573),
          width: 6,
          points: _decodePolyline(polyline),
        ),
      );
    }

    if (!mounted) return;
    setState(() => _polylines = newPolylines);
  }

  List<LatLng> _decodePolyline(String encoded) {
    final poly = <LatLng>[];
    int index = 0, lat = 0, lng = 0;
    while (index < encoded.length) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lat += ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lng += ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      poly.add(LatLng(lat / 1E5, lng / 1E5));
    }
    return poly;
  }

  Future<void> _loadStyle() async {
    try {
      final s = await rootBundle.loadString('assets/maps_styles.json');
      if (!mounted) return;
      setState(() => _mapStyle = s);
    } catch (_) {}
  }

  Color _colorForValue(int v) {
    if (v <= 0) return Colors.green;
    if (v < 20) return const Color(0xFF1E88E5);
    if (v < 50) return const Color(0xFF00ACC1);
    return const Color(0xFF2E7D32);
  }

  Future<BitmapDescriptor> _buildCircleBadge({
    required String label,
    required Color color,
    double diameter = 100,
    Color textColor = Colors.white,
    double fontSize = 34,
    FontWeight fontWeight = FontWeight.bold,
  }) async {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final r = diameter / 2;
    final c = Offset(r, r);

    canvas.drawCircle(c, r, Paint()..color = color);
    canvas.drawCircle(
      c,
      r - 3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.white.withValues(alpha: 0.2),
    );

    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
            color: textColor, fontSize: fontSize, fontWeight: fontWeight),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: diameter);
    tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - tp.height / 2));

    final img =
        await rec.endRecording().toImage(diameter.toInt(), diameter.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List());
  }

  Future<BitmapDescriptor> _createTextIcon(String text,
      {double fontSize = 26}) async {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: Colors.black87,
          shadows: const [
            Shadow(color: Colors.white, blurRadius: 6),
            Shadow(color: Colors.white, blurRadius: 6),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    const pad = 6.0;
    final w = (painter.width + pad * 2).ceil();
    final h = (painter.height + pad * 2).ceil();

    final rec = ui.PictureRecorder();
    painter.paint(
      Canvas(rec, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble())),
      Offset((w - painter.width) / 2, (h - painter.height) / 2),
    );

    final img = await rec.endRecording().toImage(w, h);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List());
  }

  Future<void> _rebuildMarkers() async {
    final markers = <Marker>{};

    for (final entry in _places.entries) {
      final code = entry.key;
      final pos = entry.value;
      final total = _counts[code] ?? 0;

      final label = total >= 100 ? '100+' : (total <= 0 ? '0' : '$total');
      final icon = await _buildCircleBadge(
        label: label,
        color: _colorForValue(total),
      );

      markers.add(Marker(
        markerId: MarkerId('place_$code'),
        position: pos,
        icon: icon,
        anchor: const Offset(0.5, 0.5),
        zIndexInt: 100,
        onTap: () async {
          final c = await _controller.future;
          try {
            final z = await c.getZoomLevel();
            await c.animateCamera(CameraUpdate.newLatLngZoom(pos, z + 2));
          } catch (_) {}
        },
      ));

      final name = _displayName(code);
      final labelPos = _labelOffset(code, pos);
      final textIcon =
          await _createTextIcon(name, fontSize: _labelFontSizes[name] ?? 36);

      markers.add(Marker(
        markerId: MarkerId('label_$code'),
        position: labelPos,
        icon: textIcon,
        anchor: const Offset(0.5, 1.0),
        flat: true,
        zIndexInt: 1000,
      ));
    }

    if (!mounted) return;
    setState(() => _markers = markers);
  }

  Future<void> _buildLabelMarkers() async {
    final markers = <Marker>{};
    for (final entry in _labelPlaces.entries) {
      final name = entry.key;
      if (['Laitlum', 'Sohra', 'Dawki'].contains(name)) continue;
      final icon =
          await _createTextIcon(name, fontSize: _labelFontSizes[name] ?? 36);
      markers.add(Marker(
        markerId: MarkerId('label_$name'),
        position: entry.value,
        icon: icon,
        anchor: const Offset(0.5, 0.5),
        flat: true,
        zIndexInt: 1000,
      ));
    }
    if (!mounted) return;
    setState(() {
      _labelMarkers
        ..clear()
        ..addAll(markers);
    });
  }

  String _displayName(String code) {
    const m = {'LAITLUM': 'Laitlum', 'SOHRA': 'Sohra', 'DAWKI': 'Dawki'};
    return m[code] ?? code;
  }

  LatLng _labelOffset(String code, LatLng pos) {
    switch (code) {
      case 'LAITLUM':
        return LatLng(pos.latitude - 0.015, pos.longitude + 0.045);
      case 'SOHRA':
      case 'DAWKI':
        return LatLng(pos.latitude + 0.035, pos.longitude);
      default:
        return LatLng(pos.latitude + 0.035, pos.longitude + 0.005);
    }
  }

  Future<void> _handleVehicleTap() async {
    if (_metric != _Metric.vehicles) {
      setState(() {
        _metric = _Metric.vehicles;
        _showTrafficRoute = true;
      });
      await _fetchAndDrawRoute();
    } else {
      setState(() {
        _showTrafficRoute = false;
        _polylines = {};
      });
    }
    await _rebuildMarkers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: _initialCamera,
            mapType: MapType.normal,
            trafficEnabled: true,
            markers: {..._markers, ..._labelMarkers},
            polylines: _showTrafficRoute ? _polylines : {},
            style: _mapStyle,
            onMapCreated: (c) async {
              if (!_controller.isCompleted) _controller.complete(c);
              _rebuildMarkers();
              await _buildLabelMarkers();
            },
            onCameraIdle: _rebuildMarkers,
          ),
          Positioned(
            top: 12,
            right: 12,
            child: SafeArea(
              child: Row(
                children: [
                  _MetricButton(
                    icon: Icons.people_alt,
                    active: _metric == _Metric.people,
                    onTap: () {
                      if (_metric != _Metric.people) {
                        setState(() {
                          _metric = _Metric.people;
                          _showTrafficRoute = false;
                          _polylines = {};
                        });
                        _rebuildMarkers();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  _MetricButton(
                    icon: Icons.directions_car,
                    active: _metric == _Metric.vehicles,
                    onTap: _handleVehicleTap,
                  ),
                ],
              ),
            ),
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

class _MetricButton extends StatelessWidget {
  const _MetricButton(
      {required this.icon, required this.active, required this.onTap});
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: active
                ? Colors.grey.shade300
                : Colors.black.withValues(alpha: 0.7),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(10),
          child: Icon(
            icon,
            color: active ? Colors.black87 : Colors.white,
            size: 22,
          ),
        ),
      );
}

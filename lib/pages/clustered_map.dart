import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:rxdart/rxdart.dart';
import '../services/pocketbase_service.dart';

class ClusteredMarkersMapPage extends StatefulWidget {
  const ClusteredMarkersMapPage({super.key});
  @override
  State<ClusteredMarkersMapPage> createState() =>
      _ClusteredMarkersMapPageState();
}

class PlaceItem {
  PlaceItem({required this.name, required this.position, required this.count});
  final String name;
  final LatLng position;
  final int count;
}

class _ClusteredMarkersMapPageState extends State<ClusteredMarkersMapPage> {
  final Completer<GoogleMapController> _controller = Completer();
  String? _mapStyle;

  static const Map<String, LatLng> _places = {
    'LAITLUM': LatLng(25.44885, 91.90896),
    'SOHRA': LatLng(25.2841, 91.7308),
    'DAWKI': LatLng(25.2010, 92.0250),
  };

  final Map<String, int> _counts = {
    for (final k in ['LAITLUM', 'SOHRA', 'DAWKI']) k: 0
  };
  final List<StreamSubscription<int>> _subs = [];
  Set<Marker> _markers = {};

  static const CameraPosition _initialCamera = CameraPosition(
    target: LatLng(25.5747, 91.8937),
    zoom: 9.8,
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

  Future<void> _loadStyle() async {
    try {
      final s = await rootBundle.loadString('assets/maps_styles.json');
      if (!mounted) return;
      setState(() => _mapStyle = s);
    } catch (_) {}
  }

  List<PlaceItem> _buildItems() => _places.entries
      .map((e) =>
          PlaceItem(name: e.key, position: e.value, count: _counts[e.key] ?? 0))
      .toList();

  Color _colorForValue(int v) {
    if (v <= 0) return Colors.green;
    if (v < 20) return const Color(0xFF1E88E5);
    if (v < 50) return const Color(0xFF00ACC1);
    return const Color(0xFF2E7D32);
  }

  Future<BitmapDescriptor> _buildCircleBadge({
    required String label,
    required Color color,
    double diameter = 70,
    Color textColor = Colors.white,
    double fontSize = 22,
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

  Future<void> _rebuildMarkers() async {
    if (!_controller.isCompleted) return;
    final ctrl = await _controller.future;
    final items = _buildItems();
    if (items.isEmpty) return;

    final screenPoints = <PlaceItem, ScreenCoordinate>{};
    for (final it in items) {
      try {
        screenPoints[it] = await ctrl.getScreenCoordinate(it.position);
      } catch (_) {}
    }

    const threshold = 143;
    final clusters = <List<PlaceItem>>[];
    for (final it in items) {
      final p = screenPoints[it];
      if (p == null) continue;
      bool added = false;
      for (final group in clusters) {
        final pr = screenPoints[group.first];
        if (pr == null) continue;
        final dx = p.x - pr.x;
        final dy = p.y - pr.y;
        if (dx * dx + dy * dy <= threshold * threshold) {
          group.add(it);
          added = true;
          break;
        }
      }
      if (!added) clusters.add([it]);
    }

    final markers = <Marker>{};
    int cid = 0;
    for (final group in clusters) {
      final total = group.fold(0, (s, it) => s + it.count);
      final isCluster = group.length > 1;
      final label = isCluster
          ? (total >= 100 ? '100+' : '$total+')
          : (total <= 0 ? '0' : '$total');

      final icon = await _buildCircleBadge(
        label: label,
        color: _colorForValue(total),
        diameter: isCluster ? 120 : 100,
        fontSize: isCluster ? 38 : 34,
      );

      final lat =
          group.map((e) => e.position.latitude).reduce((a, b) => a + b) /
              group.length;
      final lng =
          group.map((e) => e.position.longitude).reduce((a, b) => a + b) /
              group.length;
      final pos = LatLng(lat, lng);

      markers.add(Marker(
        markerId: MarkerId(
            isCluster ? 'cluster_${cid++}' : 'place_${group.first.name}'),
        position: pos,
        icon: icon,
        anchor: const Offset(0.5, 0.5),
        onTap: () async {
          if (isCluster) {
            final z = await ctrl.getZoomLevel();
            await ctrl.animateCamera(CameraUpdate.newLatLngZoom(pos, z + 2));
          }
        },
      ));
    }

    if (!mounted) return;
    setState(() => _markers = markers);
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
            trafficEnabled: false,
            markers: _markers,
            style: _mapStyle,
            onMapCreated: (c) async {
              if (!_controller.isCompleted) _controller.complete(c);
              _rebuildMarkers();
            },
            onCameraIdle: _rebuildMarkers,
            padding: EdgeInsets.zero,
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

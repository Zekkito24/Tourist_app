import 'dart:async';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:pocketbase/pocketbase.dart';

const String kCollection = 'sensor_readings';
const int kHeatmapLimit = 2000;

class SensorReading {
  const SensorReading({
    required this.place,
    required this.peopleCount,
    required this.timestamp,
    this.lat,
    this.lng,
    this.weight,
  });

  final String place;
  final int peopleCount;
  final double? lat;
  final double? lng;
  final double? weight;
  final DateTime timestamp;

  factory SensorReading.fromRecord(RecordModel record) {
    final latValue = record.data['lat'];
    final lngValue = record.data['lng'];
    final weightValue = record.data['weight'];

    return SensorReading(
      place: record.getStringValue('place').toUpperCase(),
      peopleCount: record.getIntValue('people_count_total'),
      lat: latValue is num ? latValue.toDouble() : null,
      lng: lngValue is num ? lngValue.toDouble() : null,
      weight: weightValue is num ? weightValue.toDouble() : null,
      timestamp: DateTime.tryParse(record.getStringValue('timestamp')) ??
          DateTime.now(),
    );
  }

  bool get hasGeo => lat != null && lng != null;
}

class PocketBaseService {
  PocketBaseService._()
      : _enabled = _hasBaseUrl(),
        _pb = PocketBase(_readBaseUrl());

  static final PocketBaseService instance = PocketBaseService._();

  final bool _enabled;
  final PocketBase _pb;

  static bool _hasBaseUrl() {
    final url = dotenv.env['POCKETBASE_URL'];
    return url != null && url.isNotEmpty;
  }

  static String _readBaseUrl() {
    final url = dotenv.env['POCKETBASE_URL'];
    if (url == null || url.isEmpty) {
      return 'http://127.0.0.1:8090';
    }
    return url;
  }

  Stream<int> countStream(String place) {
    if (!_enabled) {
      return const Stream<int>.empty();
    }
    final ctrl = StreamController<int>.broadcast();

    _fetchLatestCount(place).then((count) {
      if (!ctrl.isClosed) ctrl.add(count);
    });

    UnsubscribeFunc? unsub;
    _pb.collection(kCollection).subscribe(
      '*',
      (event) {
        final record = event.record;
        if (record == null) return;
        final reading = SensorReading.fromRecord(record);
        if (reading.place == place && !ctrl.isClosed) {
          ctrl.add(reading.peopleCount);
        }
      },
      filter: 'place = "$place"',
    ).then((fn) => unsub = fn);

    ctrl.onCancel = () {
      unsub?.call();
      ctrl.close();
    };

    return ctrl.stream;
  }

  Stream<String> weatherStream(String place) {
    if (!_enabled) {
      return const Stream<String>.empty();
    }
    assert(
      RegExp(r'^[A-Z0-9_]+$').hasMatch(place),
      'place must be uppercase alphanumeric: $place',
    );

    final ctrl = StreamController<String>.broadcast();

    _fetchLatestWeather(place).then((weather) {
      if (!ctrl.isClosed) ctrl.add(weather);
    });

    UnsubscribeFunc? unsub;
    _pb.collection(kCollection).subscribe(
      '*',
      (event) {
        final record = event.record;
        if (record == null) return;
        final recordPlace = record.getStringValue('place').toUpperCase();
        if (recordPlace != place || ctrl.isClosed) return;
        final rawWeather = record.getStringValue('weather');
        ctrl.add(_normaliseWeather(rawWeather));
      },
      filter: 'place = "$place"',
    ).then((fn) => unsub = fn);

    ctrl.onCancel = () {
      unsub?.call();
      ctrl.close();
    };

    return ctrl.stream;
  }

  Stream<List<SensorReading>> heatmapStream(String place) {
    if (!_enabled) {
      return Stream<List<SensorReading>>.value(const <SensorReading>[]);
    }
    final ctrl = StreamController<List<SensorReading>>.broadcast();
    final cache = <SensorReading>[];

    _fetchHeatmapPoints(place).then((points) {
      cache
        ..clear()
        ..addAll(points);
      if (!ctrl.isClosed) ctrl.add(List.unmodifiable(cache));
    });

    UnsubscribeFunc? unsub;
    _pb.collection(kCollection).subscribe(
      '*',
      (event) {
        final record = event.record;
        if (record == null || ctrl.isClosed) return;
        final reading = SensorReading.fromRecord(record);
        if (reading.place != place || !reading.hasGeo) return;

        cache.insert(0, reading);
        if (cache.length > kHeatmapLimit) cache.removeLast();

        ctrl.add(List.unmodifiable(cache));
      },
      filter: 'place = "$place"',
    ).then((fn) => unsub = fn);

    ctrl.onCancel = () {
      unsub?.call();
      ctrl.close();
    };

    return ctrl.stream;
  }

  Future<int> _fetchLatestCount(String place) async {
    if (!_enabled) return 0;
    try {
      final res = await _pb.collection(kCollection).getList(
            page: 1,
            perPage: 1,
            filter: 'place = "$place"',
            sort: '-timestamp',
          );
      if (res.items.isEmpty) return 0;
      return SensorReading.fromRecord(res.items.first).peopleCount;
    } catch (_) {
      return 0;
    }
  }

  Future<String> _fetchLatestWeather(String place) async {
    if (!_enabled) return 'sunny';
    try {
      final res = await _pb.collection(kCollection).getList(
            page: 1,
            perPage: 1,
            filter: 'place = "$place"',
            sort: '-timestamp',
          );
      if (res.items.isEmpty) return 'sunny';
      final raw = res.items.first.getStringValue('weather');
      return _normaliseWeather(raw);
    } catch (_) {
      return 'sunny';
    }
  }

  static String _normaliseWeather(String raw) {
    final v = raw.toLowerCase().trim();
    const known = {
      'sunny',
      'rainy',
      'drizzle',
      'thunderstorm',
      'night',
      'windy'
    };
    return known.contains(v) ? v : 'sunny';
  }

  Future<List<SensorReading>> _fetchHeatmapPoints(String place) async {
    if (!_enabled) return [];
    try {
      final res = await _pb.collection(kCollection).getList(
            page: 1,
            perPage: kHeatmapLimit,
            filter: 'place = "$place" && lat != null && lng != null',
            sort: '-timestamp',
          );
      return res.items.map(SensorReading.fromRecord).toList();
    } catch (_) {
      return [];
    }
  }
}

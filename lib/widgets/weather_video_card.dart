import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:shimmer/shimmer.dart';
import 'package:video_player/video_player.dart';

class WeatherVideoCard extends StatefulWidget {
  const WeatherVideoCard({
    super.key,
    required this.name,
    required this.display,
    required this.videos,
    required this.weatherStream,
    required this.countStream,
    this.demoCycle = false,
    this.onTap,
  });

  final String name;
  final String display;
  final Map<String, String> videos;
  final Stream<String> weatherStream;
  final Stream<int> countStream;
  final bool demoCycle;
  final VoidCallback? onTap;

  @override
  State<WeatherVideoCard> createState() => _WeatherVideoCardState();
}

class _WeatherVideoCardState extends State<WeatherVideoCard> {
  static const _rainyGroup = {'rainy', 'drizzle', 'thunderstorm'};
  static const _sunnyGroup = {'sunny', 'night', 'windy'};
  static const _demoWeathers = [
    'sunny',
    'rainy',
    'drizzle',
    'thunderstorm',
    'windy',
    'night',
  ];

  VideoPlayerController? _current;
  bool _currentReady = false;

  String _weather = 'sunny';
  bool _transitioning = false;
  String? _pendingTarget;

  StreamSubscription<String>? _weatherSub;
  StreamSubscription<int>? _countSub;
  late final Stream<int> _countStream;

  Timer? _transitionTimer;
  Timer? _demoTimer;
  Timer? _demoStartTimer;
  int _demoCycleIndex = 0;
  bool _hasWeatherData = false;

  final bool _safeMode = true;

  @override
  void initState() {
    super.initState();

    _countStream = widget.countStream.asBroadcastStream();
    _weatherSub = widget.weatherStream.listen(_onWeatherChange);
    _countSub = _countStream.listen((_) {});

    if (widget.demoCycle) {
      _scheduleDemoCycleStart();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _switchLoop(_weather);
    });
  }

  @override
  void dispose() {
    _weatherSub?.cancel();
    _countSub?.cancel();
    _transitionTimer?.cancel();
    _demoTimer?.cancel();
    _demoStartTimer?.cancel();
    _current?.removeListener(_onVideoEndCheck);
    _current?.dispose();
    super.dispose();
  }

  void _scheduleDemoCycleStart() {
    _demoStartTimer?.cancel();
    _demoStartTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      if (!_hasWeatherData) {
        _startDemoCycle();
      }
    });
  }

  void _startDemoCycle() {
    _demoTimer?.cancel();
    _demoTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      _demoCycleIndex = (_demoCycleIndex + 1) % _demoWeathers.length;
      _onWeatherChange(_demoWeathers[_demoCycleIndex], fromDemo: true);
    });
  }

  void _stopDemoCycle() {
    _demoTimer?.cancel();
    _demoTimer = null;
    _demoStartTimer?.cancel();
    _demoStartTimer = null;
  }

  String _normaliseWeather(String raw) {
    final v = raw.toLowerCase().trim();
    if (_rainyGroup.contains(v) || _sunnyGroup.contains(v)) return v;
    return 'sunny';
  }

  bool _isRainy(String weather) => _rainyGroup.contains(weather);

  String _loopAssetFor(String weather) {
    return _isRainy(weather)
        ? widget.videos['rainy']!
        : widget.videos['sunny']!;
  }

  String _transitionAssetFor(String targetWeather) {
    return _isRainy(targetWeather)
        ? widget.videos['trans_s_r']!
        : widget.videos['trans_r_s']!;
  }

  Future<VideoPlayerController> _createController(String asset,
      {required bool loop}) async {
    final c = VideoPlayerController.asset(
      asset,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    )
      ..setLooping(loop)
      ..setVolume(0);
    await c.initialize();
    if (loop) {
      await c.seekTo(Duration.zero);
    }
    return c;
  }

  Future<void> _swapSafe(String asset, {required bool loop}) async {
    final old = _current;
    try {
      final c = await _createController(asset, loop: loop);
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _current = c;
        _currentReady = true;
      });
      await c.play();
    } catch (_) {
      if (mounted) setState(() => _currentReady = false);
      return;
    }

    try {
      await old?.pause();
      old?.removeListener(_onVideoEndCheck);
      await old?.dispose();
    } catch (_) {}
  }

  Future<void> _setController(String asset, {required bool loop}) async {
    if (_safeMode) {
      await _swapSafe(asset, loop: loop);
      return;
    }
    await _swapSafe(asset, loop: loop);
  }

  Future<void> _switchLoop(String weather) async {
    _transitioning = false;
    _pendingTarget = null;
    _weather = weather;
    if (mounted) setState(() {});
    final asset = _loopAssetFor(weather);
    await _setController(asset, loop: true);
  }

  Future<void> _playTransition(String transitionAsset,
      {required String targetWeather}) async {
    _transitioning = true;
    _pendingTarget = targetWeather;
    _transitionTimer?.cancel();

    await _setController(transitionAsset, loop: false);
    _current?.addListener(_onVideoEndCheck);

    final dur = _current?.value.duration;
    final switchAfter = (dur == null || dur == Duration.zero)
        ? const Duration(seconds: 2)
        : dur + const Duration(milliseconds: 300);

    _transitionTimer = Timer(switchAfter, () {
      if (!mounted) return;
      if (_transitioning) {
        _completeSwitchTo(_pendingTarget ?? _weather);
      }
    });
  }

  void _onVideoEndCheck() {
    final c = _current;
    if (c == null) return;
    final v = c.value;
    if (!v.isInitialized || v.duration == Duration.zero) return;

    const epsilon = Duration(milliseconds: 250);
    if (v.position >= v.duration - epsilon) {
      c.removeListener(_onVideoEndCheck);
      if (_transitioning) {
        _completeSwitchTo(_pendingTarget ?? _weather);
      }
    }
  }

  void _completeSwitchTo(String targetWeather) {
    _transitionTimer?.cancel();
    _transitioning = false;
    _pendingTarget = null;
    _switchLoop(targetWeather);
  }

  void _onWeatherChange(String raw, {bool fromDemo = false}) {
    final next = _normaliseWeather(raw);
    if (next == _weather) return;

    if (!fromDemo) {
      _hasWeatherData = true;
      _stopDemoCycle();
    }

    if (_transitioning) {
      _pendingTarget = next;
      return;
    }

    final fromRainy = _isRainy(_weather);
    final toRainy = _isRainy(next);

    if (fromRainy != toRainy) {
      final transition = _transitionAssetFor(next);
      _playTransition(transition, targetWeather: next);
      return;
    }

    _switchLoop(next);
  }

  String _lottieForWeather(String weather) {
    return _isRainy(weather)
        ? 'animations/ThunderStorm.json'
        : 'animations/Sunny.json';
  }

  @override
  Widget build(BuildContext context) {
    final showTempPlaceholder = !_hasWeatherData;
    return GestureDetector(
      onTap: widget.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_currentReady && _current != null)
                VideoPlayer(_current!)
              else
                Container(color: Colors.black),
              if (!_currentReady)
                const Center(
                  child:
                      Icon(Icons.videocam_off, color: Colors.white30, size: 36),
                ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.55),
                      ],
                      stops: const [0.6, 1.0],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.display,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    StreamBuilder<int>(
                      stream: _countStream,
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return _buildLoadingLines();
                        }
                        return _buildCountBadge(snapshot.data!);
                      },
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (showTempPlaceholder) ...[
                        const Text(
                          '--°C',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Lottie.asset(
                        _lottieForWeather(_weather),
                        width: 28,
                        height: 28,
                        fit: BoxFit.contain,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCountBadge(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        '$count visitors',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildLoadingLines() {
    return Shimmer.fromColors(
      baseColor: const Color(0xFF2C2C2C),
      highlightColor: const Color(0xFF3A3A3A),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 110,
            height: 10,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: 70,
            height: 10,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ],
      ),
    );
  }
}

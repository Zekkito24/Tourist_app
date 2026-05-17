import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:rxdart/rxdart.dart';
import 'package:tourist_app/pages/oak_detail.dart';
import 'package:tourist_app/pages/laitlum_detail.dart';
import 'package:tourist_app/pages/map.dart';
import 'package:tourist_app/pages/clustered_map.dart';
import 'package:tourist_app/pages/heatmap_map.dart';
import '../services/pocketbase_service.dart';
import '../widgets/weather_video_card.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late ScrollController _scrollController;
  bool _isScrolled = false;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final List<String> _categories = [
    'All',
    'Waterfalls',
    'Canyons',
    'Lakes',
    'Treks'
  ];
  int _selectedCategoryIndex = 0;

  final List<Map<String, dynamic>> _destinations = [
    {
      'name': 'LAITKOR',
      'display': 'The Oak',
      'image': 'images/oak.jpg',
      'category': 'Treks',
      'carSensorId': 'raspberrypi',
      'videos': {
        'sunny': 'assets/videos/laitkor/laitkor_sunny.mp4',
        'rainy': 'assets/videos/laitkor/laitkor_rainy.mp4',
        'trans_s_r': 'assets/videos/laitkor/suntorain_trans.mp4',
        'trans_r_s': 'assets/videos/laitkor/raintosun_trans.mp4',
      }
    },
    {
      'name': 'LAITLUM',
      'display': 'Laitlum',
      'image': 'images/laitlum.jpg',
      'category': 'Canyons',
      'carSensorId': 'laitlum_sensor',
      'videos': {
        'sunny': 'assets/videos/laitlum/laitlum_sunny.mp4',
        'rainy': 'assets/videos/laitlum/laitlum_rainy.mp4',
        'trans_s_r': 'assets/videos/laitlum/suntorain_trans.mp4',
        'trans_r_s': 'assets/videos/laitlum/raintosun_trans.mp4',
      }
    },
  ];

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(() {
      if (_scrollController.offset > 250 && !_isScrolled) {
        setState(() => _isScrolled = true);
      } else if (_scrollController.offset <= 250 && _isScrolled) {
        setState(() => _isScrolled = false);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _filtered() {
    final q = _searchQuery.toLowerCase();
    final cat = _categories[_selectedCategoryIndex];
    return _destinations.where((d) {
      final mQ = q.isEmpty ||
          (d['name'] as String).toLowerCase().contains(q) ||
          (d['display'] as String).toLowerCase().contains(q);
      final mCat = cat == 'All' || d['category'] == cat;
      return mQ && mCat;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered();
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      body: CustomScrollView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 320.0,
            floating: false,
            pinned: true,
            backgroundColor: const Color(0xFF0D0D0D),
            stretch: true,
            centerTitle: true,
            title: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              opacity: _isScrolled ? 1.0 : 0.0,
              child: Text(
                'MegTourism',
                style: GoogleFonts.playfairDisplay(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset('images/home2.jpg', fit: BoxFit.cover),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: const [
                          Colors.black12,
                          Colors.black45,
                          Color(0xFF0D0D0D),
                        ],
                        stops: const [0.0, 0.6, 1.0],
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0.0, 0.1),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'MegTourism',
                          style: GoogleFonts.playfairDisplay(
                            color: Colors.white,
                            fontSize: 45,
                            fontWeight: FontWeight.bold,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                blurRadius: 15,
                                offset: const Offset(0, 4),
                              )
                            ],
                          ),
                        ),
                        Text(
                          'ABODE OF CLOUDS',
                          style: GoogleFonts.lato(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 3.5,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.8),
                                blurRadius: 5,
                                offset: const Offset(0, 2),
                              )
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            leading: Padding(
              padding: const EdgeInsets.only(left: 16.0),
              child: _buildGlassIconButton(
                  Icons.map, () => _openMapSelector(context)),
            ),
            actions: [
              _buildGlassIconButton(
                Icons.person,
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const _ProfilePlaceholderPage()),
                ),
              ),
              const SizedBox(width: 16),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _searchBar(),
                  const SizedBox(height: 16),
                  _categoryPills(),
                  const SizedBox(height: 8),
                  Text('Popular Destinations',
                      style: GoogleFonts.lato(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      )),
                ],
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (c, i) {
                final d = filtered[i];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: WeatherVideoCard(
                    name: d['name'],
                    display: d['display'],
                    videos: Map<String, String>.from(d['videos']),
                    weatherStream: PocketBaseService.instance
                        .weatherStream(d['name'])
                        .debounceTime(const Duration(milliseconds: 500)),
                    countStream: PocketBaseService.instance
                        .countStream(d['name'])
                        .debounceTime(const Duration(milliseconds: 250)),
                    demoCycle: d['name'] == 'LAITLUM',
                    onTap: () {
                      if (d['name'] == 'LAITKOR') {
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const OakDetailPage()));
                      } else {
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const LaitlumDetailPage()));
                      }
                    },
                  ),
                );
              },
              childCount: filtered.length,
            ),
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 60)),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: const Color(0xFF262626).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Colors.white),
        onChanged: (v) => setState(() => _searchQuery = v),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search, color: Colors.white54),
          border: InputBorder.none,
          hintText: 'Search destination...',
          hintStyle: GoogleFonts.lato(color: Colors.white38),
          contentPadding: const EdgeInsets.only(top: 14),
        ),
      ),
    );
  }

  Widget _categoryPills() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(_categories.length, (i) {
          final selected = i == _selectedCategoryIndex;
          return GestureDetector(
            onTap: () => setState(() => _selectedCategoryIndex = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: selected ? Colors.white : const Color(0xFF2C2C2C),
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: selected ? Colors.white : Colors.white24),
              ),
              child: Text(
                _categories[i],
                style: GoogleFonts.lato(
                  color: selected ? Colors.black : Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildGlassIconButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black26,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ),
    );
  }

  void _openMapSelector(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.map, color: Colors.white),
              title: const Text('Standard Map',
                  style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const MapPage())),
            ),
            ListTile(
              leading: const Icon(Icons.scatter_plot, color: Colors.white),
              title: const Text('Clustered Map',
                  style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const ClusteredMarkersMapPage())),
            ),
            ListTile(
              leading: const Icon(Icons.blur_on, color: Colors.white),
              title:
                  const Text('Heatmap', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const HeatmapMapPage())),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _ProfilePlaceholderPage extends StatelessWidget {
  const _ProfilePlaceholderPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: const Center(
        child: Text('Profile coming soon',
            style: TextStyle(color: Colors.white70)),
      ),
    );
  }
}

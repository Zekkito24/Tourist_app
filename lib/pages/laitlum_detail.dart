import 'package:flutter/material.dart';
import 'package:rxdart/rxdart.dart';

import '../services/pocketbase_service.dart';
import '../widgets/weather_video_card.dart';

class LaitlumDetailPage extends StatelessWidget {
  const LaitlumDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Laitlum'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          WeatherVideoCard(
            name: 'LAITLUM',
            display: 'Laitlum',
            videos: const {
              'sunny': 'assets/videos/laitlum/laitlum_sunny.mp4',
              'rainy': 'assets/videos/laitlum/laitlum_rainy.mp4',
              'trans_s_r': 'assets/videos/laitlum/suntorain_trans.mp4',
              'trans_r_s': 'assets/videos/laitlum/raintosun_trans.mp4',
            },
            weatherStream: PocketBaseService.instance
                .weatherStream('LAITLUM')
                .debounceTime(const Duration(milliseconds: 500)),
            countStream: PocketBaseService.instance
                .countStream('LAITLUM')
                .debounceTime(const Duration(milliseconds: 250)),
            demoCycle: true,
          ),
          const SizedBox(height: 16),
          const Text(
            'Laitlum details coming soon',
            style: TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

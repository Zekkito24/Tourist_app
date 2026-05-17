import 'package:flutter/material.dart';
import 'package:rxdart/rxdart.dart';

import '../services/pocketbase_service.dart';
import '../widgets/weather_video_card.dart';

class OakDetailPage extends StatelessWidget {
  const OakDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('The Oak'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          WeatherVideoCard(
            name: 'LAITKOR',
            display: 'The Oak',
            videos: const {
              'sunny': 'assets/videos/laitkor/laitkor_sunny.mp4',
              'rainy': 'assets/videos/laitkor/laitkor_rainy.mp4',
              'trans_s_r': 'assets/videos/laitkor/suntorain_trans.mp4',
              'trans_r_s': 'assets/videos/laitkor/raintosun_trans.mp4',
            },
            weatherStream: PocketBaseService.instance
                .weatherStream('LAITKOR')
                .debounceTime(const Duration(milliseconds: 500)),
            countStream: PocketBaseService.instance
                .countStream('LAITKOR')
                .debounceTime(const Duration(milliseconds: 250)),
          ),
          const SizedBox(height: 16),
          const Text(
            'Oak details coming soon',
            style: TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

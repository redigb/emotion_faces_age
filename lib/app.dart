import 'package:emotion_faces_age/core/services.dart';
import 'package:flutter/material.dart';
import 'widgets/bottom_nav.dart';
import 'pages/realtime_page.dart';
import 'pages/gallery_page.dart';
import 'pages/history_page.dart';

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  int _index = 1; // por defecto Tiempo real
  bool _ready = false;

  final services = Services(); // ✅ misma instancia global

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await services.init();
    setState(() => _ready = true);
  }

  @override
  void dispose() {
    services.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      GalleryPage(services: services),
      RealtimePage(services: services),
      const HistoryPage(),
    ];

    return Scaffold(
      backgroundColor: Colors.black,
      body: _ready
          ? pages[_index]
          : const Center(
              child: CircularProgressIndicator(color: Colors.cyanAccent),
            ),
      bottomNavigationBar: BottomNav(
        index: _index,
        onChanged: (i) => setState(() => _index = i),
      ),
    );
  }
}

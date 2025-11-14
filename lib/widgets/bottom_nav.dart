import 'package:flutter/material.dart';

class BottomNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;
  const BottomNav({super.key, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: index,
      onDestinationSelected: onChanged,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.image_outlined),
          label: 'Galería',
        ),
        NavigationDestination(
          icon: Icon(Icons.camera_alt_outlined),
          label: 'Tiempo real',
        ),
        NavigationDestination(icon: Icon(Icons.history), label: 'Historial'),
      ],
    );
  }
}

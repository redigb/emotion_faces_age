import 'dart:io';
import 'package:emotion_faces_age/widgets/face_analysis.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/database/history_dao.dart';
import '../core/models/face_result.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final dao = HistoryDao();
  late Future<List<FaceResult>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = dao.all();
    });
  }

  Future<void> _clearHistory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A141D),
        title: const Text(
          "¿Borrar historial?",
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          "Esta acción eliminará todos los registros guardados.",
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            child: const Text("Cancelar"),
            onPressed: () => Navigator.pop(context, false),
          ),
          TextButton(
            child: const Text(
              "Borrar todo",
              style: TextStyle(color: Colors.redAccent),
            ),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await dao.clear();
      _load();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Historial eliminado"),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _deleteSingle(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A141D),
        title: const Text(
          "¿Eliminar registro?",
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          "Se eliminará solo este elemento.",
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            child: const Text("Cancelar"),
            onPressed: () => Navigator.pop(context, false),
          ),
          TextButton(
            child: const Text(
              "Eliminar",
              style: TextStyle(color: Colors.redAccent),
            ),
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await dao.deleteById(id);
      _load();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Registro eliminado"),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0B10),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "Historial de Análisis",
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
            onPressed: _clearHistory,
          ),
        ],
      ),

      // 🔄 REFRESH automático
      body: RefreshIndicator(
        backgroundColor: const Color(0xFF1A141D),
        color: const Color(0xFF00E6CC),

        onRefresh: () async => _load(),

        child: FutureBuilder<List<FaceResult>>(
          future: _future,
          builder: (c, s) {
            if (!s.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFF00E6CC)),
              );
            }

            final items = s.data!;
            if (items.isEmpty) {
              return const Center(
                child: Text(
                  'No hay registros guardados',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FaceAnalysis(
                        imagePath: items[i].imagePath,
                        age: int.tryParse(items[i].edad) ?? 0,
                        gender: items[i].genero,
                        trait: items[i].ethnicity,
                        emotion: items[i].emocion,
                        saveEnabled: false,
                      ),
                    ),
                  );
                },
                child: _historyCard(items[i]),
              ),
            );
          },
        ),
      ),
    );
  }

  // TARJETA ESTILO PREMIUM
  Widget _historyCard(FaceResult r) {
    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1A141D),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.45),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              // 📸 FOTO
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: Image.file(
                  File(r.imagePath),
                  height: 170,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),

              // 🧪 DATOS
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRow(Icons.cake, "Edad", r.edad),
                    const SizedBox(height: 6),
                    _infoRow(Icons.person, "Género", r.genero),
                    const SizedBox(height: 6),
                    _infoRow(
                      Icons.face_retouching_natural,
                      "Rasgo",
                      r.ethnicity,
                    ),
                    const SizedBox(height: 6),
                    _infoRow(Icons.mood, "Emoción", r.emocion),
                    const SizedBox(height: 12),
                    Text(
                      DateFormat('dd MMM yyyy – HH:mm').format(r.createdAt),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // BOTÓN ELIMINAR
        Positioned(
          right: 8,
          top: 8,
          child: GestureDetector(
            onTap: () => _deleteSingle(r.id!),
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.delete,
                color: Colors.redAccent,
                size: 22,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoRow(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF00E6CC), size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            "$title: $value",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

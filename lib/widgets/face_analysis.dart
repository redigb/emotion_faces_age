import 'dart:io';
import 'package:flutter/material.dart';

import '../core/database/history_dao.dart';
import '../core/models/face_result.dart';

class FaceAnalysis extends StatefulWidget {
  final String imagePath;
  final int age;
  final String gender;
  final String trait;
  final String emotion;
  final bool saveEnabled;

  const FaceAnalysis({
    super.key,
    required this.imagePath,
    required this.age,
    required this.gender,
    required this.trait,
    required this.emotion,
    this.saveEnabled = true,
  });

  @override
  State<FaceAnalysis> createState() => _FaceAnalysisState();
}

class _FaceAnalysisState extends State<FaceAnalysis> {
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    if (widget.saveEnabled) {
      _saveToHistory();
    }
  }

  Future<void> _saveToHistory() async {
    try {
      final now = DateTime.now();

      final entry = FaceResult(
        imagePath: widget.imagePath,
        edad: widget.age.toString(),
        genero: widget.gender,
        ethnicity: widget.trait,
        emocion: widget.emotion,
        createdAt: now, // ← String correcto
      );

      await HistoryDao().insert(entry);

      if (mounted) {
        setState(() => _saved = true);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Guardado en historial"),
            backgroundColor: Color(0xFF00E6CC),
          ),
        );
      }
    } catch (e) {
      debugPrint("❌ Error guardando historial: $e");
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
          "Resultados del Análisis",
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _imageCard(),
            const SizedBox(height: 26),

            const Text(
              "Detalles del Rostro",
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 22),

            _rowCards(),
            const SizedBox(height: 16),
            _rowCards2(),

            const SizedBox(height: 40),
            if (_saved)
              Center(
                child: Text(
                  "✓ Guardado correctamente",
                  style: TextStyle(
                    color: Colors.greenAccent.shade400,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // IMAGEN
  // -------------------------------------------------------------

  Widget _imageCard() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 25,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Image.file(
          File(widget.imagePath),
          height: 280,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // TARJETAS
  // -------------------------------------------------------------

  Widget _rowCards() {
    return Row(
      children: [
        Expanded(
          child: _glassCard(
            icon: Icons.cake,
            title: "Edad",
            value: widget.age.toString(),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _glassCard(
            icon: Icons.person,
            title: "Género",
            value: widget.gender,
          ),
        ),
      ],
    );
  }

  Widget _rowCards2() {
    return Row(
      children: [
        Expanded(
          child: _glassCard(
            icon: Icons.face_retouching_natural,
            title: "Rasgo facial",
            value: widget.trait,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _glassCard(
            icon: Icons.mood,
            title: "Emoción",
            value: widget.emotion,
          ),
        ),
      ],
    );
  }

  Widget _glassCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withValues(alpha: 0.06),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF00E6CC), size: 28),
          const SizedBox(height: 14),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

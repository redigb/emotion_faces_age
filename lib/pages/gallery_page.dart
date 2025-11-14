import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';

import '../core/ml/face_detector_service.dart';
import '../core/ml/classifier_service.dart';
import '../core/database/history_dao.dart';
import '../core/models/face_result.dart';

class GalleryPage extends StatefulWidget {
  final dynamic services;
  const GalleryPage({super.key, required this.services});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  File? _imageFile;

  String age = "---";
  String gender = "---";
  String ethnicity = "---";
  String emotion = "---";

  Map<String, dynamic>? _lastResult;
  bool _loading = false;

  final picker = ImagePicker();

  ClassifierService get classifier => widget.services.classifier;
  FaceDetectorService get detectorSvc => widget.services.faceDetector;

  // ===========================================================
  // PICK IMAGE
  // ===========================================================
  Future<void> _pickImage() async {
    final XFile? file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );

    if (file == null) return;

    _imageFile = File(file.path);

    setState(() => _loading = true);
    await _processFile(_imageFile!);
    setState(() => _loading = false);
  }

  // ===========================================================
  // PROCESS Image (ML prediction)
  // ===========================================================
  Future<void> _processFile(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final rgb = img.decodeImage(bytes)!;

      final input = InputImage.fromFilePath(file.path);
      final faces = await detectorSvc.detect(input);

      if (faces.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("No se detectó rostro")));
        return;
      }

      final roi = Preprocess.cropFace(rgb, faces.first);
      final tensor = Preprocess.toInput160RGB(roi);

      final res = await classifier.classify(tensor);

      setState(() {
        // ============================
        // MANEJO DE EDAD (double → rango)
        // ============================
        final rawAge = res["edad"];
        num edadNum;

        if (rawAge is num) {
          edadNum = rawAge;
        } else {
          edadNum = num.tryParse(rawAge.toString()) ?? 0;
        }

        age = _ageRange(edadNum);

        gender = res["genero"]?.toString() ?? "---";
        ethnicity = res["raza"]?.toString() ?? "---";
        emotion = res["emocion"]?.toString() ?? "---";

        _lastResult = res;
      });
    } catch (e) {
      debugPrint("❌ Error: $e");
    }
  }

  // ===========================================================
  // AGE RANGE FORMATTER
  // ===========================================================
  String _ageRange(num r) {
    final y = r.clamp(1, 100).round();
    return "$y-${(y + 7).clamp(1, 100)}";
  }

  // ===========================================================
  // SAVE TO HISTORY
  // ===========================================================
  Future<void> _saveToHistory() async {
    if (_imageFile == null || _lastResult == null) return;

    final dir = await getApplicationDocumentsDirectory();
    final copy = File(
      "${dir.path}/gallery_${DateTime.now().millisecondsSinceEpoch}.jpg",
    );

    await copy.writeAsBytes(await _imageFile!.readAsBytes());

    await HistoryDao().insert(
      FaceResult(
        imagePath: copy.path,
        edad: age,
        genero: gender,
        ethnicity: ethnicity,
        emocion: emotion,
        createdAt: DateTime.now(),
      ),
    );

    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Guardado en historial")));
  }

  // UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF151015),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "Analizar desde Galería",
          style: TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _imageCard(),
          const SizedBox(height: 20),
          _infoGrid(), // 🔥 UI con iconos y 4 tarjetas
          const SizedBox(height: 20),
          _actionButtons(),

          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 20),
              child: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  // IMAGE CARD
  Widget _imageCard() {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        color: const Color(0xFF2A2330),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .3),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: _imageFile == null
          ? const Center(
              child: Text(
                "Selecciona una imagen",
                style: TextStyle(color: Colors.white60, fontSize: 16),
              ),
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.file(_imageFile!, fit: BoxFit.cover),
            ),
    );
  }

  // INFO GRID — Tarjetas de Edad, Género, Rasgo, Emoción
  Widget _infoGrid() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _infoCard(Icons.cake, "Edad", age)),
            const SizedBox(width: 14),
            Expanded(child: _infoCard(Icons.person, "Género", gender)),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _infoCard(
                Icons.face_retouching_natural,
                "Rasgo",
                ethnicity,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: _infoCard(Icons.mood, "Emoción", emotion)),
          ],
        ),
      ],
    );
  }

  // TARJETA INDIVIDUAL
  Widget _infoCard(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2633),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ICONO + LABEL A LA MISMA ALTURA ✔
          Row(
            children: [
              Icon(icon, color: Colors.white70, size: 22),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // VALOR EN GRANDE CENTRADO ✔
          Center(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // BOTONES DE ACCIÓN
  Widget _actionButtons() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            icon: const Icon(Icons.photo_outlined),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3A3340),
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _pickImage,
            label: const Text(
              "Abrir galería",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: ElevatedButton.icon(
            icon: const Icon(Icons.save_alt),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3A3340),
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _lastResult == null ? null : _saveToHistory,
            label: const Text("Guardar", style: TextStyle(color: Colors.white)),
          ),
        ),
      ],
    );
  }
}

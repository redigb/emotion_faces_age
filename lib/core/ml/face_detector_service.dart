import 'dart:typed_data';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

/// Servicio optimizado de detección facial con ML Kit
class FaceDetectorService {
  late final FaceDetector _detector;

  /// Inicializa el detector con las opciones más eficientes
  Future<void> init() async {
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.fast, // 🔹 fast mejora FPS
        enableContours: false,
        enableLandmarks: false,
        enableClassification: false,
        minFaceSize: 0.15, // ignora caras muy pequeñas
      ),
    );
  }

  /// Procesa un frame y devuelve la lista de rostros detectados
  Future<List<Face>> detect(InputImage input) async {
    try {
      return await _detector.processImage(input);
    } catch (e) {
      // evita crash en frames corruptos
      return [];
    }
  }

  void close() => _detector.close();
}

/// UTILIDADES DE PREPROCESO PARA MODELOS TFLITE
class Preprocess {
  /// Convierte plano Y (NV21) a imagen RGB (rápido y eficiente)
  /// Solo usa luminancia replicada, ideal para modelos de rostro
  static img.Image nv21ToRgbApprox({
    required Uint8List yPlane,
    required int width,
    required int height,
  }) {
    // Construcción segura (sin copiar buffers innecesariamente)
    final gray = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: yPlane.buffer,
      numChannels: 1,
    );

    final rgb = img.Image(width: width, height: height);
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final lum = gray.getPixel(x, y).luminance;
        rgb.setPixelRgb(x, y, lum, lum, lum);
      }
    }
    return rgb;
  }

  /// Recorta rostro según boundingBox de MLKit
  static img.Image cropFace(img.Image rgbFull, Face face) {
    final r = face.boundingBox;
    final x = r.left.toInt().clamp(0, rgbFull.width - 1);
    final y = r.top.toInt().clamp(0, rgbFull.height - 1);
    final w = r.width.toInt().clamp(1, rgbFull.width - x);
    final h = r.height.toInt().clamp(1, rgbFull.height - y);
    return img.copyCrop(rgbFull, x: x, y: y, width: w, height: h);
  }

  /// Redimensiona 160×160 y normaliza a rango [-1, 1] (MobileNetV2)
  static Float32List toInput160RGB(img.Image roi) {
    final resized = img.copyResize(
      roi,
      width: 160,
      height: 160,
      interpolation: img.Interpolation.average,
    );

    final out = Float32List(160 * 160 * 3);
    int i = 0;
    for (int y = 0; y < 160; y++) {
      for (int x = 0; x < 160; x++) {
        final px = resized.getPixel(x, y);
        out[i++] = (px.r / 127.5) - 1.0;
        out[i++] = (px.g / 127.5) - 1.0;
        out[i++] = (px.b / 127.5) - 1.0;
      }
    }
    return out;
  }
}

import 'dart:async';
import 'package:camera/camera.dart';
import 'package:emotion_faces_age/core/services.dart';
import 'package:emotion_faces_age/widgets/face_analysis.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../core/ml/face_detector_service.dart';
import '../widgets/face_overlay_tracker.dart';

class RealtimePage extends StatefulWidget {
  final dynamic services;
  const RealtimePage({super.key, required this.services});

  @override
  State<RealtimePage> createState() => _RealtimePageState();
}

class _RealtimePageState extends State<RealtimePage>
    with SingleTickerProviderStateMixin {
  CameraController? _cam;
  bool _initialized = false;
  bool _processing = false;
  bool _camReady = false;
  bool _flashOn = false;
  bool _isCapturing = false;

  int _cameraIndex = 0;
  List<CameraDescription>? _cameras;
  CameraImage? _latestCameraImage;

  // Lista de rostros detectados (para el FaceOverlayTracker)
  List<Face> _detectedFaces = [];

  FaceDetectorService get detectorSvc => widget.services.faceDetector;

  @override
  void initState() {
    super.initState();
    _initCam();
  }

  Future<void> _initCam() async {
    _camReady = false;
    setState(() {});
    try {
      _cameras ??= await availableCameras();
      if (_cameras!.isEmpty) return;

      final camera = _cameras![_cameraIndex];

      _cam = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );

      await _cam!.initialize();
      if (!mounted) return;

      await _cam!.startImageStream(_onFrame);

      _camReady = true;
      setState(() {});
    } catch (e) {
      debugPrint("Error initCam: $e");
    }
  }

  Future<void> _switchCamera() async {
    if (_cam != null) {
      try {
        await _cam!.stopImageStream();
      } catch (_) {}
      try {
        await _cam!.dispose();
      } catch (_) {}
    }
    _cameraIndex = (_cameraIndex + 1) % _cameras!.length;
    setState(() => _initialized = false);
    await _initCam();
    setState(() => _initialized = true);
  }

  Future<void> _toggleFlash() async {
    if (_cam == null || !_cam!.value.isInitialized) return;
    _flashOn = !_flashOn;
    await _cam!.setFlashMode(_flashOn ? FlashMode.torch : FlashMode.off);
    setState(() {});
  }

  /*Future<void> _onFrame(CameraImage image) async {
    if (_processing) return;
    _processing = true;

    try {
      final input = _convertToInputImage(image);
      if (input == null) return;

      final faces = await detectorSvc.detect(input);

      setState(() {
        _detectedFaces = faces;
      });
    } catch (e) {
      debugPrint('Error detectando rostro: $e');
    } finally {
      _processing = false;
    }
  }*/
  Future<void> _onFrame(CameraImage image) async {
    if (_processing) return;
    _processing = true;

    // Guardar último frame NV21 para TFLite
    _latestCameraImage = image;

    try {
      final input = _convertToInputImage(image);
      if (input == null) return;

      final faces = await detectorSvc.detect(input);

      setState(() {
        _detectedFaces = faces;
      });
    } catch (e) {
      debugPrint('Error detectando rostro: $e');
    } finally {
      _processing = false;
    }
  }

  /// Convierte CameraImage a InputImage correctamente
  InputImage? _convertToInputImage(CameraImage image) {
    try {
      final WriteBuffer allBytes = WriteBuffer();
      for (Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final camera = _cam!.description;
      final rotation =
          InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
          InputImageRotation.rotation0deg;

      final format =
          InputImageFormatValue.fromRawValue(image.format.raw) ??
          InputImageFormat.nv21;

      final metadata = InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      );

      return InputImage.fromBytes(bytes: bytes, metadata: metadata);
    } catch (e) {
      debugPrint('Error convirtiendo imagen: $e');
      return null;
    }
  }

  // Callback cuando se confirma el rostro
  /*Future<void> _onFaceConfirmed() async {
    if (_detectedFaces.isEmpty) return;

    // Detener stream temporalmente
    await _cam?.stopImageStream();

    try {
      // Capturar imagen de alta calidad
      final XFile imageFile = await _cam!.takePicture();

      //debugPrint("✅ Rostro confirmado. Imagen: ${imageFile.path}");

      // Mostrar confirmación
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 12),
                Text('Rostro capturado correctamente'),
              ],
            ),
            backgroundColor: Color(0xFF00E6CC),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );

        // Aquí puedes:
        // 1. Navegar a otra pantalla con la imagen
        // 2. Procesar con tu modelo TFLite
        // 3. Guardar en base de datos
        // Navigator.pop(context, imageFile.path);
        
        // O reiniciar la detección después de 2 segundos
        await Future.delayed(const Duration(seconds: 2));
        if (mounted && _cam != null) {
          await _cam!.startImageStream(_onFrame);
        }
      }
    } catch (e) {
      debugPrint('Error capturando imagen: $e');
      // Reiniciar stream en caso de error
      await _cam?.startImageStream(_onFrame);
    }
  }*/
  Future<void> _onFaceConfirmed() async {
    if (_detectedFaces.isEmpty || _latestCameraImage == null) return;

    if (_isCapturing) return; // evita doble toque
    setState(() => _isCapturing = true);

    try {
      // 1. Pausar stream (NO se debe llamar dispose)
      await _cam?.stopImageStream();

      final cameraImage = _latestCameraImage!;
      final face = _detectedFaces.first;

      // 2. Capturar foto en alta calidad
      final XFile imageFile = await _cam!.takePicture();

      // 3. Preprocesar NV21 → RGB → ROI
      final rgb = Preprocess.nv21ToRgbApprox(
        yPlane: cameraImage.planes[0].bytes,
        width: cameraImage.width,
        height: cameraImage.height,
      );

      final roi = Preprocess.cropFace(rgb, face);
      final inputTensor = Preprocess.toInput160RGB(roi);

      // 4. Ejecutar modelo (Services ya está inicializado)
      final classifier = Services().classifier;
      final result = await classifier.classify(inputTensor);

      // 5. Leer datos procesados
      final edad = (result['edad'] ?? 0).round();
      final genero = result['genero'] ?? "desconocido";
      final rasgo = result['raza'] ?? "desconocido";
      final emocion = result['emocion'] ?? "neutral";

      // 6. Confirmación visual
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 12),
                Text('Rostro capturado correctamente'),
              ],
            ),
            backgroundColor: Color(0xFF00E6CC),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }

      // 7. Navegar a vista de análisis
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FaceAnalysis(
            imagePath: imageFile.path,
            age: edad,
            gender: genero,
            trait: rasgo,
            emotion: emocion,
          ),
        ),
      );

      // 8. Cuando regreses reconstruye la cámara
      await _restartCameraAfterReturn();
    } catch (e) {
      debugPrint("❌ Error en _onFaceConfirmed: $e");
      await _cam?.startImageStream(_onFrame);
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _restartCameraAfterReturn() async {
    if (!mounted) return;

    setState(() {
      _initialized = false;
      _detectedFaces.clear();
      _latestCameraImage = null;
    });

    await _initCam();

    setState(() {
      _initialized = true;
    });
  }

  @override
  void dispose() {
    _cam?.stopImageStream();
    _cam?.dispose();
    super.dispose();
  }

  Widget _roundButton({
    required IconData icon,
    required VoidCallback onTap,
    Color bgColor = const Color(0x33FFFFFF),
    Color iconColor = Colors.white,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: 22),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    if (!_camReady || _cam == null || !_cam!.value.isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF00E6CC)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // CÁMARA
          Positioned.fill(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _cam!.value.previewSize!.height,
                height: _cam!.value.previewSize!.width,
                child: CameraPreview(_cam!),
              ),
            ),
          ),

          // FACE OVERLAY TRACKER
          FaceOverlayTracker(
            cameraController: _cam!,
            faces: _detectedFaces,
            previewSize: Size(
              _cam!.value.previewSize!.height,
              _cam!.value.previewSize!.width,
            ),
            onFaceConfirmed: _onFaceConfirmed,
            isCapturing: _isCapturing,
          ),

          //  BOTONES SUPERIORES
          Positioned(
            top: size.height * 0.08, // arriba
            right: 20, // alineado a la derecha
            child: Column(
              children: [
                // Botón ayuda
                _roundButton(
                  icon: Icons.help_outline,
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Ayuda - Captura de Rostro'),
                        content: const Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '• Posicione un rostro dentro del recuadro',
                              style: TextStyle(fontSize: 14),
                            ),
                            SizedBox(height: 8),
                            Text(
                              '• El indicador mostrará la calidad de la captura',
                              style: TextStyle(fontSize: 14),
                            ),
                            SizedBox(height: 8),
                            Text(
                              '• Busca un lugar con buena iluminación',
                              style: TextStyle(fontSize: 14),
                            ),
                            SizedBox(height: 8),
                            Text(
                              '• El botón de captura aparecerá cuando la calidad sea aceptable',
                              style: TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cerrar'),
                          ),
                        ],
                      ),
                    );
                  },
                  bgColor: Colors.black38,
                ),
                const SizedBox(height: 16),
                // Botón flash
                _roundButton(
                  icon: _flashOn ? Icons.flash_on : Icons.flash_off,
                  onTap: _toggleFlash,
                  bgColor: Colors.black38,
                ),
                const SizedBox(height: 16),
                // Botón cambiar cámara
                _roundButton(
                  icon: Icons.cameraswitch_rounded,
                  onTap: _switchCamera,
                  bgColor: Colors.black38,
                ),
              ],
            ),
          ),

          //INDICADOR DE ROSTROS DETECTADOS
          Positioned(
            top: size.height * 0.08,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _detectedFaces.isNotEmpty
                      ? const Color(0xFF00E6CC).withValues(alpha: 0.9)
                      : Colors.red.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _detectedFaces.isNotEmpty
                          ? Icons.face
                          : Icons.face_retouching_off,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _detectedFaces.isNotEmpty
                          ? '${_detectedFaces.length} rostro(s) detectado(s)'
                          : 'Sin rostro',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

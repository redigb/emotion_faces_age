import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:camera/camera.dart';

/// Niveles de calidad del rostro
enum QualityLevel {
  excellent, // Verde - calidad óptima
  good, // Verde claro - buena calidad
  acceptable, // Naranja - aceptable
  poor, // Rojo - mala calidad
}

/// Datos de calidad del rostro detectado
class FaceQuality {
  final bool isGoodSize;
  final bool isCentered;
  final bool isStable;
  final double confidence;
  final QualityLevel level;

  FaceQuality({
    required this.isGoodSize,
    required this.isCentered,
    required this.isStable,
    required this.confidence,
    required this.level,
  });

  bool get isValid =>
      level == QualityLevel.excellent ||
      level == QualityLevel.good ||
      level == QualityLevel.acceptable;

  Color get color {
    switch (level) {
      case QualityLevel.excellent:
        return const Color(0xFF00FF94); // Verde brillante
      case QualityLevel.good:
        return const Color(0xFF00E6CC); // Turquesa
      case QualityLevel.acceptable:
        return const Color(0xFFFF9800); // Naranja
      case QualityLevel.poor:
        return Colors.redAccent;
    }
  }

  String get message {
    switch (level) {
      case QualityLevel.excellent:
        return 'Excelente captura';
      case QualityLevel.good:
        return 'Buena calidad';
      case QualityLevel.acceptable:
        return 'Calidad aceptable';
      case QualityLevel.poor:
        return 'Ajusta tu posición';
    }
  }
}

/// Widget que dibuja el overlay del rostro y maneja la confirmación
class FaceOverlayTracker extends StatefulWidget {
  final CameraController cameraController;
  final List<Face> faces;
  final Size previewSize;
  final VoidCallback? onFaceConfirmed;
  final bool isCapturing;

  const FaceOverlayTracker({
    super.key,
    required this.cameraController,
    required this.faces,
    required this.previewSize,
    this.onFaceConfirmed,
    this.isCapturing = false,
  });

  @override
  State<FaceOverlayTracker> createState() => _FaceOverlayTrackerState();
}

class _FaceOverlayTrackerState extends State<FaceOverlayTracker>
    with SingleTickerProviderStateMixin {
  Rect? _previousRect;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // Control para mostrar botón forzado
  Timer? _forceButtonTimer;
  bool _showTemporaryButton = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _forceButtonTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

    // Priorizar el rostro más grande (más cercano)
    final targetFace = widget.faces.isNotEmpty
        ? _selectBestFace(widget.faces)
        : null;

    final quality = targetFace != null
        ? _evaluateFaceQuality(targetFace)
        : null;

    return Stack(
      children: [
        // Overlay de rostros detectados
        CustomPaint(
          size: screenSize,
          painter: FaceOverlayPainter(
            faces: targetFace != null ? [targetFace] : [],
            imageSize: widget.previewSize,
            screenSize: screenSize,
            rotation: _getRotation(),
            quality: quality,
          ),
        ),

        // Indicadores de guía
        if (widget.faces.isEmpty) _buildNoFaceIndicator(),

        // Indicador de calidad visual
        if (quality != null) _buildQualityIndicator(quality, screenSize),

        // Botón de confirmación
        if (_shouldShowConfirmButton(quality))
          _buildConfirmButton(screenSize, quality!),
      ],
    );
  }

  /// Selecciona el rostro más grande (más cercano a la cámara)
  Face _selectBestFace(List<Face> faces) {
    if (faces.length == 1) return faces.first;

    // Ordenar por área (ancho × alto) descendente
    final sortedFaces = List<Face>.from(faces)
      ..sort((a, b) {
        final areaA = a.boundingBox.width * a.boundingBox.height;
        final areaB = b.boundingBox.width * b.boundingBox.height;
        return areaB.compareTo(areaA); // Mayor primero
      });

    return sortedFaces.first;
  }

  int _getRotation() {
    return widget.cameraController.description.sensorOrientation;
  }

  bool _shouldShowConfirmButton(FaceQuality? quality) {
    // Botón aparece inmediatamente si el rostro es válido oo tambien es fozado por 3s presioando el warning del centro de captura
    return (quality != null && quality.isValid) || _showTemporaryButton;
  }

  FaceQuality _evaluateFaceQuality(Face face) {
    final rect = face.boundingBox;
    final screenSize = MediaQuery.of(context).size;

    // 1. Tamaño adecuado con rangos ampliados
    final faceArea = rect.width * rect.height;
    final screenArea = screenSize.width * screenSize.height;
    final faceRatio = faceArea / screenArea;

    // Rangos: Excelente (25-35%), Bueno (20-40%), Aceptable (15-45%)
    final isGoodSize = faceRatio >= 0.15 && faceRatio <= 0.45;

    // 2. Centrado con más tolerancia
    final centerX = rect.center.dx;
    final centerY = rect.center.dy;
    final screenCenterX = widget.previewSize.width / 2;
    final screenCenterY = widget.previewSize.height / 2;

    final offsetX = (centerX - screenCenterX).abs() / screenCenterX;
    final offsetY = (centerY - screenCenterY).abs() / screenCenterY;
    final isCentered = offsetX < 0.4 && offsetY < 0.4;

    // 3. Estabilidad
    bool isStable = true;
    if (_previousRect != null) {
      final dx = (rect.center.dx - _previousRect!.center.dx).abs();
      final dy = (rect.center.dy - _previousRect!.center.dy).abs();
      isStable = dx < 25 && dy < 25;
    }
    _previousRect = rect;

    // 4. Determinar nivel de calidad
    QualityLevel level;
    double confidence;

    if (faceRatio >= 0.25 &&
        faceRatio <= 0.35 &&
        offsetX < 0.15 &&
        offsetY < 0.15 &&
        isStable) {
      level = QualityLevel.excellent;
      confidence = 1.0;
    } else if (faceRatio >= 0.20 &&
        faceRatio <= 0.40 &&
        offsetX < 0.25 &&
        offsetY < 0.25 &&
        isStable) {
      level = QualityLevel.good;
      confidence = 0.85;
    } else if (isGoodSize && isCentered && isStable) {
      level = QualityLevel.acceptable;
      confidence = 0.70;
    } else {
      level = QualityLevel.poor;
      confidence = 0.4;
    }

    return FaceQuality(
      isGoodSize: isGoodSize,
      isCentered: isCentered,
      isStable: isStable,
      confidence: confidence,
      level: level,
    );
  }

  Widget _buildNoFaceIndicator() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.face_outlined,
              size: 64,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Text(
              'Posiciona un rostro en el centro',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQualityIndicator(FaceQuality quality, Size screenSize) {
    return Positioned(
      bottom: screenSize.height * 0.25,
      left: 0,
      right: 0,
      child: Center(
        child: GestureDetector(
          onTap: () {
            // Captura forzada al tocar el indicador
            setState(() => _showTemporaryButton = true);
            Timer(const Duration(seconds: 3), () {
              if (mounted) {
                setState(() => _showTemporaryButton = false);
              }
            });
          },
          child: AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: quality.level == QualityLevel.excellent
                    ? _pulseAnimation.value
                    : 1.0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: quality.color.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: [
                      BoxShadow(
                        color: quality.color.withValues(alpha: 0.5),
                        blurRadius: 15,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        quality.level == QualityLevel.excellent ||
                                quality.level == QualityLevel.good
                            ? Icons.check_circle
                            : quality.level == QualityLevel.acceptable
                            ? Icons.warning_amber_rounded
                            : Icons.error_outline,
                        color: Colors.white,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        quality.message,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      // Indicador de "tocar para capturar" en calidad baja
                      if (quality.level == QualityLevel.acceptable ||
                          quality.level == QualityLevel.poor) ...[
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.touch_app,
                          color: Colors.white70,
                          size: 18,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmButton(Size screenSize, FaceQuality quality) {
    return Positioned(
      bottom: screenSize.height * 0.12,
      left: 0,
      right: 0,
      child: Center(
        child: AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _pulseAnimation.value,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.isCapturing ? null : widget.onFaceConfirmed,
                  borderRadius: BorderRadius.circular(30),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [quality.color, quality.color.withAlpha(200)],
                      ),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: quality.color.withAlpha(150),
                          blurRadius: 20,
                          spreadRadius: 3,
                        ),
                      ],
                    ),

                    /// 🔥 SOLO ESTO CAMBIA 🔥
                    child: widget.isCapturing
                        ? const SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.camera_alt,
                                color: Colors.white,
                                size: 26,
                              ),
                              const SizedBox(width: 12),
                              const Text(
                                'Capturar Rostro',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Painter mejorado que dibuja el rectángulo sobre el rostro
class FaceOverlayPainter extends CustomPainter {
  final List<Face> faces;
  final Size imageSize;
  final Size screenSize;
  final int rotation;
  final FaceQuality? quality;

  FaceOverlayPainter({
    required this.faces,
    required this.imageSize,
    required this.screenSize,
    required this.rotation,
    this.quality,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (faces.isEmpty) return;

    final face = faces.first;
    final rect = _expandAndScaleRect(face.boundingBox);
    final color = quality?.color ?? Colors.white;

    // Fondo semi-transparente oscuro (excepto el rostro)
    final darkOverlay = Paint()
      ..color = Colors.black.withValues(alpha: 0.6)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(24)))
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, darkOverlay);

    // Marco principal con grosor variable según calidad
    final strokeWidth = quality?.level == QualityLevel.excellent ? 5.0 : 4.0;
    final borderPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(24)),
      borderPaint,
    );

    // Esquinas decorativas más largas
    _drawEnhancedCorners(canvas, rect, color);

    // Línea guía horizontal (opcional, solo en buena calidad)
    if (quality != null && quality!.isValid) {
      _drawGuideLine(canvas, rect, color);
    }
  }

  /// Expande el rectángulo para incluir cabeza completa y cuello
  Rect _expandAndScaleRect(Rect rect) {
    // Expandir: 15% arriba (cabello), 25% abajo (cuello), 10% laterales
    final expandedRect = Rect.fromLTRB(
      rect.left - (rect.width * 0.10),
      rect.top - (rect.height * 0.15),
      rect.right + (rect.width * 0.10),
      rect.bottom + (rect.height * 0.25),
    );

    final scaleX = screenSize.width / imageSize.width;
    final scaleY = screenSize.height / imageSize.height;

    return Rect.fromLTRB(
      expandedRect.left * scaleX,
      expandedRect.top * scaleY,
      expandedRect.right * scaleX,
      expandedRect.bottom * scaleY,
    );
  }

  void _drawEnhancedCorners(Canvas canvas, Rect rect, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round;

    const cornerLength = 40.0;

    // Superior izquierda
    canvas.drawLine(
      Offset(rect.left, rect.top + 24),
      Offset(rect.left, rect.top),
      paint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.top),
      Offset(rect.left + cornerLength, rect.top),
      paint,
    );

    // Superior derecha
    canvas.drawLine(
      Offset(rect.right, rect.top + 24),
      Offset(rect.right, rect.top),
      paint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.top),
      Offset(rect.right - cornerLength, rect.top),
      paint,
    );

    // Inferior izquierda
    canvas.drawLine(
      Offset(rect.left, rect.bottom - 24),
      Offset(rect.left, rect.bottom),
      paint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.bottom),
      Offset(rect.left + cornerLength, rect.bottom),
      paint,
    );

    // Inferior derecha
    canvas.drawLine(
      Offset(rect.right, rect.bottom - 24),
      Offset(rect.right, rect.bottom),
      paint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.bottom),
      Offset(rect.right - cornerLength, rect.bottom),
      paint,
    );
  }

  void _drawGuideLine(Canvas canvas, Rect rect, Color color) {
    final guideY =
        rect.top + (rect.height * 0.4); // Línea a la altura de los ojos
    final guidePaint = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(rect.left + 20, guideY),
      Offset(rect.right - 20, guideY),
      guidePaint,
    );
  }

  @override
  bool shouldRepaint(FaceOverlayPainter oldDelegate) => true;
}

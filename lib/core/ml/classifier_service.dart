import 'dart:typed_data';
import 'package:tflite_flutter/tflite_flutter.dart';

class ClassifierService {
  // Singleton global (para acceder con ClassifierService.instance)

  Interpreter? _demo;
  Interpreter? _emo;

  Future<void> init({bool gpu = true, int threads = 2}) async {
    final options = InterpreterOptions()..threads = threads;
    if (gpu) {
      try {
        options.addDelegate(GpuDelegateV2());
      } catch (_) {}
    }

    _demo = await Interpreter.fromAsset(
      'assets/models/modelo_demografia_fp16.tflite',
      options: options,
    );
    _emo = await Interpreter.fromAsset(
      'assets/models/modelo_emociones_fp16.tflite',
      options: options,
    );
  }

  bool get isReady => _demo != null && _emo != null;

  Future<Map<String, dynamic>> classify(Float32List input160x160x3) async {
    if (!isReady) throw StateError('Clasificador no inicializado');

    // PREP INPUT (shape [1,160,160,3])
    // DEMOGRAFÍA
    final demoInputTensor = _demo!.getInputTensor(0);
    // En 0.12.x usar setTo(...) para copiar el Float32List al tensor
    demoInputTensor.setTo(input160x160x3.reshape([1, 160, 160, 3]));
    _demo!.invoke();
    // Leer salidas: edad (0), género (1), raza (2)
    final demoOutEdad = _demo!.getOutputTensor(0);
    final demoOutGenero = _demo!.getOutputTensor(1);
    final demoOutRaza = _demo!.getOutputTensor(2);

    final edadArr = Float32List.view(demoOutEdad.data.buffer); // [1]
    final generoArr = Float32List.view(demoOutGenero.data.buffer); // [2]
    final razaArr = Float32List.view(demoOutRaza.data.buffer); // [8]

    // EMOCIONES
    final emoInputTensor = _emo!.getInputTensor(0);
    emoInputTensor.setTo(input160x160x3.reshape([1, 160, 160, 3]));
    _emo!.invoke();

    final emoOut = _emo!.getOutputTensor(0);
    final emoArr = Float32List.view(emoOut.data.buffer); // [8]

    // HELPERS
    int argmax(List<double> v) {
      var mi = 0;
      var mv = v[0];
      for (var i = 1; i < v.length; i++) {
        if (v[i] > mv) {
          mv = v[i];
          mi = i;
        }
      }
      return mi;
    }

    // LABELS
    const generoLabels = ['hombre', 'mujer'];
    const razaLabels = [
      'asiático del sudeste',
      'asiático oriental',
      'blanco',
      'indio',
      'latino',
      'medio oriente',
      'negro',
      'otros',
    ];
    const emoLabels = [
      'sorpresa',
      'tristeza',
      'neutral',
      'miedo',
      'felicidad',
      'enojo',
      'desprecio',
      'asco',
    ];
    // ===== ÍNDICES =====
    final generoIdx = argmax(generoArr.toList());
    final razaIdx = argmax(razaArr.toList());
    final emoIdx = argmax(emoArr.toList());
    // ===== RESULTADO =====
    return {
      'edad': edadArr[0],
      'genero': generoLabels[generoIdx],
      'raza': razaLabels[razaIdx],
      'emocion': emoLabels[emoIdx],
      'confianza_emocion': emoArr[emoIdx],
      'raw': {
        'genero': generoArr.toList(),
        'raza': razaArr.toList(),
        'emocion': emoArr.toList(),
      },
    };
  }

  Future<void> sendToAPI(Map<String, dynamic> payload) async {
    // Reservado para REST/Firebase.
  }

  void close() {
    _demo?.close();
    _emo?.close();
  }
}

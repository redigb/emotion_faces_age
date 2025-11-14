import './ml/classifier_service.dart';
import './ml/face_detector_service.dart';

class Services {
  static final Services _instance = Services._internal();
  factory Services() => _instance;
  Services._internal();

  final classifier = ClassifierService();
  final faceDetector = FaceDetectorService();

  Future<void> init() async {
    await faceDetector.init();
    await classifier.init(gpu: true, threads: 2);
  }

  void dispose() {
    faceDetector.close();
    classifier.close();
  }
}

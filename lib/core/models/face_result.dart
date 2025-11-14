class FaceResult {
  final int? id;
  final String imagePath; // imagen COMPLETA guardada
  final String edad;
  final String genero;
  final String ethnicity;
  final String emocion;
  final DateTime createdAt;

  FaceResult({
    this.id,
    required this.imagePath,
    required this.edad,
    required this.genero,
    required this.ethnicity,
    required this.emocion,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'imagePath': imagePath,
    'edad': edad,
    'genero': genero,
    'ethnicity': ethnicity,
    'emocion': emocion,
    'createdAt': createdAt.toIso8601String(),
  };

  static FaceResult fromMap(Map<String, dynamic> m) => FaceResult(
    id: m['id'] as int?,
    imagePath: m['imagePath'],
    edad: m['edad'],
    genero: m['genero'],
    ethnicity: m['ethnicity'],
    emocion: m['emocion'],
    createdAt: DateTime.parse(m['createdAt']),
  );
}

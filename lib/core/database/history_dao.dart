//import 'package:sqflite/sqflite.dart';
import '../models/face_result.dart';
import 'app_db.dart';

class HistoryDao {
  Future<int> insert(FaceResult r) async {
    final db = await AppDatabase.instance;
    return db.insert('history', r.toMap());
  }

  Future<List<FaceResult>> all() async {
    final db = await AppDatabase.instance;
    final rows = await db.query('history', orderBy: 'createdAt DESC');
    return rows.map(FaceResult.fromMap).toList();
  }

  Future<int> clear() async {
    final db = await AppDatabase.instance;
    return db.delete('history');
  }

  Future<int> deleteById(int id) async {
    final db = await AppDatabase.instance;
    return db.delete('history', where: 'id = ?', whereArgs: [id]);
  }
}

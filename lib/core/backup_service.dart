import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'local_database.dart';

/// Copies the SQLite file. Backups live in the app's external folder
/// (Android/data/<package>/files/backups) which is removed on uninstall,
/// so users should copy them off the phone for real safety.
class BackupService {
  static Future<Directory> _dir() async {
    final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    final d = Directory(p.join(base.path, 'backups'));
    await d.create(recursive: true);
    return d;
  }

  static Future<File> backup({String prefix = 'dairytrack'}) async {
    final db = await LocalDatabase.instance.database;
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    final name = '${prefix}_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.db';
    return File(db.path).copy(p.join((await _dir()).path, name));
  }

  static Future<List<File>> list() async {
    final files = (await _dir()).listSync().whereType<File>().where((f) => f.path.endsWith('.db')).toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  /// Replaces live data. A safety copy of the current data is taken first.
  static Future<void> restore(File file) async {
    await backup(prefix: 'before_restore');
    final db = await LocalDatabase.instance.database;
    final path = db.path;
    await LocalDatabase.instance.close();
    for (final ext in ['-wal', '-shm']) {
      final f = File('$path$ext');
      if (await f.exists()) await f.delete();
    }
    await file.copy(path);
  }
}

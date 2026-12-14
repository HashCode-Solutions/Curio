import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The bundled question database (assets/db/curio.db, built from
/// tool/db/seed.json by tool/db/build_db.py). SQLite can't open a file
/// straight out of the app bundle, so it's copied into app storage first,
/// and opened read-only from there.
///
/// The copy is refreshed whenever an app update ships different content:
/// the build script stamps a hash of the seed into the database's
/// user_version, so comparing that one header field is enough.
class AppDatabase {
  AppDatabase._();

  static const _asset = 'assets/db/curio.db';
  static const _fileName = 'curio.db';

  // Byte offset of user_version in the SQLite file header (big-endian).
  static const _userVersionOffset = 60;

  static Future<Database>? _db;

  static Future<Database> get instance =>
      _db ??= _open().catchError((Object e) {
        _db = null; // let the next call retry instead of caching the failure
        throw e;
      });

  static Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), _fileName);
    final bundled = await rootBundle.load(_asset);
    final bundledVersion = bundled.getUint32(_userVersionOffset);

    if (await _installedVersion(path) != bundledVersion) {
      await Directory(p.dirname(path)).create(recursive: true);
      await File(path).writeAsBytes(
        bundled.buffer.asUint8List(bundled.offsetInBytes, bundled.lengthInBytes),
        flush: true,
      );
    }
    return openReadOnlyDatabase(path);
  }

  static Future<int?> _installedVersion(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    final raf = await file.open();
    try {
      final header = await raf.read(_userVersionOffset + 4);
      if (header.length < _userVersionOffset + 4) return null;
      return ByteData.sublistView(header).getUint32(_userVersionOffset);
    } finally {
      await raf.close();
    }
  }
}

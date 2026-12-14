import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/schema.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory dir;
  late String path;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('ruffle-capacity-');
    path = '${dir.path}/fixture.db';
    final db = sqlite3.open(path);
    migrateDatabase(db);
    // Recreate the actual v4 events constraint in a closed fixture; the
    // production migration never uses writable_schema.
    db.execute('PRAGMA writable_schema=ON');
    db.execute(
      "UPDATE sqlite_master SET sql=replace(sql, 'guest_capacity BETWEEN 0 AND 1000', 'guest_capacity BETWEEN 1 AND 100000') WHERE type='table' AND name='events'",
    );
    db.execute('PRAGMA writable_schema=OFF');
    db.execute('DROP TABLE IF EXISTS draw_intents');
    db.execute('DROP TABLE pending_guest_confirmation');
    db.execute('DROP TABLE guest_receipts');
    db.execute('DROP TABLE guest_correction_receipts');
    db.execute('UPDATE database_meta SET schema_version=4');
    db.execute('PRAGMA user_version=4');
    db.close();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('v4 upgrade preserves related records and locks and allows zero', () {
    final db = sqlite3.open(path);
    addTearDown(db.close);
    db.execute('PRAGMA foreign_keys=ON');
    db.execute(
      "INSERT INTO events VALUES ('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',1,1,'Open',0,NULL,0,1,1)",
    );
    db.execute("INSERT INTO guests VALUES ('g','e','guest','token',1,1)");
    db.execute("UPDATE events SET locked_at=1 WHERE id='e'");
    migrateDatabase(db);
    expect(db.select('PRAGMA foreign_key_check'), isEmpty);
    expect(db.select('SELECT id FROM guests').single['id'], 'g');
    expect(
      () => db.execute("UPDATE events SET locked_at=NULL WHERE id='e'"),
      throwsA(isA<SqliteException>()),
    );
    db.execute(
      "INSERT INTO events VALUES ('z','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',0,1,'Open',0,NULL,0,1,1)",
    );
    expect(
      () => db.execute("UPDATE events SET guest_capacity=1001 WHERE id='z'"),
      throwsA(isA<SqliteException>()),
    );
  });

  test('out of range legacy data aborts without losing data', () {
    final db = sqlite3.open(path);
    addTearDown(db.close);
    db.execute(
      "INSERT INTO events VALUES ('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',1001,1,'Open',0,NULL,0,1,1)",
    );
    expect(() => migrateDatabase(db), throwsStateError);
    expect(db.select('PRAGMA user_version').single.values.single, 4);
    expect(
      db.select('SELECT guest_capacity FROM events').single['guest_capacity'],
      1001,
    );
    expect(db.select('PRAGMA foreign_keys').single.values.single, 1);
  });
}

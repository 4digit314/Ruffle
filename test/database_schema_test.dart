import 'package:flutter_test/flutter_test.dart';
import 'package:ruffle/data/database/schema.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Database db;
  setUp(() {
    db = sqlite3.openInMemory();
  });
  tearDown(() {
    db.close();
  });

  test('initial migration is idempotent and records the profile', () {
    migrateDatabase(db);
    migrateDatabase(db);
    expect(db.select('PRAGMA user_version').single.values.single, 1);
    expect(
      db.select('SELECT format_id FROM database_meta').single['format_id'],
      'ruffle-v1',
    );
    expect(db.select('PRAGMA foreign_key_check'), isEmpty);
  });

  test('unknown and newer databases are not modified', () {
    db.execute('CREATE TABLE unknown (id INTEGER)');
    expect(() => migrateDatabase(db), throwsStateError);
    expect(
      db.select("SELECT name FROM sqlite_master WHERE name='database_meta'"),
      isEmpty,
    );
    db.execute('DROP TABLE unknown');
    db.execute('PRAGMA user_version = 2');
    expect(() => migrateDatabase(db), throwsStateError);
    expect(db.select('PRAGMA user_version').single.values.single, 2);
  });

  test(
    'locked event keeps core and guests frozen while lifecycle can change',
    () {
      migrateDatabase(db);
      db.execute(
        "INSERT INTO events VALUES ('e','name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,NULL,0,1,1)",
      );
      db.execute("INSERT INTO guests VALUES ('g','e','guest','token',1,1)");
      db.execute("UPDATE events SET locked_at=1 WHERE id='e'");
      expect(
        () => db.execute("UPDATE events SET name='changed' WHERE id='e'"),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute("UPDATE events SET locked_at=NULL WHERE id='e'"),
        throwsA(isA<SqliteException>()),
      );
      expect(
        () => db.execute("DELETE FROM guests WHERE id='g'"),
        throwsA(isA<SqliteException>()),
      );
      db.execute(
        "UPDATE events SET lifecycle='Closed', archived=1 WHERE id='e'",
      );
      expect(
        db
            .select("SELECT archived FROM events WHERE id='e'")
            .single['archived'],
        1,
      );
    },
  );

  test('failed initial migration rolls back all schema changes', () {
    db.execute('PRAGMA max_page_count = 1');
    expect(() => migrateDatabase(db), throwsA(anything));
    expect(db.select('PRAGMA user_version').single.values.single, 0);
    expect(
      db.select(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      ),
      isEmpty,
    );
  });

  test('pending draw must belong to its own run', () {
    migrateDatabase(db);
    for (final id in ['a', 'b']) {
      db.execute(
        "INSERT INTO events VALUES (?, 'name','org','','2026-01-01',NULL,'UTC',NULL,'GB','city',10,1,'Open',0,NULL,0,1,1)",
        [id],
      );
      db.execute(
        "INSERT INTO raffle_runs VALUES (?, ?, 1, 1, 0, NULL, 1, 'hash', '{}', 0, 1)",
        ['r$id', id],
      );
    }
    db.execute("INSERT INTO draws VALUES ('d','ra',0,1,'request',1,NULL)");
    expect(
      () => db.execute(
        "UPDATE raffle_runs SET pending_draw_id='d' WHERE id='rb'",
      ),
      throwsA(isA<SqliteException>()),
    );
    db.execute("UPDATE raffle_runs SET pending_draw_id='d' WHERE id='ra'");
  });
}

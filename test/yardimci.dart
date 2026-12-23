import 'dart:ffi';
import 'dart:io';

import 'package:beslenme_mobil/database.dart';
import 'package:beslenme_mobil/main.dart';
import 'package:beslenme_mobil/veri_yukleyici.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

String besinJson() => File('assets/besinler.json').readAsStringSync();
String menuJson() => File('assets/menuler.json').readAsStringSync();

/// Bellek içi veritabanı açar ve uygulamanın global `database`'ine bağlar.
void testVeritabaniAc({void Function(sql.Database)? hazirla}) {
  // Her test kendi bellek içi veritabanını açıyor, çakışma yok.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  open.overrideFor(
    OperatingSystem.windows,
    () => DynamicLibrary.open('winsqlite3.dll'),
  );
  database = AppDatabase(NativeDatabase.memory(setup: hazirla));
}

Future<void> veriyiYukle() =>
    VeriYukleyici(database).jsonlaGuncelle(besinJson(), menuJson());

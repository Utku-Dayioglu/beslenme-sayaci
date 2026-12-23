import 'dart:convert';

import 'package:beslenme_mobil/main.dart';
import 'package:beslenme_mobil/veri_islemleri.dart';
import 'package:beslenme_mobil/veri_yukleyici.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

import 'yardimci.dart';

/// Uygulamanın ilk sürümünün (schemaVersion 1) tabloları ve örnek kayıtlar.
void surum1(sql.Database db) {
  db.execute('''
CREATE TABLE besinler (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, isim TEXT NOT NULL, kalori REAL, karb REAL, pro REAL, yag REAL);
CREATE TABLE menuler (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, menu_adi TEXT NOT NULL, tur TEXT NOT NULL DEFAULT 'kullanici');
CREATE TABLE menu_ogeleri (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, menu_id INTEGER NOT NULL REFERENCES menuler (id), besin_id INTEGER NOT NULL REFERENCES besinler (id), miktar REAL NOT NULL);
CREATE TABLE gunluk_kayitlar (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, tarih TEXT NOT NULL UNIQUE);
CREATE TABLE gunluk_kayit_ogeleri (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, kayit_id INTEGER NOT NULL REFERENCES gunluk_kayitlar (id), besin_id INTEGER NOT NULL REFERENCES besinler (id), miktar REAL NOT NULL);
CREATE TABLE kullanici_hedefleri (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, kalori REAL NOT NULL, karb REAL NOT NULL, pro REAL NOT NULL, yag REAL NOT NULL);
CREATE TABLE olcumler (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, tarih TEXT NOT NULL UNIQUE, cinsiyet TEXT NOT NULL, kilo REAL NOT NULL, bel REAL, boyun REAL, kalca REAL);
CREATE TABLE kullanici_ayarlari (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, boy REAL NOT NULL);
INSERT INTO besinler VALUES (7, 'Muz', 1, 1, 1, 1), (8, 'Listeden Çıkan Besin', 200, 10, 10, 10), (9, 'Tavuk But, Pişmiş', 209, 0, 26, 10.9);
INSERT INTO menuler VALUES (1, 'Sütlü Yulaf', 'hazir'), (2, 'Kahvaltım', 'kullanici');
INSERT INTO menu_ogeleri VALUES (1, 1, 7, 100), (2, 2, 7, 50);
INSERT INTO gunluk_kayitlar VALUES (1, '2026-12-01');
INSERT INTO gunluk_kayit_ogeleri VALUES (1, 1, 7, 120), (2, 1, 8, 50);
INSERT INTO kullanici_hedefleri VALUES (1, 2000, 200, 150, 60);
INSERT INTO olcumler VALUES (1, '2026-12-01', 'erkek', 72.5, 85, 38, NULL);
INSERT INTO kullanici_ayarlari VALUES (1, 178);
PRAGMA user_version = 1;
''');
}

void main() {
  tearDown(() => database.close());

  test('eski sürümden geçişte kullanıcı verisi korunur', () async {
    testVeritabaniAc(hazirla: surum1);
    await veriyiYukle();

    final gunluk = await gunlukOgeleriGetir('2026-12-01');
    expect(gunluk.map((k) => (k.$2.id, k.$2.isim, k.$1.miktar)),
        [(7, 'Muz', 120.0), (8, 'Listeden Çıkan Besin', 50.0)]);
    expect(gunluk.first.$2.kod, 'muz');
    expect(gunluk.first.$2.kalori, 89);

    // İsmi değişen besin eski satırıyla eşleşir, kopyası oluşmaz.
    final but = (await besinleriAra('Tavuk But, Derili, Pişmiş')).first;
    expect((but.id, but.kod), (9, 'tavuk_but_pismis'));

    expect((await hedefGetir())!.kalori, 2000);
    expect((await enSonOlcumGetir())!.kilo, 72.5);
    expect(await boyGetir(), 178);
    // Eski ölçüm kullanıcının kendisine ait sayılır, o zamanki boyu alır.
    final olcum = (await olcumGecmisiGetir()).single;
    expect((olcum.kisi, olcum.boy, olcum.bel), ('', 178.0, 85.0));
    // Aynı güne başkasının ölçümü girilebilir.
    await olcumKaydet(tarih: '2026-12-01', kisi: 'Annem', cinsiyet: 'kadin', kilo: 60);
    expect(await olcumGecmisiGetir(), hasLength(1));

    final menum = await kullaniciMenulerini();
    expect(menum.single.menuAdi, 'Kahvaltım');
    expect((await menuOgeleriGetir(menum.single.id)).single.$1.miktar, 50);

    expect(await hazirMenuleriListele(), hasLength((json.decode(menuJson()) as List).length));
    // Listeden çıkan besin geçmişte durur ama aramada çıkmaz.
    expect(await besinleriAra('listeden çıkan'), isEmpty);
  });

  test('sürüm 2 veritabanına marka ve porsiyon sütunları eklenir', () async {
    testVeritabaniAc(hazirla: (db) {
      surum1(db);
      db.execute('''
ALTER TABLE besinler ADD COLUMN kod TEXT;
ALTER TABLE besinler ADD COLUMN kaynak TEXT;
ALTER TABLE besinler ADD COLUMN kaynak_id TEXT;
ALTER TABLE besinler ADD COLUMN aktif INTEGER NOT NULL DEFAULT 1;
ALTER TABLE menuler ADD COLUMN kod TEXT;
CREATE TABLE veri_durumlari (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, parmak_izi TEXT NOT NULL);
PRAGMA user_version = 2;
''');
    });
    await veriyiYukle();
    expect((await besinleriAra('dost krema')).first.marka, 'Dost');
    final muz = (await besinleriAra('muz')).first;
    expect(porsiyonlariOku(muz).first, (ad: 'küçük boy', gram: 101.0));
    expect(await gunlukOgeleriGetir('2026-12-01'), hasLength(2));
    expect((await hazirMenuleriListele()).every((m) => m.kategori != null), isTrue);
  });

  test('ilk kurulum ve değişmeyen veriyle tekrar açılış', () async {
    testVeritabaniAc();
    await veriyiYukle();
    final ilk = await database.select(database.menuler).get();
    await veriyiYukle();
    expect(await database.select(database.menuler).get(), ilk);
    expect(await database.select(database.besinler).get(),
        hasLength((json.decode(besinJson()) as List).length));
  });

  test('JSON değişince isim ve değer güncellenir, id aynı kalır', () async {
    testVeritabaniAc();
    await veriyiYukle();
    final once = (await besinleriAra('muz')).first;
    final veri = json.decode(besinJson()) as List;
    final muz = veri.firstWhere((b) => b['id'] == 'muz') as Map;
    muz['isim'] = 'Yerli Muz';
    muz['kalori'] = 95;
    await VeriYukleyici(database).jsonlaGuncelle(json.encode(veri), menuJson());
    final sonra = (await besinleriAra('yerli muz')).first;
    expect((sonra.id, sonra.kalori), (once.id, 95.0));
  });

  test('hatalı JSON yarım iz bırakmaz', () async {
    testVeritabaniAc();
    final bozuk = json.encode([
      {'id': 'x', 'menu_adi': 'X', 'ogeler': [{'besin_id': 'yok', 'miktar': 1}]},
    ]);
    await expectLater(
        VeriYukleyici(database).jsonlaGuncelle(besinJson(), bozuk), throwsStateError);
    expect(await database.select(database.besinler).get(), isEmpty);
  });
}

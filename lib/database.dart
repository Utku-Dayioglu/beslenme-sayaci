import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io';

part 'database.g.dart';

// ---------------- TABLOLAR ----------------

@DataClassName('Besin')
class Besinler extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get isim => text()();
  RealColumn get kalori => real().nullable()();
  RealColumn get karb => real().nullable()();
  RealColumn get pro => real().nullable()();
  RealColumn get yag => real().nullable()();

  /// besinler.json'daki sabit kimlik. İsim değişse bile aynı kalır.
  TextColumn get kod => text().nullable()();
  TextColumn get kaynak => text().nullable()();
  TextColumn get kaynakId => text().nullable()();

  /// Yalnızca paketli ürünlerde dolu. İsim markayı da içerir: "Dost Krema".
  TextColumn get marka => text().nullable()();

  /// Markalı ürünün markasız karşılığının `kod`'u, örn. "tam_yagli_sut".
  /// Dolu olanlar aramada ayrı satır olmaz, besinin içinde marka diye seçilir.
  TextColumn get ana => text().nullable()();
  TextColumn get kategori => text().nullable()();

  /// Kategorinin alt grubu, örn. Süt Ürünleri ve Yumurta > Peynir.
  TextColumn get tur => text().nullable()();

  /// JSON listesi: [{"ad": "adet", "gram": 50}]. Porsiyonu yoksa boş.
  TextColumn get porsiyonlar => text().nullable()();

  /// JSON'dan çıkarılan besin silinmez (geçmiş kayıtlar bozulmasın), gizlenir.
  BoolColumn get aktif => boolean().withDefault(const Constant(true))();
}

@DataClassName('Menu')
class Menuler extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get menuAdi => text()();
  TextColumn get tur => text().withDefault(const Constant('kullanici'))();

  /// Yalnızca hazır menülerde dolu: menuler.json'daki sabit kimlik.
  TextColumn get kod => text().nullable()();

  /// Yalnızca hazır menülerde dolu, örn. "Makarna".
  TextColumn get kategori => text().nullable()();
}

@DataClassName('MenuOgesi')
class MenuOgeleri extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get menuId => integer().references(Menuler, #id)();
  IntColumn get besinId => integer().references(Besinler, #id)();
  RealColumn get miktar => real()();
}

@DataClassName('GunlukKayit')
class GunlukKayitlar extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get tarih => text().unique()();
}

@DataClassName('GunlukKayitOgesi')
class GunlukKayitOgeleri extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get kayitId => integer().references(GunlukKayitlar, #id)();
  IntColumn get besinId => integer().references(Besinler, #id)();
  RealColumn get miktar => real()();

  /// Menüyle birlikte eklenenlerin ortak numarası, gün içinde benzersiz.
  IntColumn get grup => integer().nullable()();
  TextColumn get menuAdi => text().nullable()();
  RealColumn get porsiyon => real().nullable()();
}

/// Tek satır. Satır varsa giriş adımları tamamlanmıştır.
@DataClassName('Profil')
class Profiller extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get ad => text().nullable()();
}

@DataClassName('KullaniciHedef')
class KullaniciHedefleri extends Table {
  IntColumn get id => integer().autoIncrement()();
  RealColumn get kalori => real()();
  RealColumn get karb => real()();
  RealColumn get pro => real()();
  RealColumn get yag => real()();
}

@DataClassName('Olcum')
class Olcumler extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get tarih => text()();

  /// Ölçümün sahibi. Boşsa uygulamayı kullanan kişi, doluysa başkasının adı.
  TextColumn get kisi => text().withDefault(const Constant(''))();
  TextColumn get cinsiyet => text()();

  /// O günkü boy. Sonradan değişirse eski ölçümlerin sonucu bozulmaz.
  RealColumn get boy => real().nullable()();
  RealColumn get kilo => real()();
  RealColumn get bel => real().nullable()();
  RealColumn get boyun => real().nullable()();
  RealColumn get kalca => real().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {tarih, kisi},
      ];
}

@DataClassName('KullaniciAyar')
class KullaniciAyarlari extends Table {
  IntColumn get id => integer().autoIncrement()();
  RealColumn get boy => real()();
}

/// Tek satır: telefona en son yüklenen JSON verisinin parmak izi.
@DataClassName('VeriDurumu')
class VeriDurumlari extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get parmakIzi => text()();
}

// ---------------- VERİTABANI ----------------

/// Tek satır. `tema`: tema.dart'taki kod, `mod`: dark / light / system.
@DataClassName('TemaAyar')
class TemaAyarlari extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get tema => text()();
  TextColumn get mod => text()();

  /// Tasarim adı: halka / sade / pano.
  TextColumn get tasarim => text().nullable()();
}

@DriftDatabase(tables: [
  Besinler,
  Menuler,
  MenuOgeleri,
  GunlukKayitlar,
  GunlukKayitOgeleri,
  KullaniciHedefleri,
  Olcumler,
  KullaniciAyarlari,
  TemaAyarlari,
  Profiller,
  VeriDurumlari,
])
class AppDatabase extends _$AppDatabase {
  /// Testlerde bellek içi veritabanı verilebilir.
  AppDatabase([QueryExecutor? baglanti]) : super(baglanti ?? _openConnection());

  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, eski, yeni) async {
          if (eski < 2) {
            await m.addColumn(besinler, besinler.kod);
            await m.addColumn(besinler, besinler.kaynak);
            await m.addColumn(besinler, besinler.kaynakId);
            await m.addColumn(besinler, besinler.aktif);
            await m.addColumn(menuler, menuler.kod);
            await m.createTable(veriDurumlari);
          }
          if (eski < 3) {
            await m.addColumn(besinler, besinler.marka);
          }
          if (eski < 4) {
            await m.addColumn(besinler, besinler.porsiyonlar);
          }
          if (eski < 5) {
            await m.addColumn(menuler, menuler.kategori);
          }
          if (eski < 6) {
            await m.createTable(temaAyarlari);
          } else if (eski < 7) {
            await m.addColumn(temaAyarlari, temaAyarlari.tasarim);
          }
          if (eski < 8) {
            await m.addColumn(gunlukKayitOgeleri, gunlukKayitOgeleri.grup);
            await m.addColumn(gunlukKayitOgeleri, gunlukKayitOgeleri.menuAdi);
            await m.addColumn(gunlukKayitOgeleri, gunlukKayitOgeleri.porsiyon);
            await m.createTable(profiller);
          }
          if (eski < 9) {
            await m.addColumn(besinler, besinler.ana);
            await m.addColumn(besinler, besinler.kategori);
          }
          if (eski < 10) await m.addColumn(besinler, besinler.tur);
          if (eski < 11) {
            // `tarih` artık tek başına benzersiz değil, tablo yeniden kurulur.
            await m.alterTable(TableMigration(olcumler, columnTransformer: {
              olcumler.kisi: const Constant(''),
              olcumler.boy: const CustomExpression<double>(
                  '(SELECT boy FROM kullanici_ayarlari LIMIT 1)'),
            }));
          }
        },
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'besinler.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
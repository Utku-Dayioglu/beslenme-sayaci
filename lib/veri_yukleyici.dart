import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'database.dart';

/// `assets/besinler.json` ve `assets/menuler.json` dosyalarını veritabanına
/// işler. Dosyalar değişmediyse hiçbir şey yapmaz. Değiştiyse besinleri `id`
/// üzerinden günceller; günlük kayıtlara, kullanıcı menülerine, hedeflere ve
/// ölçümlere dokunmaz.
class VeriYukleyici {
  final AppDatabase db;

  VeriYukleyici(this.db);

  Future<void> guncelle() async {
    await jsonlaGuncelle(
      await rootBundle.loadString('assets/besinler.json'),
      await rootBundle.loadString('assets/menuler.json'),
    );
  }

  Future<void> jsonlaGuncelle(String besinJson, String menuJson) async {
    final yeniIz = _parmakIzi('$besinJson\n$menuJson');
    final durum = await db.select(db.veriDurumlari).getSingleOrNull();
    if (durum?.parmakIzi == yeniIz) return;

    // Yarıda kesilirse hiçbir değişiklik kalmasın diye tek transaction.
    await db.transaction(() async {
      final besinIdleri = await _besinleriIsle(json.decode(besinJson) as List);
      await _menuleriIsle(json.decode(menuJson) as List, besinIdleri);
      await db.delete(db.veriDurumlari).go();
      await db
          .into(db.veriDurumlari)
          .insert(VeriDurumlariCompanion.insert(parmakIzi: yeniIz));
    });
  }

  /// JSON kimliği -> veritabanı id'si döndürür.
  Future<Map<String, int>> _besinleriIsle(List<dynamic> veri) async {
    final mevcutlar = await db.select(db.besinler).get();
    final kodIle = {
      for (final b in mevcutlar)
        if (b.kod != null) b.kod!: b.id,
    };
    // Eski sürümden gelen satırların kodu yok, ilk seferde isimle bulunur.
    final isimIle = {
      for (final b in mevcutlar)
        if (b.kod == null) b.isim: b.id,
    };

    final sonuc = <String, int>{};
    for (final urun in veri) {
      final kod = urun['id'] as String;
      final satir = BesinlerCompanion(
        kod: Value(kod),
        isim: Value(urun['isim'] as String),
        marka: Value(urun['marka'] as String?),
        ana: Value(urun['ana'] as String?),
        kategori: Value(urun['kategori'] as String?),
        tur: Value(urun['tur'] as String?),
        porsiyonlar: Value(urun['porsiyonlar'] == null
            ? null
            : json.encode(urun['porsiyonlar'])),
        kalori: Value((urun['kalori'] as num).toDouble()),
        karb: Value((urun['karb'] as num).toDouble()),
        pro: Value((urun['pro'] as num).toDouble()),
        yag: Value((urun['yag'] as num).toDouble()),
        kaynak: Value(urun['kaynak'] as String),
        kaynakId: Value(urun['kaynak_id'] as String?),
        aktif: const Value(true),
      );
      final eskiId = kodIle[kod] ??
          isimIle[urun['isim']] ??
          isimIle[urun['eski_isim']];
      if (eskiId == null) {
        sonuc[kod] = await db.into(db.besinler).insert(satir);
      } else {
        await (db.update(db.besinler)..where((b) => b.id.equals(eskiId)))
            .write(satir);
        sonuc[kod] = eskiId;
      }
    }

    final kalanlar = sonuc.values.toSet();
    for (final b in mevcutlar) {
      if (b.aktif && !kalanlar.contains(b.id)) {
        await (db.update(db.besinler)..where((x) => x.id.equals(b.id)))
            .write(const BesinlerCompanion(aktif: Value(false)));
      }
    }
    return sonuc;
  }

  Future<void> _menuleriIsle(
    List<dynamic> veri,
    Map<String, int> besinIdleri,
  ) async {
    final mevcutlar = await (db.select(db.menuler)
          ..where((m) => m.tur.equals('hazir')))
        .get();
    final isimler = {for (final menu in veri) menu['menu_adi'] as String};

    // Hazır menüler baştan yazılır. Kullanıcının kopyaları ayrı menüdür.
    for (final m in mevcutlar) {
      final jsondanGelmis = m.kod != null || isimler.contains(m.menuAdi);
      if (!jsondanGelmis) continue;
      await (db.delete(db.menuOgeleri)..where((o) => o.menuId.equals(m.id)))
          .go();
      await (db.delete(db.menuler)..where((x) => x.id.equals(m.id))).go();
    }

    for (final menu in veri) {
      final menuId = await db.into(db.menuler).insert(
            MenulerCompanion.insert(
              menuAdi: menu['menu_adi'] as String,
              tur: const Value('hazir'),
              kod: Value(menu['id'] as String),
              kategori: Value(menu['kategori'] as String?),
            ),
          );
      for (final oge in menu['ogeler']) {
        final besinId = besinIdleri[oge['besin_id']];
        if (besinId == null) {
          throw StateError('menuler.json: ${oge['besin_id']} bulunamadı');
        }
        await db.into(db.menuOgeleri).insert(
              MenuOgeleriCompanion.insert(
                menuId: menuId,
                besinId: besinId,
                miktar: (oge['miktar'] as num).toDouble(),
              ),
            );
      }
    }
  }

  /// FNV-1a. Dart'ın hashCode'u sürümler arasında sabit olmadığı için.
  static String _parmakIzi(String metin) {
    var h = 0x811c9dc5;
    for (final bayt in utf8.encode(metin)) {
      h = ((h ^ bayt) * 0x01000193) & 0xffffffff;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }
}

import 'dart:convert';
import 'package:drift/drift.dart' hide Column;
import 'dart:math';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'database.dart';
import 'main.dart';

double _log10(double x) => (x <= 0) ? 0 : (x.isNaN ? 0 : (log(x) / log(10)));

// ---------------- SAYI GİRİŞİ ----------------

/// "72,5" ve "72.5" yazımlarının ikisini de kabul eder.
double? sayiOku(String metin) =>
    double.tryParse(metin.trim().replaceAll(',', '.'));

typedef Porsiyon = ({String ad, double gram});

List<Porsiyon> porsiyonlariOku(Besin besin) => [
      for (final p in json.decode(besin.porsiyonlar ?? '[]') as List)
        (ad: p['ad'] as String, gram: (p['gram'] as num).toDouble()),
    ];

/// Tariflerde kullanılan birim: sıvıda ml, sarımsakta diş, yumurtada boy.
/// Null ise gram.
Porsiyon? varsayilanBirim(Besin besin) {
  for (final p in json.decode(besin.porsiyonlar ?? '[]') as List) {
    if (p['varsayilan'] == true) {
      return (ad: p['ad'] as String, gram: (p['gram'] as num).toDouble());
    }
  }
  return null;
}

/// Sıvıların ml birimi, sıvı değilse null.
Porsiyon? mlBirimi(Besin besin) =>
    porsiyonlariOku(besin).where((p) => p.ad == 'ml').firstOrNull;

/// Seçilebilecek birimler, null gramdır. Sıvılarda gram yerine ml var.
List<Porsiyon?> birimSecenekleri(Besin besin) =>
    [if (mlBirimi(besin) == null) null, ...porsiyonlariOku(besin)];

/// "52 g", sıvıda "200 ml".
String miktarYaz(Besin besin, double gram) {
  final ml = mlBirimi(besin);
  return ml == null ? '${sayiYaz(gram)} g' : '${sayiYaz(gram / ml.gram)} ml';
}

/// Miktar kutusunun metni. Adetlerde "0,25" gibi iki hane görünebilir.
String birimleYaz(double gram, Porsiyon? birim) {
  final miktar = gram / (birim?.gram ?? 1);
  if (birim == null || birim.ad == 'ml') return sayiYaz(miktar);
  return miktar.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',');
}

/// Tarifteki yazılış: "200 g", "100 ml", "2 adet, M boy (104 g)".
String tarifMiktari(Besin besin, double gram) {
  final birim = varsayilanBirim(besin);
  if (birim == null || birim.ad == 'ml') return miktarYaz(besin, gram);
  final ad = birim.ad.endsWith(' boy') ? 'adet, ${birim.ad}' : birim.ad;
  return '${birimleYaz(gram, birim)} $ad (${sayiYaz(gram)} g)';
}

/// Kutudaki miktarı grama çevirir. Birim null ise miktar zaten gramdır.
double? miktarGrama(String metin, Porsiyon? birim) {
  final miktar = sayiOku(metin);
  return miktar == null ? null : miktar * (birim?.gram ?? 1);
}

/// Kutulara yazarken küsuratı kaybetmez: 72 -> "72", 72.5 -> "72,5".
String sayiYaz(double sayi) {
  final metin = sayi.toStringAsFixed(1);
  return metin.endsWith('.0')
      ? metin.substring(0, metin.length - 2)
      : metin.replaceAll('.', ',');
}

// ---------------- SEKMELERE HABER ----------------

/// IndexedStack sekmeleri açık tuttuğu için, başka sekmede yapılan değişikliği
/// ilgili ekran bu bildirimlerle öğrenir.
final hedefDegisti = ValueNotifier<int>(0);
final menulerDegisti = ValueNotifier<int>(0);
final gunlukDegisti = ValueNotifier<int>(0);
final olcumDegisti = ValueNotifier<int>(0);

// ---------------- PROFİL ----------------

/// `hazir` false ise uygulama giriş adımlarıyla açılır.
final profil = ValueNotifier<({bool hazir, String? ad})>((hazir: true, ad: null));

Future<void> profilYukle() async {
  final p = await database.select(database.profiller).getSingleOrNull();
  profil.value = (hazir: p != null, ad: p?.ad);
}

Future<void> profilKaydet(String ad) async {
  final temiz = ad.trim().isEmpty ? null : ad.trim();
  await database.into(database.profiller).insertOnConflictUpdate(Profil(id: 1, ad: temiz));
  profil.value = (hazir: true, ad: temiz);
}

// ---------------- BESİN DEĞERİ ----------------

/// [gram] kadar besinin kalori ve makroları.
Map<String, double> besinDegeri(Besin b, double gram) => {
      'kalori': (b.kalori ?? 0) * gram / 100,
      'karb': (b.karb ?? 0) * gram / 100,
      'pro': (b.pro ?? 0) * gram / 100,
      'yag': (b.yag ?? 0) * gram / 100,
    };

Map<String, double> degerleriTopla(Iterable<Map<String, double>> degerler) {
  final t = {'kalori': 0.0, 'karb': 0.0, 'pro': 0.0, 'yag': 0.0};
  for (final d in degerler) {
    d.forEach((ad, x) => t[ad] = t[ad]! + x);
  }
  return t;
}

// ---------------- MENÜLER ----------------

Future<List<Menu>> hazirMenuleriListele() {
  return (database.select(database.menuler)..where((m) => m.tur.equals('hazir'))).get();
}

Future<List<Menu>> kullaniciMenulerini() {
  return (database.select(database.menuler)..where((m) => m.tur.equals('kullanici'))).get();
}

Future<List<(MenuOgesi, Besin)>> menuOgeleriGetir(int menuId) async {
  final sorgu = database.select(database.menuOgeleri).join([
    innerJoin(database.besinler, database.besinler.id.equalsExp(database.menuOgeleri.besinId)),
  ])
    ..where(database.menuOgeleri.menuId.equals(menuId));

  final sonuc = await sorgu.get();
  return sonuc.map((satir) {
    final oge = satir.readTable(database.menuOgeleri);
    final besin = satir.readTable(database.besinler);
    return (oge, besin);
  }).toList();
}

Future<Menu> menuOlustur(String isim, {String tur = 'kullanici'}) async {
  final id = await database.into(database.menuler).insert(
        MenulerCompanion.insert(menuAdi: isim, tur: Value(tur)),
      );
  menulerDegisti.value++;
  return (database.select(database.menuler)..where((m) => m.id.equals(id))).getSingle();
}

Future<void> menuyeBesinEkle(int menuId, int besinId, double miktar) async {
  await database.into(database.menuOgeleri).insert(
        MenuOgeleriCompanion.insert(menuId: menuId, besinId: besinId, miktar: miktar),
      );
  menulerDegisti.value++;
}

Future<void> menuOgesiGuncelle(int ogeId, double miktar) async {
  await (database.update(database.menuOgeleri)..where((o) => o.id.equals(ogeId)))
      .write(MenuOgeleriCompanion(miktar: Value(miktar)));
  menulerDegisti.value++;
}

Future<void> menuAdiDegistir(int menuId, String isim) async {
  await (database.update(database.menuler)..where((m) => m.id.equals(menuId)))
      .write(MenulerCompanion(menuAdi: Value(isim)));
  menulerDegisti.value++;
}

Future<void> menudenBesinCikar(int ogeId) async {
  await (database.delete(database.menuOgeleri)..where((o) => o.id.equals(ogeId))).go();
  menulerDegisti.value++;
}

Future<void> menuSil(int menuId) async {
  await (database.delete(database.menuOgeleri)..where((o) => o.menuId.equals(menuId))).go();
  await (database.delete(database.menuler)..where((m) => m.id.equals(menuId))).go();
  menulerDegisti.value++;
}

typedef MenuOzeti = ({double kalori, double pro, List<String> malzemeler});

/// Menü id'si -> bir porsiyonun kalorisi, proteini ve malzemeleri.
/// Boş menüler listede yoktur.
Future<Map<int, MenuOzeti>> menuToplamlari() async {
  final satirlar = await (database.select(database.menuOgeleri).join([
    innerJoin(database.besinler, database.besinler.id.equalsExp(database.menuOgeleri.besinId)),
  ])
        ..orderBy([OrderingTerm.asc(database.menuOgeleri.id)]))
      .get();
  final sonuc = <int, MenuOzeti>{};
  for (final s in satirlar) {
    final oge = s.readTable(database.menuOgeleri);
    final besin = s.readTable(database.besinler);
    final onceki = sonuc[oge.menuId] ?? (kalori: 0.0, pro: 0.0, malzemeler: <String>[]);
    sonuc[oge.menuId] = (
      kalori: onceki.kalori + (besin.kalori ?? 0) * oge.miktar / 100,
      pro: onceki.pro + (besin.pro ?? 0) * oge.miktar / 100,
      // "Makarna, Çiğ" listede yalnızca "Makarna" görünür.
      malzemeler: onceki.malzemeler..add(besin.isim.split(',').first),
    );
  }
  return sonuc;
}

/// Verilen besin id'si ve gramlarla kullanıcı menüsü oluşturur.
Future<Menu> menuKaydet(String isim, List<(int, double)> ogeler) async {
  final menu = await menuOlustur(isim);
  for (final (besinId, gram) in ogeler) {
    await menuyeBesinEkle(menu.id, besinId, gram);
  }
  return menu;
}

bool menuUyuyorMu(Menu menu, String arama) {
  final ad = aramaMetni(menu.menuAdi);
  return aramaMetni(arama).split(' ').every(ad.contains);
}

// ---------------- ARAMA ----------------

/// Büyük/küçük harf ve Türkçe harf farkını kaldırır: "Çay" ve "cay" aynı olur.
/// SQLite'ın LIKE'ı Ç/ç, Ü/ü gibi harfleri eşleştirmediği için gerekli.
String aramaMetni(String metin) {
  const harfler = {
    'I': 'i', 'İ': 'i', 'ı': 'i', 'Ç': 'c', 'ç': 'c', 'Ğ': 'g', 'ğ': 'g',
    'Ö': 'o', 'ö': 'o', 'Ş': 's', 'ş': 's', 'Ü': 'u', 'ü': 'u',
    'é': 'e', "'": '', '’': '',
  };
  return metin.split('').map((h) => harfler[h] ?? h).join().toLowerCase().trim();
}

final _kelimeAyirici = RegExp(r'[^a-z0-9%]+');

/// Küçük puan daha iyi eşleşme, null eşleşme yok demektir.
int? _aramaPuani(String isim, String? marka, String anahtar) {
  final sadeIsim = aramaMetni(isim);
  if (sadeIsim == anahtar) return 0;
  final isimKelimeleri = sadeIsim.split(_kelimeAyirici);

  var puan = 0;
  final aranan = anahtar.split(_kelimeAyirici).where((k) => k.isNotEmpty);
  if (aranan.isEmpty) return null;
  for (final kelime in aranan) {
    // Yumuşama: "ekmek" yazınca "Çavdar Ekmeği" de bulunsun.
    final yumusak = kelime.length > 2 && kelime.endsWith('k')
        ? '${kelime.substring(0, kelime.length - 1)}g'
        : kelime;
    if (isimKelimeleri.contains(kelime)) {
      puan += 1;
    } else if (isimKelimeleri
        .any((k) => k.startsWith(kelime) || k.startsWith(yumusak))) {
      puan += 2;
    } else if (kelime.length > 2 &&
        (sadeIsim.contains(kelime) || sadeIsim.contains(yumusak))) {
      puan += 10;
    } else {
      return null;
    }
  }
  // Eşit puanda, yazılanla başlayan isim öne geçer: "çay" -> "Çay, Siyah".
  // Marka tam yazılmadıysa markasız besin önce gelir. Tam kelime aranır,
  // yoksa "süt" yazınca Sütaş öne geçerdi.
  final markaArandi = marka == null ||
      aramaMetni(marka)
          .split(_kelimeAyirici)
          .any(aranan.contains);
  return puan * 2 -
      (sadeIsim.startsWith(anahtar) ? 1 : 0) +
      (markaArandi ? 0 : 2);
}

/// Yazılan her kelimeyi içeren besinler, en iyi eşleşme önce. Markasız
/// karşılığı da bulunan markalı ürün listeye girmez, o besinin içinde seçilir:
/// "süt" yalnızca Tam Yağlı Süt'ü, "sütaş süt" Sütaş'ınkini gösterir.
Future<List<Besin>> besinleriAra(String anahtar, {int limit = 60}) async {
  final sade = aramaMetni(anahtar);
  if (sade.isEmpty) return [];

  final hepsi = await (database.select(database.besinler)
        ..where((b) => b.aktif.equals(true)))
      .get();
  final bulunanlar = <(int, Besin)>[
    for (final b in hepsi)
      if (_aramaPuani(b.isim, b.marka, sade) case final puan?) (puan, b),
  ]..sort((x, y) {
      final fark = x.$1.compareTo(y.$1);
      if (fark != 0) return fark;
      final uzunluk = x.$2.isim.length.compareTo(y.$2.isim.length);
      return uzunluk != 0 ? uzunluk : x.$2.isim.compareTo(y.$2.isim);
    });
  return _markalariTopla([for (final k in bulunanlar) k.$2]).take(limit).toList();
}

Iterable<Besin> _markalariTopla(List<Besin> besinler) {
  final kodlar = {for (final b in besinler) b.kod};
  return besinler.where((b) => b.ana == null || !kodlar.contains(b.ana));
}

/// Kategori adı -> besinleri. Markasızlar önce, ikisi de alfabetik.
Future<Map<String, List<Besin>>> besinKategorileri() async {
  final hepsi = await (database.select(database.besinler)
        ..where((b) => b.aktif.equals(true) & b.kategori.isNotNull()))
      .get();
  final anahtar = {for (final b in hepsi) b.id: aramaMetni(b.isim)};
  final sonuc = <String, List<Besin>>{for (final ad in besinKategoriAdlari) ad: []};
  for (final b in _markalariTopla(hepsi)) {
    sonuc.putIfAbsent(b.kategori!, () => []).add(b);
  }
  for (final liste in sonuc.values) {
    liste.sort((x, y) {
      if ((x.marka == null) != (y.marka == null)) return x.marka == null ? -1 : 1;
      return anahtar[x.id]!.compareTo(anahtar[y.id]!);
    });
  }
  return sonuc..removeWhere((_, liste) => liste.isEmpty);
}

/// Besin kategorileri ve alt türleri, ekrandaki sırayla.
const besinTurleri = {
  'Et ve Tavuk': [
    'Tavuk',
    'Hindi',
    'Dana',
    'Kuzu',
    'Köfte ve Döner',
    'Şarküteri',
    'Paneli Ürünler',
  ],
  'Balık': [
    'Balık',
    'Deniz Ürünleri',
    'Hazır ve Konserve',
  ],
  'Süt Ürünleri ve Yumurta': [
    'Yumurta',
    'Süt',
    'Yoğurt',
    'Peynir',
    'Dilimli ve Krem Peynir',
    'Kefir ve Ayran',
    'Krema ve Kaymak',
    'Aromalı Süt',
    'Proteinli Süt',
  ],
  'Ekmek ve Tahıl': [
    'Ekmek ve Börek',
    'Pilavlık',
    'Makarna',
    'Kahvaltılık',
    'Un ve Hamur',
  ],
  'Sebze': [
    'Domates, Biber ve Diğer',
    'Patates, Soğan ve Kökler',
    'Yeşillik',
    'Lahana ve Mantar',
  ],
  'Meyve': [
    'Mevsim Meyveleri',
    'Narenciye',
    'Tropikal',
    'Kuru Meyve',
  ],
  'Bakliyat ve Kuruyemiş': [
    'Bakliyat',
    'Kuruyemiş',
    'Tohum ve Ezme',
  ],
  'Yağ, Sos ve Baharat': [
    'Yağ',
    'Sos',
    'Baharat',
  ],
  'Atıştırmalık ve Tatlı': [
    'Çikolata',
    'Gofret',
    'Bar',
    'Bisküvi',
    'Kremalı Bisküvi',
    'Kek',
    'Kraker',
    'Cips',
    'Tatlı',
    'Dondurma',
    'Bal, Krema ve Şeker',
  ],
  'İçecek': [
    'Su ve Geleneksel',
    'Kahve ve Çay',
    'Gazlı İçecek',
    'Meyve Suyu',
    'Soğuk İçecek',
    'Soğuk Çay',
    'Milkshake',
  ],
  'Hazır Yemek': [
    'Çorba',
    'Burger ve Dürüm',
    'Pizza ve Pide',
    'Börek ve Mantı',
    'Diğer Yemekler',
  ],
};

final besinKategoriAdlari = besinTurleri.keys.toList();

/// Markasız besinin `kod`'u -> kaç farklı markası var.
Future<Map<String, int>> markaSayilari() async {
  final markalilar = await (database.select(database.besinler)
        ..where((b) => b.aktif.equals(true) & b.ana.isNotNull()))
      .get();
  final sonuc = <String, Set<String?>>{};
  for (final b in markalilar) {
    sonuc.putIfAbsent(b.ana!, () => {}).add(b.marka);
  }
  return sonuc.map((kod, markalar) => MapEntry(kod, markalar.length));
}

/// Besinin markasızı ve bütün markaları, markasız önce. Markası yoksa boş.
Future<List<Besin>> markaSecenekleri(Besin besin) async {
  final ana = besin.ana ?? besin.kod;
  if (ana == null) return [];
  final grup = await (database.select(database.besinler)
        ..where((b) => b.aktif.equals(true) & (b.kod.equals(ana) | b.ana.equals(ana))))
      .get();
  if (grup.length < 2) return [];
  return grup
    ..sort((x, y) {
      if ((x.ana == null) != (y.ana == null)) return x.ana == null ? -1 : 1;
      return aramaMetni(x.isim).compareTo(aramaMetni(y.isim));
    });
}

/// Günlüğe tek başına en son eklenen farklı besinler.
Future<List<Besin>> sonBesinler(int adet) async {
  final satirlar = await database.customSelect(
    'SELECT o.besin_id AS id, MAX(o.id) AS son FROM gunluk_kayit_ogeleri o '
    'JOIN besinler b ON b.id = o.besin_id '
    'WHERE o.menu_adi IS NULL AND b.aktif = 1 GROUP BY o.besin_id ORDER BY son DESC LIMIT ?',
    variables: [Variable.withInt(adet)],
  ).get();
  final idler = [for (final x in satirlar) x.read<int>('id')];
  final besinler = await (database.select(database.besinler)..where((b) => b.id.isIn(idler))).get();
  return besinler..sort((x, y) => idler.indexOf(x.id).compareTo(idler.indexOf(y.id)));
}

Future<void> gunlukOgeGuncelleGram(int ogeId, double yeniMiktar) async {
  await (database.update(database.gunlukKayitOgeleri)..where((o) => o.id.equals(ogeId))).write(
    GunlukKayitOgeleriCompanion(miktar: Value(yeniMiktar)),
  );
}

// ---------------- GÜNLÜK TAKİP ----------------

String tarihKodu(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Future<GunlukKayit> gunlukKaydiGetirYaDaOlustur(String tarih) async {
  final mevcut = await (database.select(database.gunlukKayitlar)..where((k) => k.tarih.equals(tarih))).getSingleOrNull();
  if (mevcut != null) return mevcut;

  final id = await database.into(database.gunlukKayitlar).insert(
        GunlukKayitlarCompanion.insert(tarih: tarih),
      );
  return (database.select(database.gunlukKayitlar)..where((k) => k.id.equals(id))).getSingle();
}

Future<void> gunlugeBesinEkle(String tarih, int besinId, double miktar) async {
  final kayit = await gunlukKaydiGetirYaDaOlustur(tarih);
  await database.into(database.gunlukKayitOgeleri).insert(
        GunlukKayitOgeleriCompanion.insert(kayitId: kayit.id, besinId: besinId, miktar: miktar),
      );
}

typedef MenuEklemeSonucu = ({double porsiyon, Future<void> Function() geriAl});

/// Menüyü o güne ekler. Aynı menü o gün zaten varsa yeni başlık açmaz,
/// porsiyonunu artırır. Dönen `porsiyon` o günkü son porsiyondur.
Future<MenuEklemeSonucu> gunlugeMenuEkle(
  String tarih,
  String menuAdi,
  double porsiyon,
  List<(int, double)> ogeler,
) async {
  final tablo = database.gunlukKayitOgeleri;
  final sonuc = await database.transaction(() async {
    final kayit = await gunlukKaydiGetirYaDaOlustur(tarih);
    final gununkiler = await (database.select(tablo)
          ..where((o) => o.kayitId.equals(kayit.id))
          ..orderBy([(o) => OrderingTerm.asc(o.id)]))
        .get();

    // Adı aynı, içeriği bambaşka bir menüyle birleştirme.
    final yeniIdler = {for (final (id, _) in ogeler) id};
    final gruplar = <int, List<GunlukKayitOgesi>>{};
    for (final o in gununkiler) {
      if (o.grup != null && o.menuAdi == menuAdi) gruplar.putIfAbsent(o.grup!, () => []).add(o);
    }
    gruplar.removeWhere((_, liste) {
      final eski = {for (final o in liste) o.besinId};
      return !eski.containsAll(yeniIdler) && !yeniIdler.containsAll(eski);
    });

    final onceki = [for (final g in gruplar.values) ...g];
    final grup = gruplar.isEmpty
        ? gununkiler.fold(0, (b, o) => (o.grup ?? 0) > b ? o.grup! : b) + 1
        : gruplar.keys.first;
    final toplamPorsiyon =
        gruplar.values.fold(porsiyon, (t, g) => t + (g.first.porsiyon ?? 1));

    // İlk grubun satırları kalır, ötekiler ve yeni miktarlar üstüne eklenir.
    final kalan = gruplar.isEmpty ? <GunlukKayitOgesi>[] : gruplar.values.first;
    final miktarlar = {for (final o in kalan) o.id: o.miktar};
    final eklenecek = <(int, double)>[];
    void kat(List<(int, double)> parca) {
      final kullanilan = <int>{};
      for (final (besinId, gram) in parca) {
        final hedef = kalan
            .where((o) => o.besinId == besinId && !kullanilan.contains(o.id))
            .firstOrNull;
        if (hedef == null) {
          eklenecek.add((besinId, gram));
        } else {
          kullanilan.add(hedef.id);
          miktarlar[hedef.id] = miktarlar[hedef.id]! + gram;
        }
      }
    }

    for (final g in gruplar.values.skip(1)) {
      kat([for (final o in g) (o.besinId, o.miktar)]);
      await (database.delete(tablo)..where((x) => x.id.isIn([for (final o in g) o.id]))).go();
    }
    kat(ogeler);

    for (final o in kalan) {
      await (database.update(tablo)..where((x) => x.id.equals(o.id))).write(
        GunlukKayitOgeleriCompanion(
          miktar: Value(miktarlar[o.id]!),
          porsiyon: Value(toplamPorsiyon),
        ),
      );
    }
    for (final (besinId, gram) in eklenecek) {
      await database.into(tablo).insert(
            GunlukKayitOgeleriCompanion.insert(
              kayitId: kayit.id,
              besinId: besinId,
              miktar: gram,
              grup: Value(grup),
              menuAdi: Value(menuAdi),
              porsiyon: Value(toplamPorsiyon),
            ),
          );
    }
    return (kayitId: kayit.id, grup: grup, onceki: onceki, porsiyon: toplamPorsiyon);
  });
  gunlukDegisti.value++;

  return (
    porsiyon: sonuc.porsiyon,
    geriAl: () async {
      await database.transaction(() async {
        await (database.delete(tablo)
              ..where((o) => o.kayitId.equals(sonuc.kayitId) & o.grup.equals(sonuc.grup)))
            .go();
        await database.batch((b) => b.insertAll(tablo, sonuc.onceki));
      });
      gunlukDegisti.value++;
    },
  );
}

/// Menü adı -> o günkü porsiyonu.
Future<Map<String, double>> gunlukMenuPorsiyonlari(String tarih) async {
  final sonuc = <String, double>{};
  final gorulen = <int>{};
  for (final (o, _) in await gunlukOgeleriGetir(tarih)) {
    if (o.menuAdi == null || !gorulen.add(o.grup!)) continue;
    sonuc[o.menuAdi!] = (sonuc[o.menuAdi!] ?? 0) + (o.porsiyon ?? 1);
  }
  return sonuc;
}

/// Günlükteki menünün porsiyonunu ayarlar, 0 olursa menüyü siler.
Future<void> gunlukMenuPorsiyonAyarla(String tarih, String menuAdi, double yeni) async {
  final gruplar = <int, List<GunlukKayitOgesi>>{};
  for (final (o, _) in await gunlukOgeleriGetir(tarih)) {
    if (o.grup != null && o.menuAdi == menuAdi) gruplar.putIfAbsent(o.grup!, () => []).add(o);
  }
  if (gruplar.isEmpty) return;
  final son = gruplar.values.last;
  final digerleri = gruplar.values.fold(0.0, (t, g) => t + (g.first.porsiyon ?? 1)) -
      (son.first.porsiyon ?? 1);
  final kalan = yeni - digerleri;
  if (kalan <= 0) {
    await gunluktenCikar([for (final o in son) o.id]);
  } else {
    await gunlukPorsiyonDegistir(son, kalan);
  }
}

/// Günlüğe en son eklenen menülerin adları, en yeni başta.
Future<List<String>> sonMenuAdlari(int adet) async {
  final satirlar = await database.customSelect(
    'SELECT menu_adi, MAX(id) AS son FROM gunluk_kayit_ogeleri '
    'WHERE menu_adi IS NOT NULL GROUP BY menu_adi ORDER BY son DESC LIMIT ?',
    variables: [Variable.withInt(adet)],
  ).get();
  return [for (final x in satirlar) x.read<String>('menu_adi')];
}

Future<void> gunluktenCikar(List<int> idler) async {
  await (database.delete(database.gunlukKayitOgeleri)..where((o) => o.id.isIn(idler))).go();
  gunlukDegisti.value++;
}

/// Silinen kayıtları aynı id'lerle geri yazar.
Future<void> gunlugeGeriKoy(List<GunlukKayitOgesi> ogeler) async {
  await database.batch((b) => b.insertAll(database.gunlukKayitOgeleri, ogeler));
  gunlukDegisti.value++;
}

/// Günlükteki menünün porsiyonunu değiştirir, miktarlar aynı oranda değişir.
Future<void> gunlukPorsiyonDegistir(List<GunlukKayitOgesi> ogeler, double yeni) async {
  await database.transaction(() async {
    for (final o in ogeler) {
      await (database.update(database.gunlukKayitOgeleri)..where((x) => x.id.equals(o.id))).write(
        GunlukKayitOgeleriCompanion(
          miktar: Value(o.miktar * yeni / (o.porsiyon ?? 1)),
          porsiyon: Value(yeni),
        ),
      );
    }
  });
  gunlukDegisti.value++;
}

Future<List<(GunlukKayitOgesi, Besin)>> gunlukOgeleriGetir(String tarih) async {
  final kayit = await (database.select(database.gunlukKayitlar)..where((k) => k.tarih.equals(tarih))).getSingleOrNull();
  if (kayit == null) return [];

  final sorgu = database.select(database.gunlukKayitOgeleri).join([
    innerJoin(database.besinler, database.besinler.id.equalsExp(database.gunlukKayitOgeleri.besinId)),
  ])
    ..where(database.gunlukKayitOgeleri.kayitId.equals(kayit.id))
    ..orderBy([OrderingTerm.asc(database.gunlukKayitOgeleri.id)]);

  final sonuc = await sorgu.get();
  return sonuc.map((satir) {
    final oge = satir.readTable(database.gunlukKayitOgeleri);
    final besin = satir.readTable(database.besinler);
    return (oge, besin);
  }).toList();
}

Future<Map<String, double>> gunlukToplamHesapla(String tarih) async {
  final ogeler = await gunlukOgeleriGetir(tarih);
  final toplam = {'kalori': 0.0, 'karb': 0.0, 'pro': 0.0, 'yag': 0.0};
  for (final (oge, besin) in ogeler) {
    toplam['kalori'] = toplam['kalori']! + ((besin.kalori ?? 0) * oge.miktar) / 100;
    toplam['karb'] = toplam['karb']! + ((besin.karb ?? 0) * oge.miktar) / 100;
    toplam['pro'] = toplam['pro']! + ((besin.pro ?? 0) * oge.miktar) / 100;
    toplam['yag'] = toplam['yag']! + ((besin.yag ?? 0) * oge.miktar) / 100;
  }
  return toplam;
}

// ---------------- HEDEF ----------------

Future<KullaniciHedef?> hedefGetir() {
  return database.select(database.kullaniciHedefleri).getSingleOrNull();
}

Future<void> hedefKaydet(double kalori, double karb, double pro, double yag) async {
  final mevcut = await hedefGetir();
  if (mevcut == null) {
    await database.into(database.kullaniciHedefleri).insert(
          KullaniciHedefleriCompanion.insert(kalori: kalori, karb: karb, pro: pro, yag: yag),
        );
  } else {
    await (database.update(database.kullaniciHedefleri)..where((h) => h.id.equals(mevcut.id))).write(
      KullaniciHedefleriCompanion(
        kalori: Value(kalori),
        karb: Value(karb),
        pro: Value(pro),
        yag: Value(yag),
      ),
    );
  }
  hedefDegisti.value++;
}

// ---------------- SERİ / PERFORMANS ----------------

/// Kayıt olan her günün kalori toplamı, tek sorguda.
Future<Map<String, double>> gunlereGoreKalori() async {
  final satirlar = await database.customSelect(
    'SELECT k.tarih AS tarih, SUM(COALESCE(b.kalori, 0) * o.miktar) / 100.0 AS kalori '
    'FROM gunluk_kayitlar k '
    'JOIN gunluk_kayit_ogeleri o ON o.kayit_id = k.id '
    'JOIN besinler b ON b.id = o.besin_id '
    'GROUP BY k.tarih',
  ).get();
  return {
    for (final s in satirlar) s.read<String>('tarih'): s.read<double>('kalori'),
  };
}

/// Hedefe [tolerans] kadar yakın geçen ardışık gün sayısı. Bugün henüz hedefe
/// ulaşmadıysa seri bozulmaz, dünden itibaren sayılır. Bugün hedef aşıldıysa
/// seri biter.
Future<int> gunlukSeriHesapla({double tolerans = 0.2, DateTime? bugun}) async {
  final hedef = await hedefGetir();
  if (hedef == null || hedef.kalori <= 0) return 0;

  final kaloriler = await gunlereGoreKalori();
  var gun = bugun ?? DateTime.now();
  double oran(DateTime d) => (kaloriler[tarihKodu(d)] ?? 0) / hedef.kalori;
  DateTime oncekiGun(DateTime d) => DateTime(d.year, d.month, d.day - 1);

  if (oran(gun) < 1 - tolerans) gun = oncekiGun(gun);

  int seri = 0;
  while ((oran(gun) - 1).abs() <= tolerans) {
    seri += 1;
    gun = oncekiGun(gun);
  }
  return seri;
}

// ---------------- ÖLÇÜM GEÇMİŞİ ----------------

/// Aynı kişinin aynı günkü ölçümünün üzerine yazar. [kisi] boşsa ölçüm
/// uygulamayı kullanan kişinindir.
Future<void> olcumKaydet({
  String? tarih,
  String kisi = '',
  required String cinsiyet,
  required double kilo,
  double? boy,
  double? bel,
  double? boyun,
  double? kalca,
}) async {
  final satir = OlcumlerCompanion.insert(
    tarih: tarih ?? tarihKodu(DateTime.now()),
    kisi: Value(kisi),
    cinsiyet: cinsiyet,
    kilo: kilo,
    boy: Value(boy ?? (kisi.isEmpty ? await boyGetir() : null)),
    bel: Value(bel),
    boyun: Value(boyun),
    kalca: Value(kalca),
  );
  await database.into(database.olcumler).insert(
        satir,
        onConflict: DoUpdate((_) => satir,
            target: [database.olcumler.tarih, database.olcumler.kisi]),
      );
}

Future<Olcum?> enSonOlcumGetir([String kisi = '']) async =>
    (await olcumGecmisiGetir(kisi)).firstOrNull;

/// En yeni ölçüm başta.
Future<List<Olcum>> olcumGecmisiGetir([String kisi = '']) => (database.select(database.olcumler)
      ..where((o) => o.kisi.equals(kisi))
      ..orderBy([(o) => OrderingTerm.desc(o.tarih)]))
    .get();

/// Ölçümü girilen başka kişiler, alfabetik.
Future<List<String>> olcumKisileri() async {
  final hepsi = await database.select(database.olcumler).get();
  return {for (final o in hepsi) if (o.kisi.isNotEmpty) o.kisi}.toList()
    ..sort((x, y) => aramaMetni(x).compareTo(aramaMetni(y)));
}

Future<void> olcumSil(int id) async {
  await (database.delete(database.olcumler)..where((o) => o.id.equals(id))).go();
  olcumDegisti.value++;
}

Future<void> olcumGeriAl(Olcum olcum) async {
  await database.into(database.olcumler).insert(olcum, mode: InsertMode.insertOrIgnore);
  olcumDegisti.value++;
}

// ---------------- VÜCUT YAĞ ORANI (sadece Navy Method) ----------------

class YagOraniSonucu {
  final double? deger;
  final String? eksikSebep;
  YagOraniSonucu({this.deger, this.eksikSebep});
}

YagOraniSonucu vucutYagOraniHesapla(Olcum olcum, double? boy) {
  if (boy == null || boy <= 0) {
    return YagOraniSonucu(eksikSebep: 'Yağ oranı için boy bilgisi gerekir.');
  }
  if (olcum.boyun == null || olcum.bel == null) {
    return YagOraniSonucu(eksikSebep: 'Yağ oranı için bel ve boyun ölçüsü gerekir.');
  }
  if (olcum.cinsiyet == 'kadin' && olcum.kalca == null) {
    return YagOraniSonucu(eksikSebep: 'Kadınlarda yağ oranı hesabı için kalça ölçüsü de gerekir.');
  }

  double yagOrani;
  if (olcum.cinsiyet == 'erkek') {
    final fark = olcum.bel! - olcum.boyun!;
    if (fark <= 0) return YagOraniSonucu(eksikSebep: 'Ölçüler birbiriyle uyuşmuyor, lütfen kontrol edin.');
    final payda = 1.0324 - 0.19077 * _log10(fark) + 0.15456 * _log10(boy);
    yagOrani = 495 / payda - 450;
  } else {
    final fark = olcum.bel! + olcum.kalca! - olcum.boyun!;
    if (fark <= 0) return YagOraniSonucu(eksikSebep: 'Ölçüler birbiriyle uyuşmuyor, lütfen kontrol edin.');
    final payda = 1.29579 - 0.35004 * _log10(fark) + 0.22100 * _log10(boy);
    yagOrani = 495 / payda - 450;
  }

  final minSinir = olcum.cinsiyet == 'erkek' ? 2.0 : 10.0;
  if (yagOrani < minSinir || yagOrani > 60) {
    return YagOraniSonucu(eksikSebep: 'Sonuç güvenilir aralığın dışında, lütfen ölçüleri kontrol edin.');
  }

  return YagOraniSonucu(deger: double.parse(yagOrani.toStringAsFixed(1)));
}

String siniflandirmaGetir(String cinsiyet, double yagOrani) {
  // Her etiketin üst sınırı (dahil değil). Ara değerler (ör. 13,5) boşta kalmaz.
  final sinirlar = cinsiyet == 'erkek'
      ? const [(6, 'Temel yağ düzeyi'), (14, 'Sporcu'), (18, 'Formda'), (25, 'Ortalama')]
      : const [(14, 'Temel yağ düzeyi'), (21, 'Sporcu'), (25, 'Formda'), (32, 'Ortalama')];
  for (final (ust, etiket) in sinirlar) {
    if (yagOrani < ust) return etiket;
  }
  return 'Obezite';
}

double? bkiHesapla(double boyCm, double kiloKg) {
  if (boyCm <= 0 || kiloKg <= 0) return null;
  final boyM = boyCm / 100;
  return double.parse((kiloKg / (boyM * boyM)).toStringAsFixed(1));
}

(double, double)? kiloAraligiHesapla(double boyCm) {
  if (boyCm <= 0) return null;
  final boyM = boyCm / 100;
  final alt = double.parse((18.5 * boyM * boyM).toStringAsFixed(1));
  final ust = double.parse((24.9 * boyM * boyM).toStringAsFixed(1));
  return (alt, ust);
}

// ---------------- KALORİ / MAKRO HESAPLAYICI ----------------

const List<(String, double)> aktiviteDuzeyleri = [
  ('Hareketsiz: masa başı iş, spor yok', 1.2),
  ('Az hareketli: haftada 1-2 gün spor', 1.375),
  ('Orta hareketli: haftada 3-5 gün ağırlık antrenmanı', 1.55),
  ('Çok hareketli: haftada 4-5 gün yoğun spor', 1.725),
  ('Aşırı hareketli: ağır beden işi ya da haftada 5-7 gün çok yoğun antrenman', 1.9),
];

const List<(String, double)> hedefAyarlari = [
  ('Yağ kaybı', -0.20),
  ('Kiloyu koruma', 0.0),
  ('Kas kazanımı', 0.12),
];

Map<String, double> kaloriVeMakroHesapla({
  required double kiloKg,
  required double yagOraniYuzde,
  required double aktiviteCarpani,
  required double hedefAyari,
}) {
  final yagsizKutle = kiloKg * (1 - yagOraniYuzde / 100);
  final bmr = 370 + (21.6 * yagsizKutle);
  final tdee = bmr * aktiviteCarpani;
  final hedefKalori = tdee * (1 + hedefAyari);

  final proteinGram = kiloKg * 2.2;
  final proteinKcal = proteinGram * 4;

  final yagKcal = hedefKalori * 0.25;
  final yagGram = yagKcal / 9;

  final karbKcal = hedefKalori - proteinKcal - yagKcal;
  final karbGram = (karbKcal / 4).clamp(0, double.infinity);

  return {
    'kalori': hedefKalori,
    'pro': proteinGram,
    'yag': yagGram,
    'karb': karbGram.toDouble(),
  };
}

Future<double?> boyGetir() async {
  final sonuc = await database.select(database.kullaniciAyarlari).getSingleOrNull();
  return sonuc?.boy;
}

Future<void> boyKaydet(double boy) async {
  final mevcut = await database.select(database.kullaniciAyarlari).getSingleOrNull();
  if (mevcut == null) {
    await database.into(database.kullaniciAyarlari).insert(
          KullaniciAyarlariCompanion.insert(boy: boy),
        );
  } else {
    await (database.update(database.kullaniciAyarlari)..where((k) => k.id.equals(mevcut.id))).write(
      KullaniciAyarlariCompanion(boy: Value(boy)),
    );
  }
}


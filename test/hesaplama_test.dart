import 'package:beslenme_mobil/main.dart';
import 'package:beslenme_mobil/veri_islemleri.dart';
import 'package:flutter_test/flutter_test.dart';

import 'yardimci.dart';

void main() {
  setUp(() async {
    testVeritabaniAc();
    await veriyiYukle();
  });
  tearDown(() => database.close());

  Future<List<String>> ara(String s) async =>
      (await besinleriAra(s)).map((b) => b.isim).toList();

  test('her besin tam adıyla ilk sırada bulunur', () async {
    for (final b in await database.select(database.besinler).get()) {
      expect((await ara(b.isim)).first, b.isim);
      expect((await ara(aramaMetni(b.isim))).first, b.isim);
    }
  });

  test('arama sıralaması', () async {
    expect((await ara('çay')).first, 'Siyah Çay (Sade)');
    expect((await ara('cilek')).first, 'Çilek');
    expect((await ara('sucuk')).first, 'Sucuk');
    expect((await ara('bal')).first, 'Bal');
    expect((await ara('su')).first, 'Su');
    expect(await ara('ekmek'), containsAll(['Beyaz Ekmek', 'Çavdar Ekmeği']));
    expect(await ara('ekme'), contains('Çavdar Ekmeği'));
    expect(await ara('kuru fasulye'), everyElement(contains('Kuru Fasulye')));
    expect((await ara('et')).first, 'Döner (Et)');
    expect(await ara('  '), isEmpty);
    expect(await ara('zzz'), isEmpty);
  });

  test('marka araması', () async {
    // Marka yazılmazsa markasız besin önce gelir.
    for (final s in ['süt', 'yoğurt', 'ayran', 'kefir', 'makarna', 'ketçap']) {
      expect((await besinleriAra(s)).first.marka, isNull, reason: s);
    }
    expect((await ara('dost süt')).first, startsWith('Dost'));
    expect(await ara('dost süt'), contains('Dost Tam Yağlı Süt'));
    // Marka yazılınca bütün ürünleri sınıra takılmadan çıkar.
    for (final m in ['Ülker', 'Eti', 'Sütaş', 'Pınar', 'İçim', "Lay's", 'Nestlé']) {
      final hepsi = await (database.select(database.besinler)..where((b) => b.marka.equals(m))).get();
      expect(await ara(m), containsAll(hepsi.map((b) => b.isim)), reason: m);
    }
    expect((await ara('dore')).first, 'Ülker Dore');
    expect(await ara('popkek'), contains('Eti Popkek, Limonlu'));
  });

  test('marka besinin içinde toplanır', () async {
    final sonuc = await ara('süt');
    expect(sonuc, containsAll(['Tam Yağlı Süt', 'Yarım Yağlı Süt', 'Yağsız Süt']));
    expect(sonuc, isNot(contains('Sütaş Tam Yağlı Süt')));
    // Markasızı aramaya uymuyorsa markalı ürün kendi satırında kalır.
    expect(await ara('spagetti'), ['Mutlu Spagetti, Çiğ']);

    final sut = (await besinleriAra('tam yağlı süt')).first;
    final secenekler = await markaSecenekleri(sut);
    expect(secenekler.first.isim, 'Tam Yağlı Süt');
    expect({for (final b in secenekler.skip(1)) b.marka}.length,
        (await markaSayilari())['tam_yagli_sut']);
    expect((await markaSecenekleri(secenekler.last)).map((b) => b.id), secenekler.map((b) => b.id));
    expect(await markaSecenekleri((await besinleriAra('muz')).first), isEmpty);
  });

  test('her besin bir kategoride ya da bir besinin markası olarak bulunur', () async {
    final kategoriler = await besinKategorileri();
    expect(kategoriler.keys, besinKategoriAdlari);
    final gorunen = {for (final l in kategoriler.values) ...l.map((b) => b.kod)};
    for (final b in await database.select(database.besinler).get()) {
      expect(gorunen, contains(b.ana ?? b.kod), reason: b.isim);
    }
  });

  test('sayı okuma ve yazma', () {
    expect(sayiOku(' 72,5 '), 72.5);
    expect(sayiOku('72.5'), 72.5);
    expect(sayiOku('abc'), isNull);
    expect(sayiYaz(72), '72');
    expect(sayiYaz(85.5), '85,5');
  });

  test('yağ oranı sınıflarında boşluk yok', () {
    expect(siniflandirmaGetir('erkek', 5.5), 'Temel yağ düzeyi');
    expect(siniflandirmaGetir('erkek', 13.5), 'Sporcu');
    expect(siniflandirmaGetir('erkek', 17.5), 'Formda');
    expect(siniflandirmaGetir('erkek', 24.5), 'Ortalama');
    expect(siniflandirmaGetir('erkek', 25), 'Obezite');
    expect(siniflandirmaGetir('kadin', 20.5), 'Sporcu');
    expect(siniflandirmaGetir('kadin', 32), 'Obezite');
  });

  test('seri', () async {
    final bugun = DateTime(2026, 12, 23);
    final muz = (await besinleriAra('muz')).first; // 89 kcal / 100 g
    Future<int> seri() => gunlukSeriHesapla(bugun: bugun);

    expect(await seri(), 0);
    await hedefKaydet(890, 100, 10, 10);
    expect(await seri(), 0);
    await gunlugeBesinEkle('2026-12-20', muz.id, 1000);
    await gunlugeBesinEkle('2026-12-21', muz.id, 850);
    await gunlugeBesinEkle('2026-12-22', muz.id, 1150);
    expect(await seri(), 3, reason: 'bugün boş, seri dünden sayılır');
    await gunlugeBesinEkle('2026-12-23', muz.id, 300);
    expect(await seri(), 3, reason: 'bugün henüz hedefe ulaşmadı');
    await gunlugeBesinEkle('2026-12-23', muz.id, 700);
    expect(await seri(), 4);
    await gunlugeBesinEkle('2026-12-23', muz.id, 700);
    expect(await seri(), 0, reason: 'bugün hedef aşıldı');
  });
}

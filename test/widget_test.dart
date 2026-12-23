import 'package:beslenme_mobil/ekranlar/gunluk_ekrani.dart';
import 'package:beslenme_mobil/ekranlar/hazir_menuler_ekrani.dart';
import 'package:beslenme_mobil/ekranlar/kendi_menum_ekrani.dart';
import 'package:beslenme_mobil/ekranlar/menu_detay_ekrani.dart';
import 'package:beslenme_mobil/ekranlar/vucut_ekrani.dart';
import 'package:beslenme_mobil/ekranlar/ortak.dart';
import 'package:beslenme_mobil/main.dart';
import 'package:beslenme_mobil/tema.dart';
import 'package:beslenme_mobil/veri_islemleri.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'yardimci.dart';

void main() {
  testWidgets('besin ekle sayfası telefonda tür değişince oynamaz', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    testVeritabaniAc();
    await veriyiYukle();
    // Test yazı tipi geniş, telefondaki genişliğe yaklaşsın diye küçültülür.
    await tester.pumpWidget(MaterialApp(
        theme: temaVerisi(temalar.first, Brightness.light, Tasarim.halka),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(0.6)),
            child: child!),
        home: const Scaffold(body: GunlukEkrani())));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Besin ekle'));
    await tester.tap(find.text('Besin ekle'));
    await tester.pumpAndSettle();
    final ust = tester.getTopLeft(find.byType(BottomSheet));
    await tester.tap(find.text('Süt Ürünleri ve Yumurta'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(BottomSheet)), ust);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Peynir'));
    await tester.pumpAndSettle();
    // Biraz kaydırılmışken az besinli türe geçiş.
    await tester.drag(find.text('Beyaz Peynir'), const Offset(0, -60));
    await tester.pumpAndSettle();
    final cip = find.widgetWithText(ChoiceChip, 'Krema ve Kaymak');
    final yer = tester.getTopLeft(cip);
    await tester.tap(cip);
    await tester.pumpAndSettle();
    expect(find.text('Beyaz Peynir'), findsNothing);
    expect(tester.getTopLeft(cip), yer);
    expect(tester.getTopLeft(find.byType(BottomSheet)), ust);

    // Klavye açılınca taşma olmaz.
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.enterText(find.byType(TextField).first, 'yoğurt');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await database.close();
    await tester.pumpAndSettle();
  });

  Future<void> ac(WidgetTester tester, Widget ekran) async {
    // Test yazı tipi gerçekten geniş olduğu için ekran da geniş tutuluyor.
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    testVeritabaniAc();
    await veriyiYukle();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ekran)));
    await tester.pumpAndSettle();
  }

  Future<void> kapat(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await database.close();
    await tester.pumpAndSettle();
  }

  Finder kutu(String ipucu) => find.byWidgetPredicate((w) =>
      w is TextField &&
      (w.decoration?.hintText == ipucu ||
          (w.decoration?.labelText ?? '').startsWith(ipucu)));

  testWidgets('seçimden sonra yazı değişirse eski besin eklenmez', (tester) async {
    await ac(tester, const GunlukEkrani());
    await tester.tap(find.text('Besin ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(kutu('Besin ara'), 'yağsız süt');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, 'Yağsız Süt'));
    await tester.pumpAndSettle();
    await tester.enterText(kutu('Besin ara'), 'ayran');
    await tester.pumpAndSettle();
    // Yazı değişince önceki seçim bırakılır, yanlış besin eklenemez.
    expect(find.text('Ekle'), findsNothing);
    expect(await database.select(database.gunlukKayitOgeleri).get(), isEmpty);

    await tester.tap(find.widgetWithText(InkWell, 'Ayran'));
    await tester.pumpAndSettle();
    // Sıvı ml ile girilir.
    await tester.enterText(kutu('Mililitre'), '12,5');
    await tester.tap(find.text('Ekle'));
    await tester.pumpAndSettle();
    final kayit = await database.select(database.gunlukKayitOgeleri).getSingle();
    expect(kayit.miktar, 12.5);
    await kapat(tester);
  });

  testWidgets('günlükte sıvı ml görünür, dokununca düzenlenir ve silinir', (tester) async {
    await ac(tester, const GunlukEkrani());
    final d = DateTime.now();
    final bugun = '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    // 9,13 g zeytinyağı 10 ml eder.
    final yag = (await besinleriAra('zeytinyağı')).first;
    await gunlugeBesinEkle(bugun, yag.id, 9.1);
    await hedefKaydet(2000, 200, 150, 60);
    await tester.pumpAndSettle();
    expect(find.text('10 ml'), findsOneWidget);
    expect(find.text('80 kcal'), findsOneWidget);

    await tester.tap(find.text('10 ml'));
    await tester.pumpAndSettle();
    expect(find.text('Gram'), findsNothing);
    await tester.enterText(kutu('Mililitre'), '20');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('20 ml'), findsOneWidget);

    await tester.tap(find.text('20 ml'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Günlükten sil'));
    await tester.pumpAndSettle();
    expect(find.text('Bu güne henüz besin eklenmedi.'), findsOneWidget);
    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(find.text('20 ml'), findsOneWidget);
    await tester.drag(find.text('20 ml'), const Offset(-900, 0));
    await tester.pumpAndSettle();
    expect(find.text('Bu güne henüz besin eklenmedi.'), findsOneWidget);
    await kapat(tester);
  });

  testWidgets('porsiyonla ekleme grama çevrilir', (tester) async {
    await ac(tester, const GunlukEkrani());
    await tester.tap(find.text('Besin ekle'));
    await tester.pumpAndSettle();
    Future<void> sec(String isim) async {
      await tester.enterText(kutu('Besin ara'), isim);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(InkWell, isim));
      await tester.pumpAndSettle();
    }

    await sec('Yumurta, Haşlanmış');
    await tester.enterText(kutu('Gram'), '200');
    await tester.tap(find.text('M boy = 52 g'));
    await tester.pumpAndSettle();
    // Birim değişince eski 200 kalmaz.
    expect(find.text('Toplam 52 g'), findsOneWidget);
    await tester.enterText(kutu('Miktar'), '2');
    await tester.pumpAndSettle();
    expect(find.text('Toplam 104 g'), findsOneWidget);

    // Besin değişince birim ve sayı sıfırlanır.
    await sec('Muz');
    await tester.tap(find.text('Ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Geçerli bir miktar girin.'), findsOneWidget);
    await tester.tap(find.text('orta boy = 118 g'));
    await tester.pumpAndSettle();
    await tester.enterText(kutu('Miktar'), '1,5');
    await tester.tap(find.text('Ekle'));
    await tester.pumpAndSettle();
    final kayit = await database.select(database.gunlukKayitOgeleri).getSingle();
    expect(kayit.miktar, 177);
    // Eklendikten sonra seçim biter, kategoriler geri gelir.
    expect(kutu('Gram'), findsNothing);
    expect(find.text('Meyve'), findsOneWidget);
    await kapat(tester);
  });

  testWidgets('menü ve ürün ekranında porsiyon', (tester) async {
    await ac(tester, const GunlukEkrani());
    await tester.tap(find.text('Besin ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(kutu('Besin ara'), 'Muz');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, 'Muz'));
    await tester.pumpAndSettle();
    // Eklemeden de değeri görünür: önce 100 g, sonra seçilen miktar.
    expect(find.text('100 g için'), findsOneWidget);
    expect(find.text('89 kcal'), findsOneWidget);
    await tester.tap(find.text('orta boy = 118 g'));
    await tester.pumpAndSettle();
    expect(find.text('105 kcal'), findsOneWidget);
    expect(await database.select(database.gunlukKayitOgeleri).get(), isEmpty);

    await tester.pumpWidget(const SizedBox());
    final menu = await menuOlustur('Deneme');
    await tester.pumpWidget(MaterialApp(home: MenuDetayEkrani(menu: menu)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Malzeme ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(kutu('Besin ara'), 'Muz');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, 'Muz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('orta boy = 118 g'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ekle'));
    await tester.pumpAndSettle();
    expect((await menuOgeleriGetir(menu.id)).single.$1.miktar, 118);
    await kapat(tester);
  });

  testWidgets('besin kategoriden bulunur, markası içinde seçilir', (tester) async {
    await ac(tester, const GunlukEkrani());
    await tester.tap(find.text('Besin ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Son eklenenler'), findsNothing);
    await tester.tap(find.text('Süt Ürünleri ve Yumurta'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InkWell, 'Sütaş Tam Yağlı Süt'), findsNothing);
    // İlk tür açık gelir, tür seçilince yalnızca o grup kalır.
    expect(find.widgetWithText(InkWell, 'Yumurta, Haşlanmış'), findsOneWidget);
    final yer = tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Peynir'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Peynir'));
    await tester.pumpAndSettle();
    // Besin sayısı değişse de sayfa ve düğmeler yerinde kalır.
    expect(tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Peynir')).dy, yer.dy);
    expect(find.widgetWithText(InkWell, 'Yumurta, Haşlanmış'), findsNothing);
    expect(find.widgetWithText(InkWell, 'Beyaz Peynir'), findsOneWidget);
    await tester.tap(find.byTooltip('Kategorilere dön'));
    await tester.pumpAndSettle();

    await tester.enterText(kutu('Besin ara'), 'tam yağlı süt');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InkWell, 'Sütaş Tam Yağlı Süt'), findsNothing);
    await tester.tap(find.widgetWithText(InkWell, 'Tam Yağlı Süt'));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Markasız')).selected, isTrue);
    await tester.enterText(kutu('Mililitre'), '200');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Sütaş'));
    await tester.pumpAndSettle();
    // Birim aynı kaldığı için yazılan miktar korunur.
    expect(find.text('Toplam 200 ml'), findsOneWidget);
    await tester.tap(find.text('Ekle'));
    await tester.pumpAndSettle();
    final d = DateTime.now();
    final bugun = '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    expect((await gunlukOgeleriGetir(bugun)).single.$2.isim, 'Sütaş Tam Yağlı Süt');

    // Son eklenen tek dokunuşla seçilir.
    await tester.tap(find.widgetWithText(ActionChip, 'Sütaş Tam Yağlı Süt'));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Sütaş')).selected, isTrue);
    await tester.tap(find.byTooltip('Temizle'));
    await tester.pumpAndSettle();
    expect(find.text('Meyve'), findsOneWidget);
    await kapat(tester);
  });

  testWidgets('hedef ve menü değişikliği açık sekmelere yansır', (tester) async {
    await ac(tester, const Column(children: [
      Expanded(child: GunlukEkrani()),
      Expanded(child: KendiMenumEkrani()),
    ]));
    expect(find.textContaining('kcal kaldı'), findsNothing);
    await hedefKaydet(2000, 200, 150, 60);
    await menuKaydet('Kopya Menüm', [((await besinleriAra('muz')).first.id, 118)]);
    await tester.pumpAndSettle();
    expect(find.textContaining('kcal kaldı'), findsOneWidget);
    expect(find.text('Kopya Menüm'), findsOneWidget);
    await kapat(tester);
  });

  testWidgets('hazır menülerde arama ve kategori', (tester) async {
    await ac(tester, const HazirMenulerEkrani());
    await tester.enterText(kutu('85 menü içinde ara'), 'KREMALI mantarli');
    await tester.pumpAndSettle();
    expect(find.text('Kremalı Mantarlı Makarna'), findsOneWidget);
    expect(find.text('Kremalı Mantarlı Tavuklu Makarna'), findsOneWidget);
    expect(find.text('Kremalı Mantarlı Tavuk ve Pilav'), findsOneWidget);
    expect(find.text('Menemen'), findsNothing);
    expect(find.text('813 kcal · 22 g protein'), findsOneWidget);

    await tester.enterText(kutu('85 menü içinde ara'), 'olmayan');
    await tester.pumpAndSettle();
    expect(find.text('Aramanıza uygun menü bulunamadı.'), findsOneWidget);

    // Arama boşken yalnızca kategoriler görünür, menüler kategorinin içinde.
    await tester.enterText(kutu('85 menü içinde ara'), '');
    await tester.pumpAndSettle();
    expect(find.byType(MenuKarti), findsNothing);
    expect(find.text('17 menü'), findsOneWidget);
    await tester.tap(find.text('Makarna'));
    await tester.pumpAndSettle();
    expect(find.byType(MenuKarti), findsNWidgets(11));
    await tester.tap(find.text('Kremalı Mantarlı Makarna'));
    await tester.pumpAndSettle();
    expect(find.text('Mantar'), findsOneWidget);
    await kapat(tester);
  });

  Future<List<double>> gunluktekiler([DateTime? gun]) async =>
      [for (final (o, _) in await gunlukOgeleriGetir(tarihKodu(gun ?? DateTime.now()))) o.miktar];

  testWidgets('porsiyon değerleri çarpar, günlüğe ve menülere öyle gider', (tester) async {
    await ac(tester, const HazirMenulerEkrani());
    await tester.enterText(kutu('85 menü içinde ara'), 'menemen');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Menemen'));
    await tester.pumpAndSettle();
    expect(find.text('448 kcal'), findsOneWidget);
    expect(find.text('2 adet, M boy (104 g)'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Artır'));
      await tester.pumpAndSettle();
    }
    expect(find.text('448 kcal'), findsNothing);
    expect(find.textContaining(RegExp(r'^89[67] kcal$')), findsOneWidget);
    expect(find.text('4 adet, M boy (208 g)'), findsOneWidget);
    expect(find.text('10 ml'), findsOneWidget);

    // 2 porsiyondaki yumurtayı 2 yap: porsiyon başına 1 olur.
    await tester.tap(find.text('4 adet, M boy (208 g)'));
    await tester.pumpAndSettle();
    await tester.enterText(kutu('Miktar'), '2');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('2 adet, M boy (104 g)'), findsOneWidget);

    await tester.tap(find.text('Günlüğe ekle'));
    await tester.pumpAndSettle();
    expect((await gunluktekiler()).first, 104);
    final adet = (await gunluktekiler()).length;
    expect(adet, 7);
    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(), isEmpty);

    await tester.tap(find.byTooltip('Menülerime kaydet'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Benim Menemenim');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final kopya = (await kullaniciMenulerini()).single;
    expect((await menuOgeleriGetir(kopya.id)).first.$1.miktar, 104);
    // Hazır menünün kendisi değişmez.
    final hazir = (await hazirMenuleriListele()).firstWhere((m) => m.menuAdi == 'Menemen');
    expect((await menuOgeleriGetir(hazir.id)).first.$1.miktar, 104);
    await kapat(tester);
  });

  testWidgets('kendi menüsü listeden eklenir, düzenlenir, silinir', (tester) async {
    await ac(tester, const KendiMenumEkrani());
    final muz = (await besinleriAra('muz')).first;
    await menuKaydet('Ara öğün', [(muz.id, 118)]);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bugünün günlüğüne ekle'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(), [118]);
    // Tekrar basınca yeni kayıt açılmaz, porsiyon artar.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Bugünün günlüğüne ekle'));
      await tester.pumpAndSettle();
    }
    expect(await gunluktekiler(), [354]);
    await tester.tap(find.byTooltip('Bir porsiyon azalt'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(), [236]);
    // Sayıya dokununca yarım porsiyon seçilir.
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Azalt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(), [177]);
    await tester.tap(find.byTooltip('Bir porsiyon azalt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bir porsiyon azalt'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(), isEmpty);
    await tester.tap(find.byTooltip('Bugünün günlüğüne ekle'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ara öğün'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Muz'));
    await tester.pumpAndSettle();
    await tester.enterText(kutu('Miktar'), '2');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final id = (await kullaniciMenulerini()).single.id;
    expect((await menuOgeleriGetir(id)).single.$1.miktar, 236);

    await tester.tap(find.byTooltip('Menü seçenekleri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Menüyü sil'));
    await tester.pumpAndSettle();
    expect((await kullaniciMenulerini()), hasLength(1)); // Önce sorar.
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();
    expect(await kullaniciMenulerini(), isEmpty);
    expect(await gunluktekiler(), [118]);
    await kapat(tester);
  });

  testWidgets('takvimden gün seçilir, hazır menü o güne eklenir', (tester) async {
    await ac(tester, const GunlukEkrani());
    final b = DateTime.now();
    await tester.tap(find.text('Bugün'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sonraki ay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    expect(find.text('Bugüne dön'), findsOneWidget);

    await tester.tap(find.text('Menüden ekle'));
    await tester.pumpAndSettle();
    // Kendi menüsü yokken hazır menülerin kategorileri açılır.
    await tester.tap(find.text('Kahvaltı'));
    await tester.pumpAndSettle();
    expect(find.byType(HizliEkle), findsWidgets);
    await tester.binding.handlePopRoute(); // Geri tuşu sayfayı kapatmaz.
    await tester.pumpAndSettle();
    expect(find.byType(HizliEkle), findsNothing);
    expect(find.text('Kahvaltı'), findsOneWidget);

    await tester.enterText(kutu('Tüm menülerde ara'), 'menemen');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Günlüğe ekle'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Bir porsiyon azalt'), findsOneWidget);
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(DateTime(b.year, b.month + 1, 15)), hasLength(7));
    expect(await gunluktekiler(), isEmpty);
    expect(find.text('Yumurta, Çiğ'), findsOneWidget);
    await kapat(tester);
  });

  testWidgets('menüden ekle: kendi menüsü ve hazır menüler ayrı durur', (tester) async {
    await ac(tester, const GunlukEkrani());
    final muz = (await besinleriAra('muz')).first.id;
    await menuKaydet('Benim menemen', [(muz, 100)]);
    await tester.tap(find.text('Menüden ekle'));
    await tester.pumpAndSettle();
    expect(find.text('Benim menemen'), findsOneWidget);
    expect(find.text('Kahvaltı'), findsNothing);
    await tester.tap(find.text('Hazır menüler'));
    await tester.pumpAndSettle();
    expect(find.text('Benim menemen'), findsNothing);
    expect(find.text('Kahvaltı'), findsOneWidget);
    // Aramada iki bölüm kendi başlığıyla gelir.
    await tester.enterText(kutu('Tüm menülerde ara'), 'menemen');
    await tester.pumpAndSettle();
    expect(find.byType(HizliEkle), findsNWidgets(2));
    expect(find.widgetWithText(BolumBasligi, 'Menülerim'), findsOneWidget);
    expect(find.widgetWithText(BolumBasligi, 'Hazır menüler'), findsOneWidget);
    await kapat(tester);
  });

  testWidgets('menü günlükte tek başlık altında durur, porsiyonu değişir', (tester) async {
    await ac(tester, const GunlukEkrani());
    final gun = tarihKodu(DateTime.now());
    final muz = (await besinleriAra('muz')).first;
    final sut = (await besinleriAra('yağsız süt')).first;
    await gunlugeMenuEkle(gun, 'Ara öğün', 1, [(muz.id, 100), (sut.id, 200)]);
    await gunlugeMenuEkle(gun, 'İkindi', 2, [(muz.id, 50)]);
    await gunlugeBesinEkle(gun, muz.id, 30);
    gunlukDegisti.value++;
    await tester.pumpAndSettle();
    expect(find.text('Ara öğün'), findsOneWidget);
    expect(find.text('İkindi'), findsOneWidget);
    expect(find.text('1 porsiyon'), findsOneWidget);
    expect(find.text('2 porsiyon'), findsOneWidget);
    expect(find.byType(BesinSatiri), findsOneWidget);

    // Yalnızca dokunulan menünün porsiyonu değişir.
    await tester.tap(find.text('1 porsiyon'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Artır'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(), [150, 300, 50, 30]);
    expect(find.text('1,5 porsiyon'), findsOneWidget);

    await tester.tap(find.text('1,5 porsiyon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Günlükten sil'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(), [50, 30]);
    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(), [150, 300, 50, 30]);
    expect(find.text('1,5 porsiyon'), findsOneWidget);
    await kapat(tester);
  });

  testWidgets('aynı menü o gün tek başlıkta birleşir, geri alınır', (tester) async {
    await ac(tester, const SizedBox());
    const gun = '2026-12-01';
    final muz = (await besinleriAra('muz')).first.id;
    final sut = (await besinleriAra('yağsız süt')).first.id;
    await gunlugeMenuEkle(gun, 'Ara öğün', 1, [(muz, 100), (sut, 200)]);
    // Önceki sürümde aynı menü iki ayrı başlık olabiliyordu.
    final kayit = await gunlukKaydiGetirYaDaOlustur(gun);
    await database.customStatement('INSERT INTO gunluk_kayit_ogeleri '
        '(kayit_id, besin_id, miktar, grup, menu_adi, porsiyon) '
        "VALUES (${kayit.id}, $muz, 100, 2, 'Ara öğün', 1), (${kayit.id}, $sut, 200, 2, 'Ara öğün', 1)");
    // Adı aynı ama içeriği başka menü karışmaz.
    final ayran = (await besinleriAra('ayran')).first.id;
    await gunlugeMenuEkle(gun, 'Ara öğün', 1, [(ayran, 300)]);
    Future<List<(int, double, int?, double?)>> hal() async => [
          for (final (o, _) in await gunlukOgeleriGetir(gun))
            (o.besinId, o.miktar, o.grup, o.porsiyon)
        ];
    final onceki = await hal();
    final sonuc = await gunlugeMenuEkle(gun, 'Ara öğün', 1.5, [(muz, 150), (sut, 300)]);
    expect(sonuc.porsiyon, 3.5);
    expect(await hal(), [(muz, 350, 1, 3.5), (sut, 700, 1, 3.5), (ayran, 300, 3, 1)]);
    await sonuc.geriAl();
    expect(await hal(), onceki);
    await kapat(tester);
  });

  testWidgets('günün tüm kayıtları sorulduktan sonra silinir', (tester) async {
    await ac(tester, const GunlukEkrani());
    expect(find.byTooltip('Günün tüm kayıtlarını sil'), findsNothing);
    final gun = tarihKodu(DateTime.now());
    final muz = (await besinleriAra('muz')).first.id;
    await gunlugeBesinEkle('2026-12-01', muz, 10);
    await gunlugeBesinEkle(gun, muz, 30);
    await gunlugeMenuEkle(gun, 'Ara öğün', 1, [(muz, 100)]);
    await tester.pumpAndSettle();
    for (final cevap in ['Vazgeç', 'Hepsini sil']) {
      await tester.tap(find.byTooltip('Günün tüm kayıtlarını sil'));
      await tester.pumpAndSettle();
      expect(await gunluktekiler(), [30, 100]);
      await tester.tap(find.text(cevap));
      await tester.pumpAndSettle();
    }
    expect(await gunluktekiler(), isEmpty);
    expect(await gunluktekiler(DateTime(2026, 12, 1)), [10]);
    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(await gunluktekiler(), [30, 100]);
    await kapat(tester);
  });

  testWidgets('ilk açılışta giriş adımları gelir, bilgiler kaydedilir', (tester) async {
    await ac(tester, const SizedBox());
    await profilYukle();
    expect(profil.value.hazir, isFalse);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    await tester.enterText(kutu('Adınız'), ' Deneme ');
    await tester.enterText(kutu('Kilo (kg)'), '72,5');
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();
    expect((await enSonOlcumGetir())!.kilo, 72.5);
    await tester.enterText(kutu('Kalori'), '2200');
    await tester.tap(find.text('Tamamla'));
    await tester.pumpAndSettle();
    // Eksik makro sessizce geçilmez.
    expect(find.text('Tüm alanlara geçerli bir sayı girin.'), findsOneWidget);
    for (final ad in ['Protein', 'Karb.', 'Yağ']) {
      await tester.enterText(kutu(ad), '100');
    }
    await tester.tap(find.text('Tamamla'));
    await tester.pumpAndSettle();
    expect(find.byType(AnaEkran), findsOneWidget);
    expect((await hedefGetir())!.kalori, 2200);
    await profilYukle();
    expect(profil.value, (hazir: true, ad: 'Deneme'));
    await kapat(tester);
  });

  testWidgets('giriş adımları mevcut hedef ve ölçümü değiştirmez', (tester) async {
    await ac(tester, const SizedBox());
    await hedefKaydet(2222.4, 200, 150, 60);
    await olcumKaydet(cinsiyet: 'kadin', kilo: 60, bel: 70, boyun: 31, kalca: 95);
    await database.customStatement("UPDATE olcumler SET tarih = '2026-08-01'");
    await profilYukle();
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    for (final d in ['Başla', 'Devam et', 'Tamamla']) {
      await tester.tap(find.text(d));
      await tester.pumpAndSettle();
    }
    expect(find.byType(AnaEkran), findsOneWidget);
    expect((await hedefGetir())!.kalori, 2222.4);
    expect((await olcumGecmisiGetir()).single.tarih, '2026-08-01');
    await kapat(tester);
  });

  testWidgets('ölçümde virgül kabul edilir, geçersiz giriş uyarır', (tester) async {
    await ac(tester, const VucutEkrani());
    await tester.tap(find.text('Ölçüm ekle'));
    await tester.pumpAndSettle();
    await tester.enterText(kutu('Kilo (kg)'), '72,5');
    await tester.enterText(kutu('Bel (cm)'), '85..5');
    await tester.tap(find.text('Ölçümü kaydet'));
    await tester.pumpAndSettle();
    expect(await enSonOlcumGetir(), isNull);
    await tester.enterText(kutu('Bel (cm)'), '85,5');
    await tester.tap(find.text('Ölçümü kaydet'));
    await tester.pumpAndSettle();
    final o = (await enSonOlcumGetir())!;
    expect((o.kilo, o.bel), (72.5, 85.5));
    await kapat(tester);
  });

  testWidgets('geçmişte değerler görünür, başkasının ölçümü ayrı durur', (tester) async {
    testVeritabaniAc();
    await boyKaydet(180);
    await olcumKaydet(tarih: '2026-11-01', cinsiyet: 'erkek', kilo: 80, bel: 85, boyun: 38);
    // Boy sonradan değişse de eski ölçümün sonucu aynı kalır.
    await boyKaydet(170);
    expect((await enSonOlcumGetir())!.boy, 180);
    await database.close();
    await ac(tester, const VucutEkrani());
    await boyKaydet(180);
    await olcumKaydet(tarih: '2026-11-01', cinsiyet: 'erkek', kilo: 80, bel: 85, boyun: 38);
    olcumDegisti.value++;
    await tester.pumpAndSettle();
    // Biri özette, biri geçmişte.
    expect(find.text('24,7'), findsNWidgets(2));
    expect(find.text('59,9-80,7 kg'), findsNWidgets(2));
    expect(find.text('Ben'), findsNothing);

    await tester.tap(find.text('Ölçüm ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Başka kişi'));
    await tester.pumpAndSettle();
    // Kendi ölçüleri başkasının formuna taşınmaz.
    expect(tester.widget<TextField>(kutu('Kilo (kg)')).controller!.text, isEmpty);
    await tester.enterText(kutu('Kilo (kg)'), '60');
    await tester.enterText(kutu('Boy (cm)'), '160');
    await tester.tap(find.text('Ölçümü kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Ölçümü girilen kişinin adını yazın.'), findsOneWidget);
    await tester.enterText(kutu('Adı'), 'Annem');
    await tester.tap(find.text('Ölçümü kaydet'));
    await tester.pumpAndSettle();
    expect(await olcumKisileri(), ['Annem']);
    expect(await boyGetir(), 180);
    expect((await enSonOlcumGetir())!.kilo, 80);
    expect(find.text('60 kg'), findsNWidgets(2));
    expect(find.text('80 kg'), findsNothing);

    // Silinince kişi listeden düşer, geri alınabilir.
    await tester.tap(find.byTooltip('Ölçümü sil'));
    await tester.pumpAndSettle();
    expect(await olcumKisileri(), isEmpty);
    expect(find.text('80 kg'), findsNWidgets(2));
    await tester.tap(find.text('Geri al'));
    await tester.pumpAndSettle();
    expect(find.text('60 kg'), findsNWidgets(2));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Ben'));
    await tester.pumpAndSettle();
    expect(find.text('80 kg'), findsNWidgets(2));
    await kapat(tester);
  });
}

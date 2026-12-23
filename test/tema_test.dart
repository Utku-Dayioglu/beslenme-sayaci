import 'dart:io';
import 'dart:math';

import 'package:beslenme_mobil/ekranlar/ortak.dart';
import 'package:beslenme_mobil/ekranlar/tema_ekrani.dart';
import 'package:beslenme_mobil/main.dart';
import 'package:beslenme_mobil/tema.dart';
import 'package:beslenme_mobil/veri_islemleri.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'yardimci.dart';

double kontrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  testWidgets('her temada yazılar okunur', (tester) async {
    expect(temalar.map((t) => t.kod).toSet(), hasLength(temalar.length));
    for (final t in temalar) {
      for (final p in Brightness.values) {
        final veri = temaVerisi(t, p);
        final r = veri.colorScheme;
        late BuildContext c;
        await tester.pumpWidget(Theme(
            data: veri, child: Builder(builder: (x) { c = x; return const SizedBox(); })));
        final ad = '${t.ad} ${p.name}';
        for (final zemin in [r.surface, veri.navigationBarTheme.backgroundColor!]) {
          for (final yazi in [r.onSurface, c.soluk, c.vurgu, c.hata, c.basari, c.uyari]) {
            expect(kontrast(yazi, zemin), greaterThanOrEqualTo(4.5), reason: '$ad $yazi');
          }
          for (final cubuk in [c.protein, c.karbonhidrat, c.yag]) {
            expect(kontrast(cubuk, zemin), greaterThanOrEqualTo(3), reason: '$ad $cubuk');
          }
        }
        expect(kontrast(r.onPrimary, r.primary), greaterThanOrEqualTo(4.5), reason: ad);
        expect(kontrast(r.onSecondaryContainer, r.secondaryContainer),
            greaterThanOrEqualTo(4.5), reason: ad);
      }
    }
  });

  testWidgets('tema seçimi hemen uygulanır ve saklanır', (tester) async {
    testVeritabaniAc();
    await veriyiYukle();
    await temaYukle();
    expect(temaSecimi.value, (tema: 'orman', mod: ThemeMode.light, tasarim: Tasarim.halka));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(AltGezinme)))
        .push(MaterialPageRoute(builder: (_) => const TemaEkrani()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pano'));
    await tester.pumpAndSettle();
    for (final ad in ['Açık', 'Okyanus']) {
      await tester.ensureVisible(find.text(ad));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ad));
      await tester.pumpAndSettle();
    }
    await tester.pumpAndSettle();
    final renkler = Theme.of(tester.element(find.byType(TemaEkrani))).colorScheme;
    expect(renkler.brightness, Brightness.light);
    expect(renkler.primary, temaBul('okyanus').acik.vurgu);

    temaSecimi.value = (tema: 'orman', mod: ThemeMode.dark, tasarim: Tasarim.halka);
    await temaYukle();
    expect(temaSecimi.value, (tema: 'okyanus', mod: ThemeMode.light, tasarim: Tasarim.pano));
    temaSecimi.value = (tema: 'orman', mod: ThemeMode.dark, tasarim: Tasarim.halka);
    await tester.pumpWidget(const SizedBox());
    await database.close();
    await tester.pumpAndSettle();
  });

  testWidgets('her tasarım küçük telefonda taşmadan çizilir', (tester) async {
    // Testin kendi yazı tipi çok geniş, gerçek yazı tipi yüklenir.
    final yazi = File('assets/fonts/Nunito-Bold.ttf');
    await tester.runAsync(() async {
      for (final aile in ['Nunito', 'serif']) {
        await (FontLoader(aile)
              ..addFont(Future.value(ByteData.sublistView(yazi.readAsBytesSync()))))
            .load();
      }
    });
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    testVeritabaniAc();
    await veriyiYukle();
    await hedefKaydet(2400, 300, 150, 70);
    final d = DateTime.now();
    final bugun = '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    for (final ad in ['muz', 'ayran', 'pınar protein kakaolu süt']) {
      await gunlugeBesinEkle(bugun, (await besinleriAra(ad)).first.id, 250);
    }
    await gunlugeMenuEkle(bugun, 'Kremalı Mantarlı Tavuklu Makarna', 1.5,
        [((await besinleriAra('krema')).first.id, 150)]);
    await olcumKaydet(cinsiyet: 'kadin', kilo: 62.5, bel: 72, boyun: 32, kalca: 98);
    await boyKaydet(168);
    await tester.pumpWidget(const MyApp());
    for (final t in Tasarim.values) {
      temaSecimi.value = (tema: 'mor', mod: ThemeMode.light, tasarim: t);
      await tester.pumpAndSettle();
      for (final sekme in ['Hazır', 'Menülerim', 'Vücut', 'Ayarlar', 'Günlük']) {
        await tester.tap(find.bySemanticsLabel(sekme));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${t.ad} $sekme');
      }
      await tester.tap(find.text('Menüden ekle'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '${t.ad} menüden ekle');
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
    }
    temaSecimi.value = (tema: 'orman', mod: ThemeMode.dark, tasarim: Tasarim.halka);
    await tester.pumpWidget(const SizedBox());
    await database.close();
    await tester.pumpAndSettle();
  });
}

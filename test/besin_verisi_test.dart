import 'dart:convert';

import 'package:beslenme_mobil/veri_islemleri.dart';
import 'package:flutter_test/flutter_test.dart';

import 'yardimci.dart';

/// Lifi yüksek kuru baharatlarda karb×4 kaloriyi olduğundan fazla gösterir.
const lifliBaharatlar = {
  'tarcin', 'kekik', 'pul_biber', 'kirmizi_biber_tozu', 'nane_kuru',
  'karabiber', 'kimyon', 'feslegen_kuru',
};

void main() {
  final besinler = (json.decode(besinJson()) as List).cast<Map<String, dynamic>>();
  final menuler = (json.decode(menuJson()) as List).cast<Map<String, dynamic>>();

  test('kimlik ve isimler benzersiz', () {
    expect(besinler.map((b) => b['id']).toSet().length, besinler.length);
    expect(besinler.map((b) => b['isim']).toSet().length, besinler.length);
    expect(menuler.map((m) => m['id']).toSet().length, menuler.length);
  });

  test('her besinin değerleri mantıklı ve kaynağı yazılı', () {
    for (final b in besinler) {
      final isim = b['isim'];
      final [kalori, karb, pro, yag] =
          [for (final k in ['kalori', 'karb', 'pro', 'yag']) (b[k] as num).toDouble()];
      expect(kalori, inInclusiveRange(0, 900), reason: isim);
      for (final makro in [karb, pro, yag]) {
        expect(makro, inInclusiveRange(0, 100), reason: isim);
      }
      expect(karb + pro + yag, lessThanOrEqualTo(101), reason: isim);
      if (!lifliBaharatlar.contains(b['id'])) {
        expect(karb * 4 + pro * 4 + yag * 9, closeTo(kalori, 50), reason: isim);
      }
      expect(b['kaynak'], isNotEmpty, reason: isim);
      for (final p in b['porsiyonlar'] ?? []) {
        expect(p['ad'], isNotEmpty, reason: isim);
        expect(p['gram'], inInclusiveRange(0.5, 600), reason: isim);
      }
      if (b['marka'] != null) {
        expect(isim, startsWith('${b['marka']} '));
        expect(b['kaynak_id'],
            matches(RegExp(b['kaynak'] == 'Üretici sitesi' ? r'^https://' : r'^\d{13}$')),
            reason: isim);
      }
      if (b['kaynak'] != 'tahmin') {
        expect(b['kaynak_id'], isNotNull, reason: isim);
      }
    }
  });

  test('hazır menüler çiğ ölçüyle yazılır, her besinin tek varsayılan birimi olur', () {
    for (final m in menuler) {
      for (final o in m['ogeler']) {
        expect(o['besin_id'], isNot(contains('pismis')), reason: m['menu_adi']);
      }
    }
    for (final b in besinler) {
      final p = (b['porsiyonlar'] ?? []) as List;
      expect(p.where((p) => p['varsayilan'] == true).length, lessThanOrEqualTo(1), reason: b['isim']);
    }
  });

  test('kategori ve marka bağlantıları geçerli', () {
    final markasizlar = {for (final b in besinler) if (b['marka'] == null) b['id']};
    for (final b in besinler) {
      expect(besinKategoriAdlari, contains(b['kategori']), reason: b['isim']);
      expect(besinTurleri[b['kategori']], contains(b['tur']), reason: b['isim']);
      if (b['ana'] != null) {
        expect(b['marka'], isNotNull, reason: b['isim']);
        expect(markasizlar, contains(b['ana']), reason: b['isim']);
      }
    }
  });

  test('hazır menülerdeki her besin listede var', () {
    final idler = besinler.map((b) => b['id']).toSet();
    for (final m in menuler) {
      for (final o in m['ogeler']) {
        expect(idler, contains(o['besin_id']), reason: m['menu_adi']);
      }
    }
  });
}

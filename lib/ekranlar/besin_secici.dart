import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';
import 'hazir_menuler_ekrani.dart';
import 'miktar_girisi.dart';
import 'ortak.dart';

/// Besin bulma (son eklenenler, kategoriler, arama), marka ve miktar seçme.
/// Günlük ve menü ekranı kullanır.
class BesinSecici extends StatefulWidget {
  final Future<void> Function(Besin besin, double gram) onEkle;

  const BesinSecici({super.key, required this.onEkle});

  @override
  State<BesinSecici> createState() => _BesinSeciciState();
}

class _BesinSeciciState extends State<BesinSecici> {
  final aramaController = TextEditingController();
  final gramController = TextEditingController();
  Map<String, List<Besin>> kategoriler = {};
  Map<String, int> markaSayisi = {};
  List<Besin> sonlar = [];
  List<Besin> aramaSonuclari = [];
  bool arandi = false;
  String? kategori;
  String? tur;
  Besin? seciliBesin;
  List<Besin> markalar = [];
  Porsiyon? birim;
  String? hataMesaji;
  String? eklenen;

  @override
  void initState() {
    super.initState();
    yukle();
  }

  @override
  void dispose() {
    aramaController.dispose();
    gramController.dispose();
    super.dispose();
  }

  Future<void> yukle() async {
    final k = await besinKategorileri();
    final m = await markaSayilari();
    final s = await sonBesinler(6);
    if (!mounted) return;
    setState(() {
      kategoriler = k;
      markaSayisi = m;
      sonlar = s;
    });
  }

  Future<void> ara(String anahtar) async {
    // Yazı değiştiyse eski seçim geçersizdir, yoksa yanlış besin eklenir.
    setState(() {
      secimiBirak();
      eklenen = null;
      if (anahtar.trim().length < 2) {
        aramaSonuclari = [];
        arandi = false;
      }
    });
    if (anahtar.trim().length < 2) return;
    final sonuc = await besinleriAra(anahtar);
    // Arama sürerken yazı değiştiyse ya da besin seçildiyse sonucu atla.
    if (!mounted || aramaController.text != anahtar || seciliBesin != null) return;
    setState(() {
      aramaSonuclari = sonuc;
      arandi = true;
    });
  }

  void secimiBirak() {
    seciliBesin = null;
    markalar = [];
    birim = null;
    hataMesaji = null;
    gramController.clear();
  }

  /// Aramayı ve seçimi temizler, açık kategori açık kalır.
  void basaDon() {
    secimiBirak();
    aramaController.clear();
    aramaSonuclari = [];
    arandi = false;
  }

  Future<void> besinSec(Besin besin) async {
    final secenekler = await markaSecenekleri(besin);
    if (!mounted) return;
    setState(() {
      secimiBirak();
      seciliBesin = besin;
      markalar = secenekler;
      birim = mlBirimi(besin);
      aramaController.text = besin.isim;
      eklenen = null;
    });
  }

  void markaSec(Besin besin) {
    setState(() {
      // Aynı birim yeni markada da varsa yazılan miktar korunur.
      final ayni = birim == null
          ? null
          : porsiyonlariOku(besin).where((p) => p.ad == birim!.ad).firstOrNull;
      if ((birim == null) != (ayni == null) || (birim == null && mlBirimi(besin) != null)) {
        birim = mlBirimi(besin);
        gramController.clear();
      } else {
        birim = ayni;
      }
      seciliBesin = besin;
      aramaController.text = besin.isim;
      hataMesaji = null;
    });
  }

  Future<void> ekle() async {
    final besin = seciliBesin;
    if (besin == null) return;
    final gram = miktarGrama(gramController.text, birim);
    if (gram == null) {
      setState(() => hataMesaji = 'Geçerli bir miktar girin.');
      return;
    }
    if (gram <= 0) {
      setState(() => hataMesaji = 'Miktar sıfırdan büyük olmalı.');
      return;
    }
    await widget.onEkle(besin, gram);
    final s = await sonBesinler(6);
    if (!mounted) return;
    setState(() {
      basaDon();
      sonlar = s;
      eklenen = '${besin.isim} eklendi (${miktarYaz(besin, gram)}).';
    });
  }

  Widget besinKutusu(Besin b) {
    final sayi = markaSayisi[b.kod] ?? 0;
    final olcu = mlBirimi(b);
    final kalori = besinDegeri(b, 100.0 * (olcu?.gram ?? 1))['kalori']!;
    final renkler = Theme.of(context).colorScheme;
    // "Tavuk But, Derisiz, Pişmiş": virgülden sonrası ayrıntıdır, ince yazılır.
    final virgul = b.isim.indexOf(', ');
    final ad = virgul < 0 ? b.isim : b.isim.substring(0, virgul);
    return Material(
      color: renkler.secondaryContainer,
      borderRadius: BorderRadius.circular(switch (context.tasarim) {
        Tasarim.halka => 18,
        Tasarim.sade => 0,
        Tasarim.pano => 12,
      }),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => besinSec(b),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text.rich(
                TextSpan(
                  text: ad,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  children: [
                    if (virgul >= 0)
                      TextSpan(
                        text: b.isim.substring(virgul),
                        style: const TextStyle(fontWeight: FontWeight.w400),
                      ),
                  ],
                ),
                style: const TextStyle(fontSize: 15, height: 1.2),
              ),
              const SizedBox(height: 6),
              Text(
                '${kalori.round()} kcal${sayi > 0 ? ' · $sayi marka' : ''}',
                style: TextStyle(fontSize: 13, color: context.soluk),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Yan yana iki kutu. Aynı sıradakiler eşit yükseklikte durur.
  Widget kutular(List<Besin> besinler) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Değerler 100 g, içeceklerde 100 ml içindir.',
        style: TextStyle(fontSize: 13, color: context.soluk),
      ),
      const SizedBox(height: 10),
      for (var i = 0; i < besinler.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: besinKutusu(besinler[i])),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < besinler.length
                      ? besinKutusu(besinler[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  List<Widget> markaSecimi(Besin secili) {
    if (markalar.isEmpty) return const [];
    final kaloriler = [for (final b in markalar) b.kalori ?? 0]..sort();
    final (az, cok) = (kaloriler.first, kaloriler.last);
    String etiket(Besin b) {
      if (b.ana == null) return 'Markasız';
      // Aynı markanın iki ürünü varsa ("Kaymaklı", "Kaymaksız") adı yazılır.
      final tek = markalar.where((m) => m.marka == b.marka).length == 1;
      return tek ? b.marka! : b.isim;
    }

    return [
      Wrap(
        spacing: 8,
        children: [
          for (final b in markalar)
            ChoiceChip(
              label: Text(etiket(b)),
              selected: b.id == secili.id,
              onSelected: (_) => markaSec(b),
            ),
        ],
      ),
      if (cok - az >= 15 && cok > az * 1.15)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Markaya göre değişir: 100 gramda ${az.round()}-${cok.round()} kcal.',
            style: TextStyle(color: context.soluk),
          ),
        ),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> icerik(double gorunen) {
    final secili = seciliBesin;
    if (secili != null) {
      return [
        ...markaSecimi(secili),
        MiktarGirisi(
          besin: secili,
          birim: birim,
          controller: gramController,
          birimSec: (b) => setState(() => birim = b),
          dugme: ElevatedButton(onPressed: ekle, child: const Text('Ekle')),
        ),
      ];
    }
    if (arandi) {
      return [
        if (aramaSonuclari.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Aramanıza uygun besin bulunamadı.',
              style: TextStyle(color: context.soluk),
            ),
          )
        else
          kutular(aramaSonuclari),
      ];
    }
    final acik = kategori;
    if (acik != null) {
      final besinler = kategoriler[acik] ?? const <Besin>[];
      final turler = [
        for (final t in besinTurleri[acik] ?? const <String>[])
          if (besinler.any((b) => b.tur == t)) t,
      ];
      final seciliTur = turler.contains(tur) ? tur : turler.firstOrNull;
      return [
        Row(
          children: [
            IconButton(
              tooltip: 'Kategorilere dön',
              icon: const Icon(Icons.arrow_back),
              onPressed: () => setState(() => kategori = null),
            ),
            const SizedBox(width: 4),
            Expanded(child: BolumBasligi(acik)),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final t in turler)
              ChoiceChip(
                label: Text(t),
                selected: t == seciliTur,
                onSelected: (_) => setState(() => tur = t),
              ),
          ],
        ),
        const SizedBox(height: 12),
        // En az görünen alan kadar yer tutar, az besinli türe geçince
        // kaydırma konumu değişip düğmeler yerinden oynamaz.
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: gorunen),
          child: kutular([
            for (final b in besinler)
              if (b.tur == seciliTur) b,
          ]),
        ),
      ];
    }
    return [
      if (sonlar.isNotEmpty) ...[
        const BolumBasligi('Son eklenenler'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            for (final b in sonlar) ActionChip(label: Text(b.isim), onPressed: () => besinSec(b)),
          ],
        ),
        const SizedBox(height: 14),
      ],
      KategoriIzgarasi(
        kategoriler: kategoriler,
        birim: 'besin',
        onSec: (ad) => setState(() {
          kategori = ad;
          tur = null;
          eklenen = null;
        }),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Sayfa hep aynı yükseklikte durur, yalnızca klavye açılınca kısalır.
    // 150: tutamaç, başlık ve alt boşluk.
    final yukseklik =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewPaddingOf(context).vertical -
        MediaQuery.viewInsetsOf(context).bottom -
        150;
    return PopScope(
      // Telefonun geri tuşu önce bir önceki adıma döner, sonra sayfayı kapatır.
      canPop: seciliBesin == null && kategori == null,
      onPopInvokedWithResult: (kapandi, _) {
        if (kapandi) return;
        setState(() => seciliBesin != null ? basaDon() : kategori = null);
      },
      child: SizedBox(
        height: math.max(yukseklik, 240),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              textAlignVertical: TextAlignVertical.center,
              controller: aramaController,
              decoration: InputDecoration(
                hintText: 'Besin ara',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: ValueListenableBuilder(
                  valueListenable: aramaController,
                  builder: (context, deger, _) => deger.text.isEmpty
                      ? const SizedBox.shrink()
                      : IconButton(
                          tooltip: 'Temizle',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(basaDon),
                        ),
                ),
              ),
              onChanged: ara,
            ),
            if (eklenen != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(eklenen!, style: TextStyle(color: context.basari)),
              ),
            const SizedBox(height: 12),
            Expanded(
              child: LayoutBuilder(
                builder: (context, alan) => SingleChildScrollView(
                  // Başka bölüme geçince baştan başlar.
                  key: ValueKey((seciliBesin == null, arandi, kategori)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...icerik(alan.maxHeight),
                      if (hataMesaji != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(hataMesaji!, style: TextStyle(color: context.hata)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

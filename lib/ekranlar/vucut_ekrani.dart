import 'package:flutter/material.dart';

import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';
import 'ortak.dart';
import 'takvim.dart';

/// Kilo, yağ oranı, BKİ ve ölçüm geçmişi.
class VucutEkrani extends StatefulWidget {
  const VucutEkrani({super.key});

  @override
  State<VucutEkrani> createState() => _VucutEkraniState();
}

class _VucutEkraniState extends State<VucutEkrani> {
  List<Olcum>? gecmis;
  List<String> kisiler = [];

  /// Ölçümleri gösterilen kişi, boşsa kullanıcının kendisi.
  String kisi = '';

  @override
  void initState() {
    super.initState();
    olcumDegisti.addListener(yukle);
    yukle();
  }

  @override
  void dispose() {
    olcumDegisti.removeListener(yukle);
    super.dispose();
  }

  Future<void> yukle() async {
    final k = await olcumKisileri();
    // Son ölçümü silinen kişi listeden çıkar.
    if (!k.contains(kisi)) kisi = '';
    final secili = kisi;
    final g = await olcumGecmisiGetir(secili);
    if (!mounted || secili != kisi) return;
    setState(() {
      gecmis = g;
      kisiler = k;
    });
  }

  void kisiSec(String yeni) {
    kisi = yeni;
    yukle();
  }

  Future<void> sil(Olcum o) async {
    final mesajlar = ScaffoldMessenger.of(context);
    await olcumSil(o.id);
    mesajlar
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text('${_tarih(o.tarih)} ölçümü silindi.'),
        action: SnackBarAction(
          label: 'Geri al',
          onPressed: () {
            kisi = o.kisi;
            olcumGeriAl(o);
          },
        ),
      ));
  }

  void olcumEkle() {
    final anahtar = GlobalKey<OlcumFormuState>();
    sayfaAc<void>(
      context,
      'Bugünkü ölçüm',
      (sayfa) => Column(
        children: [
          OlcumFormu(key: anahtar, kisiSecimi: true, kisi: kisi),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                final form = anahtar.currentState!;
                if (!await form.kaydet()) return;
                kisiSec(form.kisi);
                if (sayfa.mounted) Navigator.pop(sayfa);
              },
              child: const Text('Ölçümü kaydet'),
            ),
          ),
        ],
      ),
    );
  }

  static String _tarih(String kod) => gunMetni(DateTime.parse(kod));

  @override
  Widget build(BuildContext context) {
    final liste = gecmis;
    if (liste == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'olcum_ekle',
        onPressed: olcumEkle,
        icon: const Icon(Icons.add),
        label: const Text('Ölçüm ekle'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
          children: [
            const SayfaBasligi('Vücut'),
            if (kisiler.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final k in ['', ...kisiler])
                      ChoiceChip(
                        label: Text(k.isEmpty ? 'Ben' : k),
                        selected: k == kisi,
                        onSelected: (_) => kisiSec(k),
                      ),
                  ],
                ),
              ),
            if (liste.isEmpty)
              Text(
                'Kilo, yağ oranı ve beden kitle indeksinizi takip etmek için ilk ölçümünüzü ekleyin.',
                style: TextStyle(fontSize: 15, height: 1.4, color: context.soluk),
              )
            else ...[
              ..._ozet(liste),
              const SizedBox(height: 24),
              const BolumBasligi('Geçmiş'),
              const SizedBox(height: 6),
              for (final o in liste) _gecmisSatiri(o),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _ozet(List<Olcum> liste) {
    final son = liste.first;
    final b = son.boy;
    final yag = vucutYagOraniHesapla(son, b);
    final bki = b == null ? null : bkiHesapla(b, son.kilo);
    final aralik = b == null ? null : kiloAraligiHesapla(b);
    String? fark;
    if (liste.length > 1) {
      final d = son.kilo - liste[1].kilo;
      final onceki = _tarih(liste[1].tarih);
      fark = d.abs() < 0.05
          ? 'Önceki ölçüme göre değişmedi ($onceki)'
          : 'Önceki ölçüme göre ${sayiYaz(d.abs())} kg ${d > 0 ? 'arttı' : 'azaldı'} ($onceki)';
    }
    return [
      Card(
        child: Padding(
          padding: EdgeInsets.all(context.tasarim == Tasarim.sade ? 0 : 18)
              .copyWith(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kilo · ${_tarih(son.tarih)}', style: TextStyle(color: context.soluk)),
              Text('${sayiYaz(son.kilo)} kg', style: context.baslik(44)),
              if (fark != null) Text(fark, style: TextStyle(color: context.soluk)),
            ],
          ),
        ),
      ),
      Card(
        child: Column(
          children: [
            if (yag.deger != null)
              _satir('Yağ oranı', '%${sayiYaz(yag.deger!)}',
                  siniflandirmaGetir(son.cinsiyet, yag.deger!))
            else
              ListTile(
                leading: Icon(Icons.info_outline, color: context.uyari),
                title: Text(yag.eksikSebep ?? '',
                    style: TextStyle(fontSize: 14, color: context.uyari)),
              ),
            if (bki != null) _satir('Beden kitle indeksi', sayiYaz(bki), null),
            if (aralik != null)
              _satir('İdeal kilo aralığı', '${sayiYaz(aralik.$1)}-${sayiYaz(aralik.$2)} kg', null),
          ],
        ),
      ),
    ];
  }

  Widget _satir(String ad, String deger, String? alt) => ListTile(
        title: Text(ad),
        subtitle: alt == null ? null : Text(alt),
        trailing: Text(deger, style: context.baslik(20)),
      );

  Widget _gecmisSatiri(Olcum o) {
    final yag = vucutYagOraniHesapla(o, o.boy).deger;
    final bki = o.boy == null ? null : bkiHesapla(o.boy!, o.kilo);
    final aralik = o.boy == null ? null : kiloAraligiHesapla(o.boy!);
    final olculer = [
      if (o.boy != null) 'Boy ${sayiYaz(o.boy!)}',
      if (o.bel != null) 'Bel ${sayiYaz(o.bel!)}',
      if (o.boyun != null) 'Boyun ${sayiYaz(o.boyun!)}',
      if (o.kalca != null) 'Kalça ${sayiYaz(o.kalca!)}',
    ];
    Widget deger(String ad, String? d) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Expanded(child: Text(ad, style: TextStyle(color: context.soluk))),
              Text(d ?? 'Ölçü eksik',
                  style: d == null
                      ? TextStyle(color: context.soluk)
                      : const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        );
    return Card(
      child: Padding(
        padding: EdgeInsets.fromLTRB(context.tasarim == Tasarim.sade ? 0 : 16, 4, 4, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(_tarih(o.tarih),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
                Text('${sayiYaz(o.kilo)} kg', style: context.baslik(20)),
                IconButton(
                  tooltip: 'Ölçümü sil',
                  icon: Icon(Icons.delete_outline, color: context.soluk),
                  onPressed: () => sil(o),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  deger('Yağ oranı', yag == null ? null : '%${sayiYaz(yag)}'),
                  deger('Beden kitle indeksi', bki == null ? null : sayiYaz(bki)),
                  deger('İdeal kilo aralığı',
                      aralik == null ? null : '${sayiYaz(aralik.$1)}-${sayiYaz(aralik.$2)} kg'),
                  if (olculer.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('${olculer.join(' · ')} cm',
                          style: TextStyle(fontSize: 13, color: context.soluk)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Boy, kilo ve çevre ölçüleri. Son ölçümle dolu gelir.
class OlcumFormu extends StatefulWidget {
  /// Ölçümün kime ait olduğu sorulsun mu?
  final bool kisiSecimi;
  final String kisi;
  const OlcumFormu({super.key, this.kisiSecimi = false, this.kisi = ''});

  @override
  State<OlcumFormu> createState() => OlcumFormuState();
}

class OlcumFormuState extends State<OlcumFormu> {
  final boyC = TextEditingController();
  final kiloC = TextEditingController();
  final belC = TextEditingController();
  final boyunC = TextEditingController();
  final kalcaC = TextEditingController();
  final adC = TextEditingController();
  String cinsiyet = 'erkek';
  List<String> kisiler = [];
  late String kisi = widget.kisi;
  bool yeniKisi = false;
  String? hata;
  late List<String> ilkHal = _hal;

  List<String> get _hal =>
      [cinsiyet, for (final c in [boyC, kiloC, belC, boyunC, kalcaC]) c.text.trim()];

  /// Kullanıcı bir şey değiştirdi mi?
  bool get degisti => _hal.join('|') != ilkHal.join('|');

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  @override
  void dispose() {
    for (final c in [adC, boyC, kiloC, belC, boyunC, kalcaC]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _yukle() async {
    final secili = kisi;
    final yeni = yeniKisi;
    final o = yeniKisi ? null : await enSonOlcumGetir(secili);
    final boy = yeniKisi ? null : (secili.isEmpty ? await boyGetir() : o?.boy);
    final k = widget.kisiSecimi ? await olcumKisileri() : <String>[];
    if (!mounted || secili != kisi || yeni != yeniKisi) return;
    setState(() {
      kisiler = k;
      String yaz(double? d) => d == null ? '' : sayiYaz(d);
      boyC.text = yaz(boy);
      kiloC.text = yaz(o?.kilo);
      belC.text = yaz(o?.bel);
      boyunC.text = yaz(o?.boyun);
      kalcaC.text = yaz(o?.kalca);
      cinsiyet = o?.cinsiyet ?? cinsiyet;
      ilkHal = _hal;
    });
  }

  void _kisiSec(String ad, {bool yeni = false}) {
    setState(() {
      kisi = ad;
      yeniKisi = yeni;
      hata = null;
    });
    _yukle();
  }

  /// Bugünün ölçümü olarak kaydeder. Geçersiz giriş varsa uyarır, false döner.
  Future<bool> kaydet() async {
    if (yeniKisi) {
      final ad = adC.text.trim();
      if (ad.isEmpty) {
        setState(() => hata = 'Ölçümü girilen kişinin adını yazın.');
        return false;
      }
      // "annem" ile "Annem" aynı kişidir.
      kisi = kisiler.where((k) => aramaMetni(k) == aramaMetni(ad)).firstOrNull ?? ad;
    }
    final kilo = sayiOku(kiloC.text.trim());
    if (kilo == null || kilo <= 0) {
      setState(() => hata = 'Kiloyu girin. Değer sıfırdan büyük olmalı.');
      return false;
    }
    // Boş bırakılabilir, ama yazılan şey okunamıyorsa sessizce yutma.
    final degerler = <double?>[];
    for (final c in [boyC, belC, boyunC, kalcaC]) {
      final metin = c.text.trim();
      final d = metin.isEmpty ? null : sayiOku(metin);
      if (metin.isNotEmpty && (d == null || d <= 0)) {
        setState(() => hata = 'Boy ve çevre ölçülerine geçerli bir sayı girin ya da boş bırakın.');
        return false;
      }
      degerler.add(d);
    }
    setState(() => hata = null);
    final [boy, bel, boyun, kalca] = degerler;
    // Ayarlardaki boy yalnızca kullanıcının kendisine aittir.
    if (boy != null && kisi.isEmpty) await boyKaydet(boy);
    await olcumKaydet(
        kisi: kisi,
        cinsiyet: cinsiyet,
        kilo: kilo,
        boy: boy,
        bel: bel,
        boyun: boyun,
        kalca: kalca);
    olcumDegisti.value++;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    Widget kutu(TextEditingController c, String etiket) => Expanded(
          child: TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: etiket),
          ),
        );
    const ara = SizedBox(width: 10);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.kisiSecimi) ...[
          Text('Kimin ölçümü?', style: TextStyle(color: context.soluk)),
          Wrap(
            spacing: 8,
            children: [
              for (final k in ['', ...kisiler])
                ChoiceChip(
                  label: Text(k.isEmpty ? 'Ben' : k),
                  selected: !yeniKisi && k == kisi,
                  onSelected: (_) => _kisiSec(k),
                ),
              ChoiceChip(
                label: const Text('Başka kişi'),
                selected: yeniKisi,
                onSelected: (_) => _kisiSec('', yeni: true),
              ),
            ],
          ),
          if (yeniKisi)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextField(
                controller: adC,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Adı', hintText: 'Örn. Annem'),
              ),
            ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'erkek', label: Text('Erkek')),
              ButtonSegment(value: 'kadin', label: Text('Kadın')),
            ],
            selected: {cinsiyet},
            onSelectionChanged: (s) => setState(() => cinsiyet = s.first),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [kutu(kiloC, 'Kilo (kg)'), ara, kutu(boyC, 'Boy (cm)')]),
        const SizedBox(height: 18),
        Text('Yağ oranı hesabı için (isteğe bağlı)', style: TextStyle(color: context.soluk)),
        const SizedBox(height: 8),
        Row(children: [
          kutu(belC, 'Bel (cm)'),
          ara,
          kutu(boyunC, 'Boyun (cm)'),
          if (cinsiyet == 'kadin') ...[ara, kutu(kalcaC, 'Kalça (cm)')],
        ]),
        if (hata != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(hata!, style: TextStyle(color: context.hata)),
          ),
      ],
    );
  }
}

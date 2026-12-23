import 'package:flutter/material.dart';
import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';
import 'karsilama_ekrani.dart';
import 'ortak.dart';
import 'tema_ekrani.dart';

class AyarlarEkrani extends StatefulWidget {
  const AyarlarEkrani({super.key});

  @override
  State<AyarlarEkrani> createState() => _AyarlarEkraniState();
}

class _AyarlarEkraniState extends State<AyarlarEkrani> {
  KullaniciHedef? hedef;

  @override
  void initState() {
    super.initState();
    hedefDegisti.addListener(yukle);
    yukle();
  }

  @override
  void dispose() {
    hedefDegisti.removeListener(yukle);
    super.dispose();
  }

  Future<void> yukle() async {
    final h = await hedefGetir();
    if (mounted) setState(() => hedef = h);
  }

  void hedefDuzenle() {
    final anahtar = GlobalKey<HedefFormuState>();
    sayfaAc<void>(
      context,
      'Günlük hedef',
      (sayfa) => Column(
        children: [
          HedefFormu(key: anahtar),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                if (await anahtar.currentState!.kaydet() && sayfa.mounted) {
                  Navigator.pop(sayfa);
                }
              },
              child: const Text('Kaydet'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> adDuzenle() async {
    final ad = await isimSor(context, 'Ad', profil.value.ad ?? '', ipucu: 'Adınız');
    if (ad != null) await profilKaydet(ad);
  }

  void ac(Widget ekran) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => ekran));

  void kaynaklariGoster() => sayfaAc<void>(
        context,
        'Besin değerlerinin kaynağı',
        (_) => const Text(
          'Besinlerin çoğunda ABD Tarım Bakanlığı\'nın (USDA) besin veri tabanındaki değerler kullanıldı. '
          'Markalı ürünlerin değerleri paket etiketinden ya da üreticinin sitesinden alındı.\n\n'
          'Simit, döner, köfte ve çorba gibi 25 besinin değeri tahminidir.\n\n'
          'Hazır menülerdeki miktarlar bir porsiyon içindir. Çiğ ağırlıkla verilmiştir ve yaklaşıktır.',
          style: TextStyle(fontSize: 15, height: 1.45),
        ),
      );

  Widget _satir(IconData simge, String ad, String? alt, VoidCallback onTap) => ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(switch (context.tasarim) {
              Tasarim.halka => 20,
              Tasarim.sade => 0,
              Tasarim.pano => 12,
            }),
          ),
          child: Icon(simge, size: 21, color: Theme.of(context).colorScheme.onSecondaryContainer),
        ),
        title: Text(ad),
        subtitle: alt == null ? null : Text(alt),
        trailing: Icon(Icons.chevron_right, color: context.soluk),
        onTap: onTap,
      );

  Widget _grup(String baslik, List<Widget> satirlar) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 22),
          BolumBasligi(baslik),
          const SizedBox(height: 6),
          Card(clipBehavior: Clip.antiAlias, child: Column(children: satirlar)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final h = hedef;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const SayfaBasligi('Ayarlar'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: hedefDuzenle,
              child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: context.tasarim == Tasarim.sade ? 0 : 18, vertical: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Günlük hedef', style: TextStyle(color: context.soluk)),
                          const SizedBox(height: 2),
                          Text(h == null ? 'Belirlenmedi' : '${h.kalori.toStringAsFixed(0)} kcal',
                              style: context.baslik(32)),
                          if (h != null) ...[
                            const SizedBox(height: 6),
                            MakroSatiri({'pro': h.pro, 'karb': h.karb, 'yag': h.yag}),
                          ],
                        ],
                      ),
                    ),
                    Icon(Icons.edit_outlined, color: context.vurgu),
                  ],
                ),
              ),
            ),
          ),
          _grup('Hedef ve profil', [
            _satir(Icons.calculate_outlined, 'Kalori hesaplayıcı',
                'Ölçülerinize göre günlük hedef hesaplar', () => ac(const KaloriHesaplaEkrani())),
            ValueListenableBuilder(
              valueListenable: profil,
              builder: (context, p, _) =>
                  _satir(Icons.person_outline, 'Ad', p.ad ?? 'Girilmedi', adDuzenle),
            ),
          ]),
          _grup('Uygulama', [
            ValueListenableBuilder(
              valueListenable: temaSecimi,
              builder: (context, secim, _) => _satir(
                  Icons.palette_outlined,
                  'Görünüm',
                  '${secim.tasarim.ad}, ${temaBul(secim.tema).ad}',
                  () => ac(const TemaEkrani())),
            ),
            _satir(Icons.waving_hand_outlined, 'Tanıtım', 'Başlangıç adımlarını yeniden göster',
                () => ac(const KarsilamaEkrani())),
            _satir(Icons.info_outline, 'Besin değerlerinin kaynağı', null, kaynaklariGoster),
          ]),
        ],
      ),
    );
  }
}

/// Kalori ve makro hedefi kutuları. Kayıtlı hedefle dolu gelir.
class HedefFormu extends StatefulWidget {
  const HedefFormu({super.key});

  @override
  State<HedefFormu> createState() => HedefFormuState();
}

class HedefFormuState extends State<HedefFormu> {
  final kaloriC = TextEditingController();
  final proC = TextEditingController();
  final karbC = TextEditingController();
  final yagC = TextEditingController();
  String? hata;
  String ilkHal = '|||';

  String get _hal => [kaloriC, proC, karbC, yagC].map((c) => c.text.trim()).join('|');
  bool get degisti => _hal != ilkHal;

  @override
  void initState() {
    super.initState();
    hedefDegisti.addListener(_yukle);
    _yukle();
  }

  @override
  void dispose() {
    hedefDegisti.removeListener(_yukle);
    for (final c in [kaloriC, proC, karbC, yagC]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _yukle() async {
    final h = await hedefGetir();
    if (h == null || !mounted) return;
    setState(() {
      kaloriC.text = h.kalori.toStringAsFixed(0);
      proC.text = h.pro.toStringAsFixed(0);
      karbC.text = h.karb.toStringAsFixed(0);
      yagC.text = h.yag.toStringAsFixed(0);
      ilkHal = _hal;
      hata = null;
    });
  }

  Future<bool> kaydet() async {
    final [kalori, pro, karb, yag] =
        [for (final c in [kaloriC, proC, karbC, yagC]) sayiOku(c.text.trim())];
    if (kalori == null || karb == null || pro == null || yag == null) {
      setState(() => hata = 'Tüm alanlara geçerli bir sayı girin.');
      return false;
    }
    if (kalori <= 0) {
      setState(() => hata = 'Kalori hedefi sıfırdan büyük olmalı.');
      return false;
    }
    if (karb < 0 || pro < 0 || yag < 0) {
      setState(() => hata = 'Negatif değer girilemez.');
      return false;
    }
    await hedefKaydet(kalori, karb, pro, yag);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    Widget kutu(TextEditingController c, String etiket) => TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: etiket),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        kutu(kaloriC, 'Kalori (kcal)'),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: kutu(proC, 'Protein (g)')),
            const SizedBox(width: 10),
            Expanded(child: kutu(karbC, 'Karb. (g)')),
            const SizedBox(width: 10),
            Expanded(child: kutu(yagC, 'Yağ (g)')),
          ],
        ),
        if (hata != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(hata!, style: TextStyle(color: context.hata)),
          ),
      ],
    );
  }
}

// ---------------- KALORİ HESAPLAYICI EKRANI ----------------

class KaloriHesaplaEkrani extends StatefulWidget {
  const KaloriHesaplaEkrani({super.key});

  @override
  State<KaloriHesaplaEkrani> createState() => _KaloriHesaplaEkraniState();
}

class _KaloriHesaplaEkraniState extends State<KaloriHesaplaEkrani> {
  int seciliAktivite = 2;
  int seciliHedef = 0;
  Map<String, double>? sonuc;
  String? hata;

  double? mevcutKilo;
  double? mevcutYagOrani;

  @override
  void initState() {
    super.initState();
    _verileriYukle();
  }

  Future<void> _verileriYukle() async {
    final sonOlcum = await enSonOlcumGetir();
    final boy = await boyGetir();
    if (sonOlcum != null && mounted) {
      final yagSonucu = vucutYagOraniHesapla(sonOlcum, boy);
      setState(() {
        mevcutKilo = sonOlcum.kilo;
        mevcutYagOrani = yagSonucu.deger;
      });
    }
  }

  void hesapla() {
    if (mevcutKilo == null) {
      setState(() => hata = 'Önce Vücut sekmesinden kilonuzu girin.');
      return;
    }
    if (mevcutYagOrani == null) {
      setState(() => hata = 'Yağ oranı hesaplanamadı. Vücut sekmesinden boy, bel ve boyun ölçülerinizi (kadınlarda kalça da) girin.');
      return;
    }

    setState(() {
      hata = null;
      sonuc = kaloriVeMakroHesapla(
        kiloKg: mevcutKilo!,
        yagOraniYuzde: mevcutYagOrani!,
        aktiviteCarpani: aktiviteDuzeyleri[seciliAktivite].$2,
        hedefAyari: hedefAyarlari[seciliHedef].$2,
      );
    });
  }

  Future<void> hedefeYaz() async {
    if (sonuc == null) return;
    await hedefKaydet(sonuc!['kalori']!, sonuc!['karb']!, sonuc!['pro']!, sonuc!['yag']!);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Günlük hedef güncellendi.')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kalori hesaplayıcı')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            if (mevcutKilo != null)
              Card(
                child: ListTile(
                  title: Text('Son ölçüm', style: TextStyle(fontSize: 12, color: context.soluk)),
                  subtitle: Text(
                    '${sayiYaz(mevcutKilo!)} kg · ${mevcutYagOrani != null ? '%${sayiYaz(mevcutYagOrani!)} yağ oranı' : 'yağ oranı hesaplanmadı'}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),

            const SizedBox(height: 16),
            const BolumBasligi('Hareket düzeyi'),
            const SizedBox(height: 8),
            for (final (i, s) in aktiviteDuzeyleri.indexed)
              _Secenek(
                metin: s.$1,
                secili: i == seciliAktivite,
                onTap: () => setState(() {
                  seciliAktivite = i;
                  sonuc = null; // Eski seçimin sonucu kaydedilmesin.
                }),
              ),

            const SizedBox(height: 16),
            const BolumBasligi('Amaç'),
            const SizedBox(height: 8),
            for (final (i, s) in hedefAyarlari.indexed)
              _Secenek(
                metin: s.$1,
                secili: i == seciliHedef,
                onTap: () => setState(() {
                  seciliHedef = i;
                  sonuc = null; // Eski seçimin sonucu kaydedilmesin.
                }),
              ),

            if (hata != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(hata!, style: TextStyle(color: context.hata)),
              ),

            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: hesapla,
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: const Text('Hesapla'),
            ),

            if (sonuc != null) ...[
              const SizedBox(height: 16),
              MakroOzeti(sonuc!),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: hedefeYaz,
                icon: const Icon(Icons.check),
                label: const Text('Günlük hedef olarak kaydet'),
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              ),
            ],

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class _Secenek extends StatelessWidget {
  final String metin;
  final bool secili;
  final VoidCallback onTap;
  const _Secenek({required this.metin, required this.secili, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: secili,
        child: Card(
          clipBehavior: Clip.antiAlias,
          color: secili ? Theme.of(context).colorScheme.secondaryContainer : null,
          child: ListTile(
            title: Text(metin, style: const TextStyle(fontSize: 15)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            trailing: Icon(secili ? Icons.check_circle : Icons.circle_outlined,
                color: secili ? context.vurgu : context.soluk),
            onTap: onTap,
          ),
        ),
      );
}

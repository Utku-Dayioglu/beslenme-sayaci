import 'package:flutter/material.dart';
import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';
import 'besin_secici.dart';
import 'menu_detay_ekrani.dart';
import 'menu_secici.dart';
import 'ortak.dart';
import 'takvim.dart';

class GunlukEkrani extends StatefulWidget {
  const GunlukEkrani({super.key});

  @override
  State<GunlukEkrani> createState() => _GunlukEkraniState();
}

class _GunlukEkraniState extends State<GunlukEkrani> {
  DateTime seciliTarih = DateTime.now();

  List<(GunlukKayitOgesi, Besin)> ogeler = [];
  Map<String, double> toplam = {'kalori': 0, 'karb': 0, 'pro': 0, 'yag': 0};
  KullaniciHedef? hedef;
  int seri = 0;
  bool yukleniyor = true;

  String get tarihStr => tarihKodu(seciliTarih);

  @override
  void initState() {
    super.initState();
    hedefDegisti.addListener(veriyiYukle);
    gunlukDegisti.addListener(veriyiYukle);
    veriyiYukle();
  }

  @override
  void dispose() {
    hedefDegisti.removeListener(veriyiYukle);
    gunlukDegisti.removeListener(veriyiYukle);
    super.dispose();
  }

  Future<void> veriyiYukle() async {
    final istenen = tarihStr;
    final o = await gunlukOgeleriGetir(istenen);
    final t = await gunlukToplamHesapla(istenen);
    final h = await hedefGetir();
    final s = await gunlukSeriHesapla();
    // Yüklerken gün değiştiyse eski günün verisini gösterme.
    if (!mounted || istenen != tarihStr) return;

    setState(() {
      ogeler = o;
      toplam = t;
      hedef = h;
      seri = s;
      yukleniyor = false;
    });
  }

  void gunDegistir(int fark) {
    setState(() => seciliTarih = seciliTarih.add(Duration(days: fark)));
    veriyiYukle();
  }

  void bugundeDon() {
    setState(() => seciliTarih = DateTime.now());
    veriyiYukle();
  }

  Future<void> takvimdenSec() async {
    final secilen = await takvimAc(context, seciliTarih);
    if (secilen != null && mounted) {
      setState(() => seciliTarih = secilen);
      veriyiYukle();
    }
  }

  void besinEkleSayfasi() {
    sayfaAc<void>(
      context,
      'Besin ekle',
      (_) => BesinSecici(
        onEkle: (besin, gram) async {
          await gunlugeBesinEkle(tarihStr, besin.id, gram);
          await veriyiYukle();
        },
      ),
    );
  }

  void ogeDuzenle(GunlukKayitOgesi oge, Besin besin) {
    sayfaAc<void>(
      context,
      besin.isim,
      (_) => MiktarDuzenle(
        besin: besin,
        gram: oge.miktar,
        birim: mlBirimi(besin),
        silMetni: 'Günlükten sil',
        onKaydet: (gram) async {
          await gunlukOgeGuncelleGram(oge.id, gram);
          await veriyiYukle();
        },
        onSil: () => cikar(besin.isim, [oge]),
      ),
    );
  }

  /// Listeden hemen kaldırır, "Geri al" sunar.
  Future<void> cikar(String ad, List<GunlukKayitOgesi> silinen) async {
    final idler = [for (final o in silinen) o.id];
    final bildirim = ScaffoldMessenger.of(context);
    setState(() => ogeler = ogeler.where((k) => !idler.contains(k.$1.id)).toList());
    await gunluktenCikar(idler);
    bildirim
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('$ad silindi.'),
        action: SnackBarAction(label: 'Geri al', onPressed: () => gunlugeGeriKoy(silinen)),
      ));
  }

  /// Önce sorar, sonra o günün bütün kayıtlarını siler.
  Future<void> hepsiniSil() async {
    final gun = gunMetni(seciliTarih);
    final silinecek = [for (final (o, _) in ogeler) o];
    final onay = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Günün kayıtları silinsin mi?'),
        content: Text('$gun için eklenen ${gruplar.length} kayıt '
            '(${toplam['kalori']!.toStringAsFixed(0)} kcal) silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Hepsini sil', style: TextStyle(color: context.hata)),
          ),
        ],
      ),
    );
    if (onay == true && mounted) await cikar('$gun: tüm kayıtlar', silinecek);
  }

  void menuDuzenle(List<(GunlukKayitOgesi, Besin)> grup) {
    final ad = grup.first.$1.menuAdi!;
    sayfaAc<void>(
      context,
      ad,
      (_) => _MenuDuzenle(
        grup: grup,
        onSil: () => cikar(ad, [for (final (o, _) in grup) o]),
      ),
    );
  }

  /// Tek besinler ayrı, menüyle eklenenler birlikte.
  List<List<(GunlukKayitOgesi, Besin)>> get gruplar {
    final sonuc = <Object, List<(GunlukKayitOgesi, Besin)>>{};
    for (final k in ogeler) {
      final g = k.$1.grup;
      sonuc.putIfAbsent(g == null ? 'tek${k.$1.id}' : g, () => []).add(k);
    }
    return sonuc.values.toList();
  }

  /// Sola kaydırınca çıkarır.
  Widget kaydir(String ad, List<GunlukKayitOgesi> silinen, Widget cocuk) => Dismissible(
        key: ValueKey(silinen.map((o) => o.id).join(',')),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          child: Icon(Icons.delete_outline, color: context.hata),
        ),
        onDismissed: (_) => cikar(ad, silinen),
        child: cocuk,
      );

  void menudenEkleSayfasi() {
    final gun = seciliTarih;
    sayfaAc<void>(context, 'Menüden ekle', (_) => MenuSecici(gun: gun));
  }

  @override
  Widget build(BuildContext context) {
    final bugun = DateTime.now();
    final bugunMu = ayniGun(seciliTarih, bugun);

    final tarih = '${seciliTarih.day} ${aylar[seciliTarih.month - 1]}';
    final gunAdi = gunler[seciliTarih.weekday - 1];

    if (yukleniyor) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'besin_ekle',
        onPressed: besinEkleSayfasi,
        icon: const Icon(Icons.add),
        label: const Text('Besin ekle'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Önceki gün',
                  onPressed: () => gunDegistir(-1),
                ),
                Expanded(
                  child: InkWell(
                    onTap: takvimdenSec,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          Text(bugunMu ? 'Bugün' : tarih, style: context.baslik(22)),
                          Text(bugunMu ? '$tarih $gunAdi' : gunAdi,
                              style: TextStyle(fontSize: 13, color: context.soluk)),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Sonraki gün',
                  onPressed: () => gunDegistir(1),
                ),
              ],
            ),
            if (!bugunMu)
              Center(
                child: TextButton(onPressed: bugundeDon, child: const Text('Bugüne dön')),
              ),
            const SizedBox(height: 16),
            GunOzeti(toplam: toplam, hedef: hedef, seri: seri),
            const SizedBox(height: 28),
            Row(
              children: [
                const Expanded(child: BolumBasligi('Yediklerim')),
                if (ogeler.isNotEmpty)
                  IconButton(
                    tooltip: 'Günün tüm kayıtlarını sil',
                    color: context.hata,
                    onPressed: hepsiniSil,
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: menudenEkleSayfasi,
                  icon: const Icon(Icons.playlist_add, size: 20),
                  label: const Text('Menüden ekle'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (ogeler.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Bu güne henüz besin eklenmedi.', style: TextStyle(color: context.soluk)),
              )
            else
              for (final grup in gruplar)
                if (grup.first.$1.menuAdi case final ad?)
                  kaydir(
                    ad,
                    [for (final (o, _) in grup) o],
                    _MenuGrubu(
                      grup: grup,
                      onBaslik: () => menuDuzenle(grup),
                      onOge: ogeDuzenle,
                    ),
                  )
                else
                  kaydir(
                    grup.first.$2.isim,
                    [grup.first.$1],
                    BesinSatiri(
                      isim: grup.first.$2.isim,
                      miktar: miktarYaz(grup.first.$2, grup.first.$1.miktar),
                      deger: besinDegeri(grup.first.$2, grup.first.$1.miktar),
                      onTap: () => ogeDuzenle(grup.first.$1, grup.first.$2),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

Map<String, double> _grupDegeri(List<(GunlukKayitOgesi, Besin)> grup) =>
    degerleriTopla([for (final (o, b) in grup) besinDegeri(b, o.miktar)]);

/// Menüyle eklenenler: üstte menünün adı ve toplamı, altında yenenler.
class _MenuGrubu extends StatelessWidget {
  final List<(GunlukKayitOgesi, Besin)> grup;
  final VoidCallback onBaslik;
  final void Function(GunlukKayitOgesi, Besin) onOge;
  const _MenuGrubu({required this.grup, required this.onBaslik, required this.onOge});

  @override
  Widget build(BuildContext context) {
    final deger = _grupDegeri(grup);
    final ilk = grup.first.$1;
    final yan = yanBosluk(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onBaslik,
            child: Padding(
              padding: EdgeInsets.fromLTRB(yan, 14, yan, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ilk.menuAdi!, style: context.baslik(19)),
                            Text('${sayiYaz(ilk.porsiyon ?? 1)} porsiyon',
                                style: TextStyle(fontSize: 14, color: context.soluk)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      KaloriYazisi(deger['kalori']!, boyut: 22),
                    ],
                  ),
                  const SizedBox(height: 6),
                  MakroSatiri(deger),
                ],
              ),
            ),
          ),
          Divider(
              height: 1,
              indent: yan,
              endIndent: yan,
              color: Theme.of(context).colorScheme.outlineVariant),
          const SizedBox(height: 4),
          for (final (o, b) in grup)
            InkWell(
              onTap: () => onOge(o, b),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: yan, vertical: 9),
                child: Row(
                  children: [
                    Expanded(child: Text(b.isim, style: const TextStyle(fontSize: 15))),
                    const SizedBox(width: 8),
                    Text(miktarYaz(b, o.miktar), style: TextStyle(color: context.soluk)),
                    SizedBox(
                      width: 76,
                      child: Text(
                        '${besinDegeri(b, o.miktar)['kalori']!.toStringAsFixed(0)} kcal',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Günlükteki menünün porsiyonu ve silme.
class _MenuDuzenle extends StatefulWidget {
  final List<(GunlukKayitOgesi, Besin)> grup;
  final VoidCallback onSil;
  const _MenuDuzenle({required this.grup, required this.onSil});

  @override
  State<_MenuDuzenle> createState() => _MenuDuzenleState();
}

class _MenuDuzenleState extends State<_MenuDuzenle> {
  late final double ilk = widget.grup.first.$1.porsiyon ?? 1;
  late double porsiyon = ilk;

  @override
  Widget build(BuildContext context) {
    final deger =
        _grupDegeri(widget.grup).map((ad, x) => MapEntry(ad, x * porsiyon / ilk));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KaloriYazisi(deger['kalori']!, boyut: 28),
        const SizedBox(height: 4),
        MakroSatiri(deger),
        const SizedBox(height: 18),
        PorsiyonSecici(deger: porsiyon, onDegis: (p) => setState(() => porsiyon = p)),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () async {
              if (porsiyon != ilk) {
                await gunlukPorsiyonDegistir([for (final (o, _) in widget.grup) o], porsiyon);
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Kaydet'),
          ),
        ),
        const SizedBox(height: 10),
        CikarDugmesi('Günlükten sil', onPressed: () {
          Navigator.pop(context);
          widget.onSil();
        }),
      ],
    );
  }
}

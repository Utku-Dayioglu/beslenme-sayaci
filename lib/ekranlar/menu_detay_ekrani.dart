import 'package:flutter/material.dart';

import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';
import 'besin_secici.dart';
import 'miktar_girisi.dart';
import 'ortak.dart';
import 'takvim.dart';

/// Menüyü günlüğe ekler ve "Geri al" düğmeli bildirim gösterir.
Future<void> gunlugeEkleVeBildir(
  BuildContext context,
  String ad,
  DateTime gun,
  double porsiyon,
  List<(int, double)> ogeler,
) async {
  final bildirim = ScaffoldMessenger.of(context);
  final sonuc = await gunlugeMenuEkle(tarihKodu(gun), ad, porsiyon, ogeler);
  bildirim
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text('$ad günlüğe eklendi (${gunMetni(gun)}, ${sayiYaz(sonuc.porsiyon)} porsiyon).'),
      action: SnackBarAction(label: 'Geri al', onPressed: () => sonuc.geriAl()),
    ));
}

/// O gün günlüğe eklenmiş menülerin porsiyonlarını verir, günlük değişince yeniler.
/// `gun` verilmezse bugün.
class GunlukPorsiyonlar extends StatefulWidget {
  final DateTime? gun;
  final Widget Function(BuildContext context, Map<String, double> porsiyonlar) builder;
  const GunlukPorsiyonlar({super.key, this.gun, required this.builder});

  @override
  State<GunlukPorsiyonlar> createState() => _GunlukPorsiyonlarState();
}

class _GunlukPorsiyonlarState extends State<GunlukPorsiyonlar> {
  Map<String, double> porsiyonlar = {};

  @override
  void initState() {
    super.initState();
    gunlukDegisti.addListener(yukle);
    yukle();
  }

  @override
  void dispose() {
    gunlukDegisti.removeListener(yukle);
    super.dispose();
  }

  Future<void> yukle() async {
    final p = await gunlukMenuPorsiyonlari(tarihKodu(widget.gun ?? DateTime.now()));
    if (mounted) setState(() => porsiyonlar = p);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, porsiyonlar);
}

/// Listeden ekleme: önce "+", eklendikten sonra "- 2 +". Sayıya dokununca
/// yarım porsiyon da seçilebilir.
class HizliEkle extends StatelessWidget {
  final Menu menu;
  final double porsiyon;

  /// Verilmezse bugün.
  final DateTime? gun;
  final bool bildir;
  const HizliEkle(
      {super.key, required this.menu, required this.porsiyon, this.gun, this.bildir = true});

  DateTime get tarih => gun ?? DateTime.now();

  Future<void> ekle(BuildContext context) async {
    final ogeler = await menuOgeleriGetir(menu.id);
    if (!context.mounted) return;
    final liste = [for (final (oge, _) in ogeler) (oge.besinId, oge.miktar)];
    if (bildir) {
      await gunlugeEkleVeBildir(context, menu.menuAdi, tarih, 1, liste);
    } else {
      await gunlugeMenuEkle(tarihKodu(tarih), menu.menuAdi, 1, liste);
    }
  }

  Future<void> ayarla(double yeni) =>
      gunlukMenuPorsiyonAyarla(tarihKodu(tarih), menu.menuAdi, yeni);

  void sec(BuildContext context) {
    var secilen = porsiyon;
    sayfaAc<void>(
      context,
      menu.menuAdi,
      (sayfa) => StatefulBuilder(
        builder: (context, yenile) => Column(
          children: [
            PorsiyonSecici(deger: secilen, onDegis: (p) => yenile(() => secilen = p)),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(sayfa);
                  if (secilen != porsiyon) ayarla(secilen);
                },
                child: const Text('Kaydet'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final arti = IconButton.filledTonal(
      tooltip: gun == null ? 'Bugünün günlüğüne ekle' : 'Günlüğe ekle',
      icon: const Icon(Icons.add),
      onPressed: () => ekle(context),
    );
    if (porsiyon <= 0) return arti;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          tooltip: 'Bir porsiyon azalt',
          icon: Icon(porsiyon > 1 ? Icons.remove : Icons.delete_outline),
          onPressed: () => ayarla(porsiyon - 1),
        ),
        InkWell(
          onTap: () => sec(context),
          child: Semantics(
            button: true,
            label: '${sayiYaz(porsiyon)} porsiyon, değiştir',
            excludeSemantics: true,
            child: SizedBox(
              width: 38,
              height: 44,
              child: Center(child: Text(sayiYaz(porsiyon), style: context.baslik(18))),
            ),
          ),
        ),
        arti,
      ],
    );
  }
}

/// Hazır menüler ve Menülerim listelerindeki kart.
class MenuKarti extends StatelessWidget {
  final Menu menu;
  final MenuOzeti? ozet;

  /// Bugün günlüğe eklenmiş porsiyon.
  final double bugun;
  const MenuKarti({super.key, required this.menu, required this.ozet, this.bugun = 0});

  @override
  Widget build(BuildContext context) {
    final o = ozet;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => MenuDetayEkrani(menu: menu)),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              context.tasarim == Tasarim.sade ? 0 : 18, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(menu.menuAdi, style: context.baslik(18)),
                    const SizedBox(height: 3),
                    if (o == null)
                      Text('Malzeme eklenmedi', style: TextStyle(color: context.soluk))
                    else ...[
                      Text(
                        '${o.kalori.toStringAsFixed(0)} kcal · ${o.pro.toStringAsFixed(0)} g protein',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        o.malzemeler.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: context.soluk),
                      ),
                    ],
                  ],
                ),
              ),
              if (o != null) HizliEkle(menu: menu, porsiyon: bugun),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hazır menü ve kullanıcının kendi menüsü. Hazır menüde değişiklikler yalnızca
/// bu ekranda kalır, kendi menüsünde kaydedilir.
class MenuDetayEkrani extends StatefulWidget {
  final Menu menu;
  const MenuDetayEkrani({super.key, required this.menu});

  @override
  State<MenuDetayEkrani> createState() => _MenuDetayEkraniState();
}

class _MenuDetayEkraniState extends State<MenuDetayEkrani> {
  /// Öğe id'si, besin ve bir porsiyondaki gramı.
  List<({int id, Besin besin, double gram})> ogeler = [];
  double porsiyon = 1;
  DateTime gun = DateTime.now();
  late String ad = widget.menu.menuAdi;
  bool yukleniyor = true;

  bool get benim => widget.menu.tur == 'kullanici';

  @override
  void initState() {
    super.initState();
    veriyiYukle();
  }

  Future<void> veriyiYukle() async {
    final sonuc = await menuOgeleriGetir(widget.menu.id);
    if (!mounted) return;
    setState(() {
      ogeler = [
        for (final (oge, besin) in sonuc) (id: oge.id, besin: besin, gram: oge.miktar),
      ];
      yukleniyor = false;
    });
  }

  Map<String, double> get toplam =>
      degerleriTopla([for (final o in ogeler) besinDegeri(o.besin, o.gram * porsiyon)]);

  void ogeDuzenle(({int id, Besin besin, double gram}) oge) {
    sayfaAc<void>(
      context,
      oge.besin.isim,
      (_) => MiktarDuzenle(
        besin: oge.besin,
        gram: oge.gram * porsiyon,
        birim: varsayilanBirim(oge.besin),
        silMetni: 'Menüden sil',
        onKaydet: (yeni) async {
          final gram = yeni / porsiyon;
          if (benim) await menuOgesiGuncelle(oge.id, gram);
          setState(() => ogeler = [
                for (final o in ogeler)
                  o.id == oge.id ? (id: o.id, besin: o.besin, gram: gram) : o,
              ]);
        },
        onSil: () async {
          if (benim) await menudenBesinCikar(oge.id);
          setState(() => ogeler = ogeler.where((o) => o.id != oge.id).toList());
        },
      ),
    );
  }

  void malzemeEkle() {
    sayfaAc<void>(
      context,
      'Malzeme ekle',
      (_) => BesinSecici(
        onEkle: (besin, gram) async {
          await menuyeBesinEkle(widget.menu.id, besin.id, gram / porsiyon);
          await veriyiYukle();
        },
      ),
    );
  }

  Future<void> kopyala() async {
    final isim = await isimSor(context, 'Menülerime kaydet', ad);
    if (isim == null) return;
    await menuKaydet(isim, [for (final o in ogeler) (o.besin.id, o.gram * porsiyon)]);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$isim, Menülerim\'e kaydedildi.')));
  }

  Future<void> yenidenAdlandir() async {
    final isim = await isimSor(context, 'Menü adı', ad);
    if (isim == null) return;
    await menuAdiDegistir(widget.menu.id, isim);
    if (mounted) setState(() => ad = isim);
  }

  Future<void> sil() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Menü silinsin mi?'),
        content: Text('"$ad" silinecek. Günlüğe eklenmiş kayıtlar etkilenmez.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Sil', style: TextStyle(color: context.hata)),
          ),
        ],
      ),
    );
    if (onay != true) return;
    await menuSil(widget.menu.id);
    if (mounted) Navigator.pop(context);
  }

  Future<void> gunSec() async {
    final secilen = await takvimAc(context, gun);
    if (secilen != null && mounted) setState(() => gun = secilen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(ad),
        actions: [
          if (benim)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Menü seçenekleri',
              onSelected: (islem) => islem(),
              itemBuilder: (context) => [
                PopupMenuItem(value: yenidenAdlandir, child: const Text('Yeniden adlandır')),
                PopupMenuItem(value: sil, child: const Text('Menüyü sil')),
              ],
            )
          else
            IconButton(
              tooltip: 'Menülerime kaydet',
              onPressed: ogeler.isEmpty ? null : kopyala,
              icon: const Icon(Icons.bookmark_add_outlined),
            ),
        ],
      ),
      bottomNavigationBar: ogeler.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: gunSec,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(gunMetni(gun)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => gunlugeEkleVeBildir(context, ad, gun, porsiyon,
                            [for (final o in ogeler) (o.besin.id, o.gram * porsiyon)]),
                        child: const Text('Günlüğe ekle'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                if (ogeler.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Bu menüde henüz malzeme yok. Malzeme ekledikçe toplam kalori burada görünür.',
                      style: TextStyle(color: context.soluk),
                    ),
                  )
                else ...[
                  MakroOzeti(toplam),
                  const SizedBox(height: 12),
                  PorsiyonSecici(
                    deger: porsiyon,
                    onDegis: (p) => setState(() => porsiyon = p),
                  ),
                  const SizedBox(height: 20),
                  const BolumBasligi('Malzemeler'),
                  const SizedBox(height: 6),
                  for (final o in ogeler)
                    BesinSatiri(
                      isim: o.besin.isim,
                      miktar: tarifMiktari(o.besin, o.gram * porsiyon),
                      deger: besinDegeri(o.besin, o.gram * porsiyon),
                      onTap: () => ogeDuzenle(o),
                    ),
                ],
                if (benim)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        onPressed: malzemeEkle,
                        icon: const Icon(Icons.add),
                        label: const Text('Malzeme ekle'),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Bir kaydın miktarını değiştirme ve silme. Günlük ve menüler kullanır.
class MiktarDuzenle extends StatefulWidget {
  final Besin besin;
  final double gram;
  final Porsiyon? birim;
  final String silMetni;
  final Future<void> Function(double gram) onKaydet;
  final Future<void> Function() onSil;

  const MiktarDuzenle({
    super.key,
    required this.besin,
    required this.gram,
    required this.birim,
    required this.silMetni,
    required this.onKaydet,
    required this.onSil,
  });

  @override
  State<MiktarDuzenle> createState() => _MiktarDuzenleState();
}

class _MiktarDuzenleState extends State<MiktarDuzenle> {
  late Porsiyon? birim = widget.birim;
  late final controller = TextEditingController(text: birimleYaz(widget.gram, birim));
  String? hata;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> kaydet() async {
    final gram = miktarGrama(controller.text, birim);
    if (gram == null || gram <= 0) {
      setState(() => hata = 'Geçerli bir miktar girin.');
      return;
    }
    await widget.onKaydet(gram);
    if (mounted) Navigator.pop(context);
  }

  Future<void> sil() async {
    await widget.onSil();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MiktarGirisi(
          besin: widget.besin,
          birim: birim,
          controller: controller,
          birimSec: (b) => setState(() => birim = b),
          dugme: ElevatedButton(onPressed: kaydet, child: const Text('Kaydet')),
        ),
        if (hata != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(hata!, style: TextStyle(color: context.hata)),
          ),
        const SizedBox(height: 18),
        CikarDugmesi(widget.silMetni, onPressed: sil),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';
import 'menu_detay_ekrani.dart';
import 'ortak.dart';

const _simgeler = {
  'Kahvaltı': Icons.free_breakfast_outlined,
  'Makarna': Icons.ramen_dining_outlined,
  'Tavuk ve Hindi': Icons.egg_alt_outlined,
  'Et': Icons.kebab_dining_outlined,
  'Balık ve Deniz Ürünleri': Icons.set_meal_outlined,
  'Sebze ve Bakliyat': Icons.grass,
  'Çorba': Icons.soup_kitchen_outlined,
  'Salata ve Meze': Icons.eco_outlined,
  'Ara Öğün': Icons.cookie_outlined,
  // Besin kategorileri
  'Et ve Tavuk': Icons.kebab_dining_outlined,
  'Balık': Icons.set_meal_outlined,
  'Süt Ürünleri ve Yumurta': Icons.egg_outlined,
  'Ekmek ve Tahıl': Icons.bakery_dining_outlined,
  'Sebze': Icons.grass,
  'Meyve': Icons.eco_outlined,
  'Bakliyat ve Kuruyemiş': Icons.grain,
  'Yağ, Sos ve Baharat': Icons.water_drop_outlined,
  'Atıştırmalık ve Tatlı': Icons.cookie_outlined,
  'İçecek': Icons.local_cafe_outlined,
  'Hazır Yemek': Icons.local_pizza_outlined,
};

Map<String, List<Menu>> kategorilereAyir(List<Menu> menuler) {
  final sonuc = <String, List<Menu>>{};
  for (final m in menuler) {
    sonuc.putIfAbsent(m.kategori ?? 'Diğer', () => []).add(m);
  }
  return sonuc;
}

/// Önce kategoriler ve son eklenenler görünür, arama yazılınca bütün menülerde arar.
class HazirMenulerEkrani extends StatefulWidget {
  const HazirMenulerEkrani({super.key});

  @override
  State<HazirMenulerEkrani> createState() => _HazirMenulerEkraniState();
}

class _HazirMenulerEkraniState extends State<HazirMenulerEkrani> {
  List<Menu>? menuler;
  Map<int, MenuOzeti> ozetler = {};
  List<Menu> sonEklenenler = [];
  String arama = '';

  @override
  void initState() {
    super.initState();
    gunlukDegisti.addListener(sonlariYukle);
    yukle();
  }

  @override
  void dispose() {
    gunlukDegisti.removeListener(sonlariYukle);
    super.dispose();
  }

  Future<void> yukle() async {
    final m = await hazirMenuleriListele();
    final o = await menuToplamlari();
    if (!mounted) return;
    setState(() {
      menuler = m;
      ozetler = o;
    });
    await sonlariYukle();
  }

  Future<void> sonlariYukle() async {
    final adlar = await sonMenuAdlari(10);
    if (!mounted) return;
    final hepsi = {for (final m in menuler ?? <Menu>[]) m.menuAdi: m};
    setState(() => sonEklenenler = [for (final a in adlar) ?hepsi[a]].take(3).toList());
  }

  @override
  Widget build(BuildContext context) {
    final hepsi = menuler;
    if (hepsi == null) return const Center(child: CircularProgressIndicator());

    final kategoriler = kategorilereAyir(hepsi);
    final araniyor = arama.trim().isNotEmpty;
    final liste =
        araniyor ? hepsi.where((m) => menuUyuyorMu(m, arama)).toList() : sonEklenenler;

    return SafeArea(
      child: GunlukPorsiyonlar(
        builder: (context, bugun) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            const SayfaBasligi('Hazır menüler'),
            TextField(
              textAlignVertical: TextAlignVertical.center,
              onChanged: (v) => setState(() => arama = v),
              decoration: InputDecoration(
                hintText: '${hepsi.length} menü içinde ara',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            if (!araniyor) ...[
              KategoriIzgarasi(
                kategoriler: kategoriler,
                onSec: (ad) => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        KategoriEkrani(ad: ad, menuler: kategoriler[ad]!, ozetler: ozetler),
                  ),
                ),
              ),
              if (liste.isNotEmpty) ...[
                const SizedBox(height: 24),
                const BolumBasligi('Son eklenenler'),
                const SizedBox(height: 6),
              ],
            ] else if (liste.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: Text('Aramanıza uygun menü bulunamadı.')),
              ),
            for (final m in liste)
              MenuKarti(menu: m, ozet: ozetler[m.id], bugun: bugun[m.menuAdi] ?? 0),
          ],
        ),
      ),
    );
  }
}

/// Kategori kutuları. Hazır menüler ve besin ekleme kullanır.
class KategoriIzgarasi extends StatelessWidget {
  final Map<String, List<Object>> kategoriler;
  final String birim;
  final ValueChanged<String> onSec;
  const KategoriIzgarasi(
      {super.key, required this.kategoriler, required this.onSec, this.birim = 'menü'});

  @override
  Widget build(BuildContext context) => GridView(
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          // Telefonda yazı büyütülmüşse kutu da büyür.
          mainAxisExtent: 58 + MediaQuery.textScalerOf(context).scale(72),
        ),
        children: [
          for (final MapEntry(key: ad, value: liste) in kategoriler.entries)
            Material(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(switch (context.tasarim) {
                Tasarim.halka => 22,
                Tasarim.sade => 0,
                Tasarim.pano => 14,
              }),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSec(ad),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(_simgeler[ad] ?? Icons.restaurant,
                          size: 28, color: Theme.of(context).colorScheme.onSecondaryContainer),
                      const Spacer(),
                      Text(ad,
                          maxLines: 3,
                          style: const TextStyle(
                              fontSize: 14, height: 1.15, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text('${liste.length} $birim',
                          style: TextStyle(fontSize: 12, color: context.soluk)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
}

/// Tek kategorinin menüleri.
class KategoriEkrani extends StatelessWidget {
  final String ad;
  final List<Menu> menuler;
  final Map<int, MenuOzeti> ozetler;
  const KategoriEkrani(
      {super.key, required this.ad, required this.menuler, required this.ozetler});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(ad)),
        body: GunlukPorsiyonlar(
          builder: (context, bugun) => ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            itemCount: menuler.length,
            itemBuilder: (context, i) {
              final m = menuler[i];
              return MenuKarti(menu: m, ozet: ozetler[m.id], bugun: bugun[m.menuAdi] ?? 0);
            },
          ),
        ),
      );
}

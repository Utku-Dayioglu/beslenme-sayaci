import 'package:flutter/material.dart';

import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';
import 'hazir_menuler_ekrani.dart';
import 'menu_detay_ekrani.dart';
import 'ortak.dart';

/// Günlükteki "Menüden ekle" sayfası. Kullanıcının menüleri ve hazır menüler
/// ayrı bölümlerde durur, hazır menüler önce kategoriyle seçilir.
class MenuSecici extends StatefulWidget {
  final DateTime gun;
  const MenuSecici({super.key, required this.gun});

  @override
  State<MenuSecici> createState() => _MenuSeciciState();
}

class _MenuSeciciState extends State<MenuSecici> {
  List<Menu>? benim;
  List<Menu> hazir = [];
  Map<int, MenuOzeti> ozetler = {};
  String arama = '';
  bool hazirSecili = false;
  String? kategori;

  @override
  void initState() {
    super.initState();
    yukle();
  }

  Future<void> yukle() async {
    final b = await kullaniciMenulerini();
    final h = await hazirMenuleriListele();
    final o = await menuToplamlari();
    if (!mounted) return;
    setState(() {
      ozetler = o;
      benim = b.where((m) => o.containsKey(m.id)).toList();
      hazir = h.where((m) => o.containsKey(m.id)).toList();
      hazirSecili = benim!.isEmpty;
    });
  }

  Widget bilgi(String metin) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(metin, style: TextStyle(color: context.soluk)),
      );

  List<Widget> satirlar(List<Menu> menuler, Map<String, double> porsiyonlar) => [
        for (final m in menuler)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(m.menuAdi, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${ozetler[m.id]!.kalori.toStringAsFixed(0)} kcal · '
                '${ozetler[m.id]!.pro.toStringAsFixed(0)} g protein'),
            trailing: HizliEkle(
              menu: m,
              porsiyon: porsiyonlar[m.menuAdi] ?? 0,
              gun: widget.gun,
              bildir: false,
            ),
          ),
      ];

  List<Widget> icerik(Map<String, double> porsiyonlar) {
    if (arama.trim().isNotEmpty) {
      final b = benim!.where((m) => menuUyuyorMu(m, arama)).toList();
      final h = hazir.where((m) => menuUyuyorMu(m, arama)).toList();
      return [
        if (b.isEmpty && h.isEmpty) bilgi('Aramanıza uygun menü bulunamadı.'),
        if (b.isNotEmpty) ...[const BolumBasligi('Menülerim'), ...satirlar(b, porsiyonlar)],
        if (b.isNotEmpty && h.isNotEmpty) const SizedBox(height: 16),
        if (h.isNotEmpty) ...[const BolumBasligi('Hazır menüler'), ...satirlar(h, porsiyonlar)],
      ];
    }
    if (!hazirSecili) {
      return benim!.isEmpty
          ? [bilgi('Henüz kendi menünüz yok. Menülerim sekmesinden oluşturabilirsiniz.')]
          : satirlar(benim!, porsiyonlar);
    }
    final kategoriler = kategorilereAyir(hazir);
    final acik = kategori;
    if (acik == null) {
      return [
        KategoriIzgarasi(
          kategoriler: kategoriler,
          onSec: (ad) => setState(() => kategori = ad),
        ),
      ];
    }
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
      ...satirlar(kategoriler[acik]!, porsiyonlar),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final klavye = MediaQuery.viewInsetsOf(context).bottom;
    final boy = MediaQuery.sizeOf(context).height;
    return PopScope(
      // Telefonun geri tuşu kategorinin içinden önce kategorilere döner.
      canPop: kategori == null || !hazirSecili || arama.trim().isNotEmpty,
      onPopInvokedWithResult: (kapandi, _) {
        if (!kapandi) setState(() => kategori = null);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            textAlignVertical: TextAlignVertical.center,
            onChanged: (v) => setState(() => arama = v),
            decoration: const InputDecoration(
              hintText: 'Tüm menülerde ara',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          if (arama.trim().isEmpty) ...[
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Menülerim')),
                  ButtonSegment(value: true, label: Text('Hazır menüler')),
                ],
                selected: {hazirSecili},
                onSelectionChanged: (s) => setState(() {
                  hazirSecili = s.first;
                  kategori = null;
                }),
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: ((boy - klavye) * 0.85 - 260).clamp(140.0, 460.0),
            child: benim == null
                ? const Center(child: CircularProgressIndicator())
                : GunlukPorsiyonlar(
                    gun: widget.gun,
                    builder: (context, porsiyonlar) => ListView(
                      // Bölüm değişince liste baştan başlasın.
                      key: ValueKey((hazirSecili, kategori, arama)),
                      children: icerik(porsiyonlar),
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tamam'),
            ),
          ),
        ],
      ),
    );
  }
}

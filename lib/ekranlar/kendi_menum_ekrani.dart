import 'package:flutter/material.dart';

import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';
import 'menu_detay_ekrani.dart';
import 'ortak.dart';

class KendiMenumEkrani extends StatefulWidget {
  const KendiMenumEkrani({super.key});

  @override
  State<KendiMenumEkrani> createState() => _KendiMenumEkraniState();
}

class _KendiMenumEkraniState extends State<KendiMenumEkrani> {
  List<Menu>? menuler;
  Map<int, MenuOzeti> ozetler = {};

  @override
  void initState() {
    super.initState();
    menulerDegisti.addListener(yukle);
    yukle();
  }

  @override
  void dispose() {
    menulerDegisti.removeListener(yukle);
    super.dispose();
  }

  Future<void> yukle() async {
    final m = await kullaniciMenulerini();
    final o = await menuToplamlari();
    if (!mounted) return;
    setState(() {
      menuler = m;
      ozetler = o;
    });
  }

  Future<void> yeniMenu() async {
    final isim = await isimSor(context, 'Yeni menü', '');
    if (isim == null) return;
    final menu = await menuOlustur(isim);
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => MenuDetayEkrani(menu: menu)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final liste = menuler;
    if (liste == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'yeni_menu',
        onPressed: yeniMenu,
        icon: const Icon(Icons.add),
        label: const Text('Yeni menü'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
          children: [
            const SayfaBasligi('Menülerim'),
            if (liste.isEmpty)
              Text(
                'Sık yediğiniz öğünleri menü olarak kaydedin, sonra tek dokunuşla günlüğe ekleyin. '
                'Hazır menüleri de buraya kaydedebilirsiniz.',
                style: TextStyle(fontSize: 15, height: 1.4, color: context.soluk),
              )
            else
              GunlukPorsiyonlar(
                builder: (context, bugun) => Column(
                  children: [
                    for (final m in liste)
                      MenuKarti(menu: m, ozet: ozetler[m.id], bugun: bugun[m.menuAdi] ?? 0),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

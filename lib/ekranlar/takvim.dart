import 'package:flutter/material.dart';

import '../tema.dart';
import '../veri_islemleri.dart';
import 'ortak.dart';

const aylar = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos',
  'Eylül', 'Ekim', 'Kasım', 'Aralık',
];
const gunler = [
  'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar',
];

final _ilkGun = DateTime(2026, 7, 1);
final _sonGun = DateTime(2030, 12, 31);

bool ayniGun(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "Bugün", "Dün" ya da "5 Aralık".
String gunMetni(DateTime gun) {
  final b = DateTime.now();
  if (ayniGun(gun, b)) return 'Bugün';
  if (ayniGun(gun, DateTime(b.year, b.month, b.day - 1))) return 'Dün';
  return '${gun.day} ${aylar[gun.month - 1]}';
}

/// Uygulamanın kendi takvimi. Kayıt olan günlerde hedefin ne kadarının
/// dolduğu görünür. Vazgeçilirse null döner.
Future<DateTime?> takvimAc(BuildContext context, DateTime secili) async {
  final kaloriler = await gunlereGoreKalori();
  final hedef = (await hedefGetir())?.kalori ?? 0;
  if (!context.mounted) return null;
  return sayfaAc<DateTime>(
    context,
    null,
    (_) => _Takvim(secili: secili, kaloriler: kaloriler, hedef: hedef),
  );
}

class _Takvim extends StatefulWidget {
  final DateTime secili;
  final Map<String, double> kaloriler;
  final double hedef;
  const _Takvim({required this.secili, required this.kaloriler, required this.hedef});

  @override
  State<_Takvim> createState() => _TakvimState();
}

class _TakvimState extends State<_Takvim> {
  late DateTime ay = DateTime(widget.secili.year, widget.secili.month);

  void _ayDegistir(int fark) => setState(() => ay = DateTime(ay.year, ay.month + fark));

  @override
  Widget build(BuildContext context) {
    final bosluk = ay.weekday - 1; // Hafta pazartesi başlar.
    final gunSayisi = DateTime(ay.year, ay.month + 1, 0).day;
    final geri = ay.isAfter(_ilkGun);
    final ileri = DateTime(ay.year, ay.month + 1).isBefore(_sonGun);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${aylar[ay.month - 1]} ${ay.year}', style: context.baslik(24)),
            ),
            IconButton(
              tooltip: 'Önceki ay',
              onPressed: geri ? () => _ayDegistir(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Sonraki ay',
              onPressed: ileri ? () => _ayDegistir(1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final g in const ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'])
              Expanded(
                child: Text(g,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: context.soluk)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        // Ay değişince sayfa boyu oynamasın diye hep 6 hafta.
        for (var hafta = 0; hafta < 6; hafta++)
          Row(
            children: [
              for (var g = 0; g < 7; g++)
                Expanded(
                  child: SizedBox(height: 48, child: _hucre(hafta * 7 + g - bosluk + 1, gunSayisi)),
                ),
            ],
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                widget.hedef > 0 ? 'İşaretler, günlük kalori hedefinin ne kadarına ulaşıldığını gösterir.' : '',
                style: TextStyle(fontSize: 12, color: context.soluk),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, DateTime.now()),
              child: const Text('Bugün'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _hucre(int gun, int gunSayisi) {
    if (gun < 1 || gun > gunSayisi) return const SizedBox.shrink();
    final tarih = DateTime(ay.year, ay.month, gun);
    if (tarih.isBefore(_ilkGun)) {
      return Center(child: Text('$gun', style: TextStyle(color: context.soluk.withAlpha(110))));
    }
    final secili = ayniGun(tarih, widget.secili);
    final bugun = ayniGun(tarih, DateTime.now());
    final kalori = widget.kaloriler[tarihKodu(tarih)] ?? 0;
    final oran = widget.hedef > 0 ? (kalori / widget.hedef).clamp(0.0, 1.0) : 0.0;
    final asildi = widget.hedef > 0 && kalori > widget.hedef * 1.2;
    final dolgu = asildi ? context.hata : context.vurgu;
    final yazi = Text(
      '$gun',
      style: TextStyle(
        fontSize: 15,
        fontWeight: secili || bugun ? FontWeight.w700 : FontWeight.w400,
        color: secili
            ? Theme.of(context).colorScheme.onPrimary
            : bugun
                ? context.vurgu
                : null,
      ),
    );
    final halka = context.tasarim == Tasarim.halka;
    final kose = BorderRadius.circular(context.tasarim == Tasarim.pano ? 10 : 0);
    return Semantics(
      button: true,
      selected: secili,
      label: '$gun ${aylar[ay.month - 1]}${kalori > 0 ? ', ${kalori.toStringAsFixed(0)} kcal' : ''}',
      excludeSemantics: true,
      child: InkResponse(
        radius: 24,
        onTap: () => Navigator.pop(context, tarih),
        child: Center(
          child: SizedBox.square(
            dimension: 42,
            child: CustomPaint(
              painter: halka && kalori > 0 ? HalkaCizimi(oran, dolgu, 3) : null,
              child: Container(
                margin: const EdgeInsets.all(5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: secili ? context.vurgu : null,
                  shape: halka ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: halka ? null : kose,
                ),
                child: halka || kalori <= 0
                    ? yazi
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          yazi,
                          Container(
                            width: 22,
                            height: 4,
                            alignment: Alignment.centerLeft,
                            color: (secili ? Theme.of(context).colorScheme.onPrimary : dolgu)
                                .withAlpha(70),
                            child: FractionallySizedBox(
                              widthFactor: oran,
                              child: Container(
                                  color: secili
                                      ? Theme.of(context).colorScheme.onPrimary
                                      : dolgu),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

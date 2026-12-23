import 'dart:math';

import 'package:flutter/material.dart';

import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';

/// Tasarıma göre görünümü değişen ortak parçalar.

class SayfaBasligi extends StatelessWidget {
  final String metin;
  const SayfaBasligi(this.metin, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 12),
        child: Text(metin, style: context.baslik(30)),
      );
}

class BolumBasligi extends StatelessWidget {
  final String metin;
  const BolumBasligi(this.metin, {super.key});

  @override
  Widget build(BuildContext context) => Text(metin, style: context.baslik(19));
}

/// Alttan açılan sayfa. Klavye açılınca içerik üstte kalır.
Future<T?> sayfaAc<T>(BuildContext context, String? baslik, WidgetBuilder icerik) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (baslik != null) ...[
              Text(baslik, style: context.baslik(24)),
              const SizedBox(height: 14),
            ],
            icerik(context),
          ],
        ),
      ),
    ),
  );
}

/// Menü adı sorar. Boş bırakılır ya da vazgeçilirse null döner.
Future<String?> isimSor(BuildContext context, String baslik, String ilk,
    {String ipucu = 'Örn. Kahvaltım'}) async {
  final isim = await sayfaAc<String>(context, baslik, (_) => _IsimGirisi(ilk, ipucu));
  return isim == null || isim.trim().isEmpty ? null : isim.trim();
}

class _IsimGirisi extends StatefulWidget {
  final String ilk;
  final String ipucu;
  const _IsimGirisi(this.ilk, this.ipucu);

  @override
  State<_IsimGirisi> createState() => _IsimGirisiState();
}

class _IsimGirisiState extends State<_IsimGirisi> {
  late final controller = TextEditingController(text: widget.ilk);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: widget.ipucu),
              onSubmitted: (v) => Navigator.pop(context, v),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Kaydet'),
          ),
        ],
      );
}

class _Makro {
  final String ad;
  final double yenen;
  final double hedef;
  final Color renk;
  const _Makro(this.ad, this.yenen, this.hedef, this.renk);

  double get oran => hedef <= 0 ? 0 : (yenen / hedef).clamp(0.0, 1.0);
  String get metin => hedef <= 0
      ? '${yenen.toStringAsFixed(0)} g'
      : '${yenen.toStringAsFixed(0)} / ${hedef.toStringAsFixed(0)} g';
}

/// Günün özeti: kalan kalori ve makrolar.
class GunOzeti extends StatelessWidget {
  final Map<String, double> toplam;
  final KullaniciHedef? hedef;
  final int seri;

  const GunOzeti({super.key, required this.toplam, required this.hedef, required this.seri});

  @override
  Widget build(BuildContext context) {
    final yenen = toplam['kalori']!;
    final hedefKalori = hedef?.kalori ?? 0;
    final kalan = hedefKalori - yenen;
    final hedefVar = hedefKalori > 0;
    final sayi = (hedefVar ? kalan.abs() : yenen).toStringAsFixed(0);
    final altYazi = !hedefVar
        ? 'kcal alındı'
        : kalan >= 0
            ? 'kcal kaldı'
            : 'kcal fazla';
    final ayrinti = [
      hedefVar
          ? 'Alınan ${yenen.toStringAsFixed(0)} · Hedef ${hedefKalori.toStringAsFixed(0)}'
          : 'Kalan kaloriyi görmek için Ayarlar\'dan hedef belirleyin.',
      if (seri > 0) '$seri gündür hedefte',
    ].join(' · ');
    final oran = hedefVar ? (yenen / hedefKalori).clamp(0.0, 1.0) : 0.0;
    final asildi = hedefVar && kalan < 0;
    final makrolar = [
      _Makro('Protein', toplam['pro']!, hedef?.pro ?? 0, context.protein),
      _Makro('Karbonhidrat', toplam['karb']!, hedef?.karb ?? 0, context.karbonhidrat),
      _Makro('Yağ', toplam['yag']!, hedef?.yag ?? 0, context.yag),
    ];
    return switch (context.tasarim) {
      Tasarim.halka => _halka(context, sayi, altYazi, ayrinti, oran, asildi, makrolar),
      Tasarim.sade => _sade(context, sayi, altYazi, ayrinti, oran, asildi, makrolar),
      Tasarim.pano => _pano(context, sayi, altYazi, yenen, hedefKalori, oran, asildi, makrolar),
    };
  }

  Widget _halka(BuildContext context, String sayi, String altYazi, String ayrinti,
      double oran, bool asildi, List<_Makro> makrolar) {
    return Column(
      children: [
        SizedBox.square(
          dimension: 224,
          child: CustomPaint(
            painter: HalkaCizimi(oran, asildi ? context.hata : context.vurgu, 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(sayi, style: context.baslik(52).copyWith(height: 1)),
                const SizedBox(height: 4),
                Text(altYazi, style: TextStyle(fontSize: 15, color: context.soluk)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(ayrinti, textAlign: TextAlign.center, style: TextStyle(color: context.soluk)),
        const SizedBox(height: 18),
        Row(
          children: [
            for (final m in makrolar)
              Expanded(
                child: Column(
                  children: [
                    SizedBox.square(
                      dimension: 64,
                      child: CustomPaint(
                        painter: HalkaCizimi(m.oran, m.renk, 7),
                        child: Center(
                          child: Text(m.yenen.toStringAsFixed(0),
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(m.ad, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    Text(m.metin, style: TextStyle(fontSize: 12, color: context.soluk)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _sade(BuildContext context, String sayi, String altYazi, String ayrinti,
      double oran, bool asildi, List<_Makro> makrolar) {
    Widget cizgi(double oran, Color renk, double kalinlik) => SizedBox(
          height: kalinlik,
          child: Stack(
            children: [
              Positioned.fill(
                child: Center(child: Container(height: 1, color: context.soluk.withAlpha(70))),
              ),
              FractionallySizedBox(widthFactor: oran, child: Container(color: renk)),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(sayi,
                  style: context.baslik(96).copyWith(
                      height: 1, letterSpacing: -3, color: asildi ? context.hata : null)),
              const SizedBox(width: 10),
              Text(altYazi, style: context.baslik(22)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(ayrinti, style: TextStyle(color: context.soluk)),
        const SizedBox(height: 16),
        cizgi(oran, asildi ? context.hata : context.vurgu, 5),
        const SizedBox(height: 10),
        for (final m in makrolar) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                Expanded(child: Text(m.ad, style: const TextStyle(fontSize: 16))),
                Text(m.metin, style: context.baslik(18)),
              ],
            ),
          ),
          cizgi(m.oran, m.renk, 3),
        ],
      ],
    );
  }

  /// Solda kalan kalori, sağda üst üste üç makro kutusu.
  Widget _pano(BuildContext context, String sayi, String altYazi, double yenen, double hedefKalori,
      double oran, bool asildi, List<_Makro> makrolar) {
    final renk = asildi ? context.hata : context.vurgu;
    final kart = Theme.of(context).cardTheme;
    Widget cubuk(double oran, Color renk, double kalinlik) => ClipRRect(
          borderRadius: BorderRadius.circular(kalinlik),
          child: Container(
            height: kalinlik,
            color: renk.withAlpha(45),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: oran,
              child: Container(
                decoration:
                    BoxDecoration(color: renk, borderRadius: BorderRadius.circular(kalinlik)),
              ),
            ),
          ),
        );
    Widget kutu(Widget cocuk) => Material(
          color: kart.color,
          shape: kart.shape,
          child: Padding(padding: const EdgeInsets.all(14), child: cocuk),
        );
    Widget satir(String ad, double kalori) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(child: Text(ad, style: TextStyle(fontSize: 14, color: context.soluk))),
              Text(kalori.toStringAsFixed(0),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
        );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 11,
            child: kutu(
              // Üç parça kutunun boyuna eşit yayılır, büyük boşluk kalmaz.
              Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.local_fire_department_outlined, size: 24, color: renk),
                      const SizedBox(width: 6),
                      const Text('Kalori',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(sayi,
                            style: context.baslik(68).copyWith(
                                height: 1.05,
                                letterSpacing: -2,
                                color: asildi ? context.hata : null)),
                      ),
                      Text(altYazi,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                      if (seri > 0)
                        Text('$seri gündür hedefte',
                            style: TextStyle(fontSize: 13, color: context.soluk)),
                    ],
                  ),
                  if (hedefKalori > 0)
                    Column(
                      children: [
                        satir('Alınan', yenen),
                        satir('Hedef', hedefKalori),
                        const SizedBox(height: 4),
                        cubuk(oran, renk, 12),
                      ],
                    )
                  else
                    Text('Kalan kaloriyi görmek için Ayarlar\'dan hedef belirleyin.',
                        style: TextStyle(fontSize: 13, color: context.soluk)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 9,
            child: Column(
              children: [
                for (final (i, m) in makrolar.indexed) ...[
                  if (i > 0) const SizedBox(height: 10),
                  kutu(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.ad,
                            style: TextStyle(fontSize: 13, color: context.soluk)),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(m.metin, style: context.baslik(19)),
                        ),
                        const SizedBox(height: 8),
                        cubuk(m.oran, m.renk, 7),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HalkaCizimi extends CustomPainter {
  final double oran;
  final Color renk;
  final double kalinlik;
  HalkaCizimi(this.oran, this.renk, this.kalinlik);

  @override
  void paint(Canvas canvas, Size size) {
    final alan = (Offset.zero & size).deflate(kalinlik / 2);
    final kalem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = kalinlik;
    canvas.drawArc(alan, 0, 2 * pi, false, kalem..color = renk.withAlpha(45));
    if (oran > 0) canvas.drawArc(alan, -pi / 2, 2 * pi * oran, false, kalem..color = renk);
  }

  @override
  bool shouldRepaint(HalkaCizimi eski) =>
      eski.oran != oran || eski.renk != renk || eski.kalinlik != kalinlik;
}

/// Yan yana protein, karbonhidrat ve yağ: renkli nokta, gram ve ad.
class MakroSatiri extends StatelessWidget {
  final Map<String, double> deger;
  const MakroSatiri(this.deger, {super.key});

  @override
  Widget build(BuildContext context) {
    final makrolar = [
      ('Protein', deger['pro']!, context.protein),
      ('Karb.', deger['karb']!, context.karbonhidrat),
      ('Yağ', deger['yag']!, context.yag),
    ];
    return Wrap(
      spacing: 14,
      runSpacing: 2,
      children: [
        for (final (ad, gram, renk) in makrolar)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 5),
                decoration: BoxDecoration(color: renk, shape: BoxShape.circle),
              ),
              Text('${gram.toStringAsFixed(0)} g',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              Text(' $ad', style: TextStyle(fontSize: 13, color: context.soluk)),
            ],
          ),
      ],
    );
  }
}

/// Bir besin: isim, miktar, kalori ve makrolar. Dokununca düzenlenir.
class BesinSatiri extends StatelessWidget {
  final String isim;
  final String miktar;
  final Map<String, double> deger;
  final VoidCallback onTap;

  const BesinSatiri(
      {super.key,
      required this.isim,
      required this.miktar,
      required this.deger,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: yanBosluk(context), vertical: 13),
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
                        Text(isim,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        Text(miktar, style: TextStyle(fontSize: 14, color: context.soluk)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  KaloriYazisi(deger['kalori']!),
                ],
              ),
              const SizedBox(height: 6),
              MakroSatiri(deger),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kart içi yan boşluk. Sade'de kart kutusu olmadığı için yok.
double yanBosluk(BuildContext context) => context.tasarim == Tasarim.sade ? 0 : 16;

class KaloriYazisi extends StatelessWidget {
  final double kalori;
  final double boyut;
  const KaloriYazisi(this.kalori, {super.key, this.boyut = 20});

  @override
  Widget build(BuildContext context) => Text(
        '${kalori.toStringAsFixed(0)} kcal',
        style: context
            .baslik(boyut),
      );
}

/// "Porsiyon  -  1,5  +"
class PorsiyonSecici extends StatelessWidget {
  final double deger;
  final ValueChanged<double> onDegis;
  const PorsiyonSecici({super.key, required this.deger, required this.onDegis});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const Expanded(child: BolumBasligi('Porsiyon')),
          IconButton.filledTonal(
            tooltip: 'Azalt',
            onPressed: deger > 0.5 ? () => onDegis(deger - 0.5) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 56,
            child: Text(sayiYaz(deger), textAlign: TextAlign.center, style: context.baslik(22)),
          ),
          IconButton.filledTonal(
            tooltip: 'Artır',
            onPressed: deger < 20 ? () => onDegis(deger + 0.5) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      );
}

/// Sayfaların altındaki kırmızı "çıkar" düğmesi.
class CikarDugmesi extends StatelessWidget {
  final String metin;
  final VoidCallback onPressed;
  const CikarDugmesi(this.metin, {super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: context.hata.withAlpha(28),
            foregroundColor: context.hata,
          ),
          icon: const Icon(Icons.delete_outline),
          label: Text(metin),
        ),
      );
}

/// Bir besinin ya da menünün kalori ve makroları.
class MakroOzeti extends StatelessWidget {
  final Map<String, double> deger;
  const MakroOzeti(this.deger, {super.key});

  @override
  Widget build(BuildContext context) {
    final kalori = '${deger['kalori']!.toStringAsFixed(0)} kcal';
    final makrolar = [
      ('Protein', '${sayiYaz(deger['pro']!)} g', context.protein),
      ('Karbonhidrat', '${sayiYaz(deger['karb']!)} g', context.karbonhidrat),
      ('Yağ', '${sayiYaz(deger['yag']!)} g', context.yag),
    ];
    if (context.tasarim == Tasarim.sade) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(kalori, style: context.baslik(44)),
          for (final m in makrolar)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Expanded(child: Text(m.$1, style: const TextStyle(fontSize: 16))),
                  Text(m.$2, style: context.baslik(18)),
                ]),
              ),
            ),
        ],
      );
    }
    final pano = context.tasarim == Tasarim.pano;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: pano ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            Text(kalori, style: context.baslik(pano ? 44 : 36)),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final m in makrolar)
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          pano ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                      children: [
                        Container(
                            width: 28,
                            height: 5,
                            margin: const EdgeInsets.only(bottom: 6),
                            decoration: BoxDecoration(
                                color: m.$3, borderRadius: BorderRadius.circular(3)),
                          ),
                        Text(m.$2,
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700)),
                        Text(m.$1,
                            style: TextStyle(fontSize: 12, color: context.soluk)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Alt gezinme çubuğu.
class AltGezinme extends StatelessWidget {
  final int secili;
  final ValueChanged<int> onSec;
  const AltGezinme({super.key, required this.secili, required this.onSec});

  static const _sekmeler = [
    (Icons.restaurant, 'Hazır'),
    (Icons.bookmark_outline, 'Menülerim'),
    (Icons.today_outlined, 'Günlük'),
    (Icons.monitor_weight_outlined, 'Vücut'),
    (Icons.settings_outlined, 'Ayarlar'),
  ];

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final kart = Theme.of(context).navigationBarTheme.backgroundColor;

    Widget dugme(int i, Widget cocuk) => Semantics(
          button: true,
          selected: i == secili,
          label: _sekmeler[i].$2,
          excludeSemantics: true,
          child: InkWell(onTap: () => onSec(i), child: cocuk),
        );

    switch (context.tasarim) {
      case Tasarim.halka:
        return SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Material(
              color: kart,
              shape: StadiumBorder(side: BorderSide(color: renkler.outlineVariant)),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Row(
                  children: [
                    for (var i = 0; i < _sekmeler.length; i++)
                      Expanded(
                        flex: i == secili ? 9 : 5,
                        child: Material(
                          color: i == secili ? renkler.primary : Colors.transparent,
                          shape: const StadiumBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: dugme(
                            i,
                            SizedBox(
                              height: 48,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(_sekmeler[i].$1,
                                      size: 22,
                                      color: i == secili ? renkler.onPrimary : context.soluk),
                                  if (i == secili) ...[
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(_sekmeler[i].$2,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: renkler.onPrimary)),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      case Tasarim.sade:
        return Material(
          color: renkler.surface,
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                for (var i = 0; i < _sekmeler.length; i++)
                  Expanded(
                    child: dugme(
                      i,
                      Container(
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: i == secili ? renkler.primary : context.soluk.withAlpha(70),
                              width: i == secili ? 3 : 1,
                            ),
                          ),
                        ),
                        child: Text(_sekmeler[i].$2,
                            maxLines: 1,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: i == secili ? FontWeight.w700 : FontWeight.w400,
                                color: i == secili ? renkler.onSurface : context.soluk)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      case Tasarim.pano:
        return Material(
          color: kart,
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                for (var i = 0; i < _sekmeler.length; i++)
                  Expanded(
                    child: dugme(
                      i,
                      SizedBox(
                        height: 70,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 52,
                              height: 32,
                              decoration: BoxDecoration(
                                color: i == secili ? renkler.primary : null,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(_sekmeler[i].$1,
                                  size: 22,
                                  color: i == secili ? renkler.onPrimary : context.soluk),
                            ),
                            const SizedBox(height: 4),
                            Text(_sekmeler[i].$2,
                                maxLines: 1,
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: i == secili ? FontWeight.w700 : FontWeight.w500,
                                    color: i == secili ? renkler.onSurface : context.soluk)),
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
}

import 'package:flutter/material.dart';

import '../tema.dart';
import 'ortak.dart';

class TemaEkrani extends StatelessWidget {
  const TemaEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final parlaklik = Theme.of(context).brightness;
    return Scaffold(
      appBar: AppBar(title: const Text('Görünüm')),
      body: ValueListenableBuilder(
        valueListenable: temaSecimi,
        builder: (context, secim, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const BolumBasligi('Tasarım'),
            const SizedBox(height: 8),
            for (final t in Tasarim.values)
              _TasarimKarti(tasarim: t, secili: t == secim.tasarim),
            const SizedBox(height: 24),
            const BolumBasligi('Renk'),
            const SizedBox(height: 12),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.dark, label: Text('Koyu')),
                ButtonSegment(value: ThemeMode.light, label: Text('Açık')),
                ButtonSegment(value: ThemeMode.system, label: Text('Sistem')),
              ],
              selected: {secim.mod},
              onSelectionChanged: (s) => temaKaydet(mod: s.first),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                for (final t in temalar)
                  _TemaKarti(
                    tema: t,
                    veri: temaVerisi(t, parlaklik),
                    secili: t.kod == secim.tema,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tasarımın küçük krokisi, adı ve açıklaması.
class _TasarimKarti extends StatelessWidget {
  final Tasarim tasarim;
  final bool secili;
  const _TasarimKarti({required this.tasarim, required this.secili});

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final sayi = tasarim.baslik(26).copyWith(color: renkler.onSurface, height: 1);
    final kroki = switch (tasarim) {
      Tasarim.halka => Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: context.vurgu, width: 7),
          ),
          child: Text('850', style: sayi.copyWith(fontSize: 20)),
        ),
      Tasarim.sade => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: FittedBox(child: Text('850', style: sayi.copyWith(fontSize: 38))),
            ),
            const SizedBox(height: 6),
            Container(height: 3, width: 46, color: context.vurgu),
            const SizedBox(height: 7),
            Container(height: 1, color: context.soluk),
          ],
        ),
      Tasarim.pano => Row(
          children: [
            Expanded(
              flex: 3,
              child: Container(
                height: 64,
                alignment: Alignment.center,
                decoration:
                    BoxDecoration(color: context.vurgu, borderRadius: BorderRadius.circular(8)),
                child: Text('850',
                    style: sayi.copyWith(fontSize: 18, color: renkler.onPrimary)),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              flex: 2,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final (i, renk)
                      in [context.protein, context.karbonhidrat, context.yag].indexed)
                    Container(
                      height: 18.6,
                      margin: EdgeInsets.only(top: i == 0 ? 0 : 4),
                      decoration:
                          BoxDecoration(color: renk, borderRadius: BorderRadius.circular(5)),
                    ),
                ],
              ),
            ),
          ],
        ),
    };
    return Semantics(
      button: true,
      selected: secili,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Material(
          color: Theme.of(context).navigationBarTheme.backgroundColor,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: secili ? context.vurgu : renkler.outlineVariant,
              width: secili ? 3 : 1,
            ),
          ),
          child: InkWell(
            onTap: () => temaKaydet(tasarim: tasarim),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  SizedBox(width: 76, height: 76, child: kroki),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tasarim.ad,
                            style: tasarim.baslik(20).copyWith(color: renkler.onSurface)),
                        const SizedBox(height: 2),
                        Text(tasarim.aciklama, style: TextStyle(color: context.soluk)),
                      ],
                    ),
                  ),
                  if (secili) Icon(Icons.check_circle, color: context.vurgu),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Temanın kendi renkleriyle çizilen küçük önizleme.
class _TemaKarti extends StatelessWidget {
  final UygulamaTemasi tema;
  final ThemeData veri;
  final bool secili;

  const _TemaKarti({required this.tema, required this.veri, required this.secili});

  @override
  Widget build(BuildContext context) {
    final r = veri.colorScheme;
    Widget cubuk(double oran, Color renk) => FractionallySizedBox(
          widthFactor: oran,
          child: Container(
            height: 7,
            decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(4)),
          ),
        );
    return Semantics(
      selected: secili,
      button: true,
      child: Material(
        color: r.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: secili ? context.vurgu : Theme.of(context).colorScheme.outlineVariant,
            width: secili ? 3 : 1,
          ),
        ),
        child: InkWell(
          onTap: () => temaKaydet(tema: tema.kod),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(tema.ad,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: r.onSurface, fontWeight: FontWeight.bold)),
                    ),
                    if (secili) Icon(Icons.check_circle, size: 18, color: r.primary),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: veri.navigationBarTheme.backgroundColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        cubuk(0.9, r.primary),
                        cubuk(0.6, r.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../database.dart';
import '../tema.dart';
import '../veri_islemleri.dart';
import 'ortak.dart';

/// Miktar kutusu ve yanındaki düğme. Besinin porsiyonları varsa üstünde
/// "Gram / adet = 50 g" gibi birim seçenekleri çıkar. Sıvılarda gram yerine ml.
class MiktarGirisi extends StatelessWidget {
  final Besin? besin;
  final Porsiyon? birim;
  final TextEditingController controller;
  final ValueChanged<Porsiyon?> birimSec;
  final Widget dugme;

  const MiktarGirisi({
    super.key,
    required this.besin,
    required this.birim,
    required this.controller,
    required this.birimSec,
    required this.dugme,
  });

  void _sec(Porsiyon? yeni) {
    if (yeni == birim) return;
    // 200 gram yazılıyken "adet"e geçince 200 adet olmasın.
    controller.text = yeni == null || yeni.ad == 'ml' ? '' : '1';
    birimSec(yeni);
  }

  @override
  Widget build(BuildContext context) {
    final b = besin;
    final secenekler = b == null ? const <Porsiyon?>[] : birimSecenekleri(b);
    String etiket(Porsiyon? p) {
      if (p == null) return 'Gram';
      // "su bardağı (200 ml)" ölçüsünü zaten söylüyor.
      if (p.ad.contains('ml')) return p.ad;
      return '${p.ad} = ${miktarYaz(b!, p.gram)}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (secenekler.length > 1) ...[
          Wrap(
            spacing: 8,
            children: [
              for (final p in secenekler)
                ChoiceChip(
                  label: Text(etiket(p)),
                  selected: birim == p,
                  onSelected: (_) => _sec(p),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  hintText: birim == null
                      ? 'Gram'
                      : birim!.ad == 'ml'
                          ? 'Mililitre'
                          : 'Miktar',
                ),
              ),
            ),
            const SizedBox(width: 8),
            dugme,
          ],
        ),
        if (b != null)
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, deger, _) {
              final gram = miktarGrama(deger.text, birim);
              final yazildi = gram != null && gram > 0;
              // Miktar yazılmadan önce 100 g ya da 100 ml'nin değeri görünür.
              final gosterilen = yazildi ? gram : 100.0 * (mlBirimi(b)?.gram ?? 1);
              final degerler = besinDegeri(b, gosterilen);
              return Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${yazildi ? 'Toplam ' : ''}${miktarYaz(b, gosterilen)}${yazildi ? '' : ' için'}',
                        style: TextStyle(color: context.soluk)),
                    KaloriYazisi(degerler['kalori']!, boyut: 28),
                    const SizedBox(height: 4),
                    MakroSatiri(degerler),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

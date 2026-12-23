import 'package:flutter/material.dart';

import '../tema.dart';
import '../veri_islemleri.dart';
import 'ayarlar_ekrani.dart';
import 'vucut_ekrani.dart';

/// İlk açılış: tanıtım, kişisel bilgiler ve hedef. Hepsi geçilebilir.
/// Daha önce girilmiş bilgiler dolu gelir, değiştirilmeyen şey yeniden yazılmaz.
class KarsilamaEkrani extends StatefulWidget {
  const KarsilamaEkrani({super.key});

  @override
  State<KarsilamaEkrani> createState() => _KarsilamaEkraniState();
}

class _KarsilamaEkraniState extends State<KarsilamaEkrani> {
  final olcum = GlobalKey<OlcumFormuState>();
  final hedef = GlobalKey<HedefFormuState>();
  final adC = TextEditingController(text: profil.value.ad ?? '');
  int adim = 0;

  @override
  void dispose() {
    adC.dispose();
    super.dispose();
  }

  Future<void> bitir() async {
    final gezgin = Navigator.of(context);
    await profilKaydet(adC.text);
    // Ayarlar'dan açıldıysa geri dön, ilk açılışta ana ekran kendisi gelir.
    if (gezgin.canPop()) gezgin.pop();
  }

  Future<void> ileri() async {
    if (adim == 1 && olcum.currentState!.degisti && !await olcum.currentState!.kaydet()) return;
    if (adim == 2) {
      if (hedef.currentState!.degisti && !await hedef.currentState!.kaydet()) return;
      return bitir();
    }
    if (mounted) setState(() => adim++);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: adim == 0,
      onPopInvokedWithResult: (cikti, _) {
        if (!cikti) setState(() => adim--);
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Expanded(
                        child: Container(
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i <= adim ? context.vurgu : context.soluk.withAlpha(60),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, alan) => SingleChildScrollView(
                      key: ValueKey(adim),
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: (alan.maxHeight - 48).clamp(0, 4000)),
                        child: [_tanitim, _bilgiler, _hedef][adim](context),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: ileri,
                    child: Text(['Başla', 'Devam et', 'Tamamla'][adim]),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: adim == 1 ? () => setState(() => adim = 2) : bitir,
                  child: const Text('Atla'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tanitim(BuildContext context) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset('assets/icon/logo.png', width: 190, height: 190),
          const SizedBox(height: 28),
          Text('Beslenme Sayacı', textAlign: TextAlign.center, style: context.baslik(32)),
          const SizedBox(height: 10),
          Text(
            'Yediklerinizi kaydedin, kalan kalorinizi ve makrolarınızı takip edin.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, height: 1.4, color: context.soluk),
          ),
          const SizedBox(height: 28),
          Text(
            'Üyelik gerekmez. Bilgileriniz yalnızca bu telefonda saklanır.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.soluk),
          ),
        ],
      );

  Widget _bilgiler(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sizi tanıyalım', style: context.baslik(30)),
          const SizedBox(height: 20),
          TextField(
            controller: adC,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Adınız'),
          ),
          const SizedBox(height: 16),
          OlcumFormu(key: olcum),
        ],
      );

  Widget _hedef(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Günlük hedefiniz', style: context.baslik(30)),
          const SizedBox(height: 8),
          Text(
            'Bel ve boyun ölçünüzü girdiyseniz hedefinizi hesaplayabiliriz. Dilerseniz kendiniz de yazabilirsiniz.',
            style: TextStyle(fontSize: 15, height: 1.4, color: context.soluk),
          ),
          const SizedBox(height: 20),
          FilledButton.tonalIcon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const KaloriHesaplaEkrani()),
            ),
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Hedefimi hesapla'),
          ),
          const SizedBox(height: 20),
          HedefFormu(key: hedef),
        ],
      );
}

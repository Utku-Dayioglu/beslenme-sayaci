import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'database.dart';
import 'tema.dart';
import 'veri_yukleyici.dart';
import 'ekranlar/gunluk_ekrani.dart';
import 'ekranlar/hazir_menuler_ekrani.dart';
import 'ekranlar/kendi_menum_ekrani.dart';
import 'ekranlar/karsilama_ekrani.dart';
import 'ekranlar/vucut_ekrani.dart';
import 'veri_islemleri.dart';
import 'ekranlar/ayarlar_ekrani.dart';
import 'ekranlar/ortak.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

late AppDatabase database;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
        ['Nunito'], await rootBundle.loadString('assets/fonts/Nunito-OFL.txt'));
  });
  database = AppDatabase();
  await VeriYukleyici(database).guncelle();
  await temaYukle();
  await profilYukle();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: temaSecimi,
      builder: (context, secim, _) => MaterialApp(
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('tr', 'TR')],
        title: 'Beslenme Sayacı',
        debugShowCheckedModeBanner: false,
        theme: temaVerisi(temaBul(secim.tema), Brightness.light, secim.tasarim),
        darkTheme: temaVerisi(temaBul(secim.tema), Brightness.dark, secim.tasarim),
        themeMode: secim.mod,
        // Geçiş animasyonu her karede beş sekmeyi yeniden çizdirip kasıyordu.
        themeAnimationStyle: AnimationStyle.noAnimation,
        // Açık temada saat ve pil simgeleri görünsün.
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: Theme.of(context).brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: child!,
        ),
        home: ValueListenableBuilder(
          valueListenable: profil,
          builder: (context, p, _) => p.hazir ? const AnaEkran() : const KarsilamaEkrani(),
        ),
      ),
    );
  }
}

class AnaEkran extends StatefulWidget {
  const AnaEkran({super.key});

  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> {
  int seciliIndex = 2; // Günlük, ortadaki sekme.

  final List<Widget> ekranlar = const [
    HazirMenulerEkrani(),
    KendiMenumEkrani(),
    GunlukEkrani(),
    VucutEkrani(),
    AyarlarEkrani(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: seciliIndex,
        children: ekranlar,
      ),
      bottomNavigationBar: AltGezinme(
        secili: seciliIndex,
        onSec: (i) => setState(() => seciliIndex = i),
      ),
    );
  }
}
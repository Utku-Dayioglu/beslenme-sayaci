import 'package:flutter/material.dart';

import 'main.dart';
import 'database.dart';

/// Bir temanın koyu ve açık hali: zemin, kart ve vurgu renkleri.
class UygulamaTemasi {
  /// Veritabanında saklanır, yayınlandıktan sonra değiştirme.
  final String kod;
  final String ad;
  final ({Color zemin, Color kart, Color vurgu}) koyu;
  final ({Color zemin, Color kart, Color vurgu}) acik;

  const UygulamaTemasi(this.kod, this.ad, {required this.koyu, required this.acik});
}

// Açık zeminler neredeyse nötr: renk yalnızca vurguda, yoksa kartlarla çakışıyor.
const temalar = [
  UygulamaTemasi('orman', 'Orman',
      koyu: (zemin: Color(0xFF121413), kart: Color(0xFF1D211F), vurgu: Color(0xFF8CCBA2)),
      acik: (zemin: Color(0xFFF6F8F6), kart: Color(0xFFFFFFFF), vurgu: Color(0xFF15803D))),
  UygulamaTemasi('mor', 'Gece Moru',
      koyu: (zemin: Color(0xFF15161A), kart: Color(0xFF1F2027), vurgu: Color(0xFFA79BFF)),
      acik: (zemin: Color(0xFFF7F7FA), kart: Color(0xFFFFFFFF), vurgu: Color(0xFF6550D8))),
  UygulamaTemasi('okyanus', 'Okyanus',
      koyu: (zemin: Color(0xFF0E1620), kart: Color(0xFF17222F), vurgu: Color(0xFF6CB8FF)),
      acik: (zemin: Color(0xFFF6F8FA), kart: Color(0xFFFFFFFF), vurgu: Color(0xFF1D64D8))),
  UygulamaTemasi('nane', 'Nane',
      koyu: (zemin: Color(0xFF0D1717), kart: Color(0xFF162424), vurgu: Color(0xFF5ED6CB)),
      acik: (zemin: Color(0xFFF5F8F8), kart: Color(0xFFFFFFFF), vurgu: Color(0xFF0F766E))),
  UygulamaTemasi('gunbatimi', 'Gün Batımı',
      koyu: (zemin: Color(0xFF1A1310), kart: Color(0xFF281D18), vurgu: Color(0xFFFF9E70)),
      acik: (zemin: Color(0xFFFAF8F6), kart: Color(0xFFFFFFFF), vurgu: Color(0xFFC2410C))),
  UygulamaTemasi('kiraz', 'Kiraz',
      koyu: (zemin: Color(0xFF1A1115), kart: Color(0xFF281A20), vurgu: Color(0xFFFF8FAE)),
      acik: (zemin: Color(0xFFFAF7F8), kart: Color(0xFFFFFFFF), vurgu: Color(0xFFC01F55))),
  UygulamaTemasi('bal', 'Bal',
      koyu: (zemin: Color(0xFF17140C), kart: Color(0xFF242015), vurgu: Color(0xFFF2C14E)),
      acik: (zemin: Color(0xFFFAF8F4), kart: Color(0xFFFFFFFF), vurgu: Color(0xFFA35200))),
  UygulamaTemasi('grafit', 'Grafit',
      koyu: (zemin: Color(0xFF000000), kart: Color(0xFF161616), vurgu: Color(0xFFE4E4E4)),
      acik: (zemin: Color(0xFFF5F5F5), kart: Color(0xFFFFFFFF), vurgu: Color(0xFF27272A))),
];

UygulamaTemasi temaBul(String kod) =>
    temalar.firstWhere((t) => t.kod == kod, orElse: () => temalar.first);

/// `assets/fonts` içinde, lisansı yanında (OFL).
const yaziTipi = 'Nunito';

/// Ekranların yerleşimi ve biçimi. Renkten bağımsızdır, adı veritabanında saklanır.
enum Tasarim {
  halka('Halka', 'Yuvarlak hatlar, kalan kalori büyük halkada'),
  sade('Sade', 'Kutusuz, büyük yazılı, ince çizgili'),
  pano('Pano', 'Kalori ve makrolar yan yana kutularda');

  final String ad;
  final String aciklama;
  const Tasarim(this.ad, this.aciklama);

  /// Sade'nin başlıkları telefonun kendi tırnaklı yazı tipinde.
  TextStyle baslik(double boyut) => switch (this) {
        Tasarim.halka => TextStyle(
            fontSize: boyut,
            fontFamily: yaziTipi,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3),
        Tasarim.sade => TextStyle(
            fontSize: boyut, fontFamily: 'serif', fontWeight: FontWeight.w400),
        Tasarim.pano => TextStyle(
            fontSize: boyut,
            fontFamily: yaziTipi,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6),
      };
}

class TasarimSecimi extends ThemeExtension<TasarimSecimi> {
  final Tasarim tasarim;
  const TasarimSecimi(this.tasarim);

  @override
  TasarimSecimi copyWith() => this;

  @override
  TasarimSecimi lerp(TasarimSecimi? other, double t) => t < 0.5 ? this : other ?? this;
}

final _temaVerileri = <(String, Brightness, Tasarim), ThemeData>{};

/// Renk paletini hesaplamak pahalı olduğundan sonuç saklanır.
ThemeData temaVerisi(UygulamaTemasi tema, Brightness parlaklik,
        [Tasarim tasarim = Tasarim.halka]) =>
    _temaVerileri[(tema.kod, parlaklik, tasarim)] ??= _temaOlustur(tema, parlaklik, tasarim);

ThemeData _temaOlustur(UygulamaTemasi tema, Brightness parlaklik, Tasarim tasarim) {
  final koyuMu = parlaklik == Brightness.dark;
  final r = koyuMu ? tema.koyu : tema.acik;
  final yazi = koyuMu ? const Color(0xFFECECEE) : const Color(0xFF1C1C1F);
  final secili = Color.alphaBlend(r.vurgu.withAlpha(koyuMu ? 50 : 26), r.kart);
  // Tıklanan yerler vurgu renginde: dolu düğme ya da bu açık tonu.
  final seciliYazi =
      Color.lerp(r.vurgu, koyuMu ? Colors.white : Colors.black, koyuMu ? 0.35 : 0.2)!;
  final renkler = ColorScheme.fromSeed(
    seedColor: r.vurgu,
    brightness: parlaklik,
    // Grafit renksiz kalsın.
    dynamicSchemeVariant: tema.kod == 'grafit'
        ? DynamicSchemeVariant.monochrome
        : DynamicSchemeVariant.tonalSpot,
  ).copyWith(
    primary: r.vurgu,
    onPrimary: koyuMu ? const Color(0xFF141414) : Colors.white,
    secondaryContainer: secili,
    onSecondaryContainer: seciliYazi,
    outlineVariant: yazi.withAlpha(koyuMu ? 36 : 28),
    surface: r.zemin,
    onSurface: yazi,
    onSurfaceVariant: koyuMu ? const Color(0xFFACADB5) : const Color(0xFF5C5D66),
    surfaceContainerLow: r.kart,
    surfaceContainer: r.kart,
    surfaceContainerHigh: r.kart,
    error: koyuMu ? const Color(0xFFFF8A80) : const Color(0xFFB3261E),
  );
  final cizgi = BorderSide(color: yazi.withAlpha(koyuMu ? 40 : 50));
  final kose = switch (tasarim) {
    Tasarim.halka => 22.0,
    Tasarim.sade => 0.0,
    Tasarim.pano => 14.0,
  };
  final OutlinedBorder dugmeSekli = tasarim == Tasarim.halka
      ? const StadiumBorder()
      : RoundedRectangleBorder(borderRadius: BorderRadius.circular(kose));
  final dolgu = yazi.withAlpha(koyuMu ? 18 : 14);
  final kutu = switch (tasarim) {
    Tasarim.sade => UnderlineInputBorder(borderSide: cizgi),
    // Etiket dolgunun içinde kalsın diye alt çizgi türü, çizgisi görünmez.
    _ => UnderlineInputBorder(
        borderRadius: BorderRadius.circular(tasarim == Tasarim.halka ? 18 : 12),
        borderSide: BorderSide.none,
      ),
  };
  final baslikStili = tasarim.baslik(22).copyWith(color: yazi);
  return ThemeData(
    colorScheme: renkler,
    fontFamily: yaziTipi,
    useMaterial3: true,
    scaffoldBackgroundColor: r.zemin,
    extensions: [TasarimSecimi(tasarim)],
    appBarTheme: AppBarTheme(
      backgroundColor: r.zemin,
      scrolledUnderElevation: 0,
      titleTextStyle: baslikStili,
    ),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: r.kart),
    cardTheme: CardThemeData(
      color: tasarim == Tasarim.sade ? Colors.transparent : r.kart,
      elevation: 0,
      margin: EdgeInsets.symmetric(vertical: tasarim == Tasarim.sade ? 0 : 4),
      shape: tasarim == Tasarim.sade
          ? LinearBorder.bottom(side: cizgi)
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(kose),
              // Açık temada beyaz kart zeminden ince çizgiyle ayrılır.
              side: koyuMu ? BorderSide.none : BorderSide(color: yazi.withAlpha(20)),
            ),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding:
          EdgeInsets.symmetric(horizontal: tasarim == Tasarim.sade ? 0 : 16),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: tasarim != Tasarim.sade,
      fillColor: WidgetStateColor.resolveWith((d) => d.contains(WidgetState.focused)
          ? r.vurgu.withAlpha(koyuMu ? 56 : 34)
          : dolgu),
      border: kutu,
      enabledBorder: kutu,
      focusedBorder: tasarim == Tasarim.sade
          ? UnderlineInputBorder(borderSide: BorderSide(color: r.vurgu, width: 2))
          : kutu,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: r.vurgu,
        foregroundColor: renkler.onPrimary,
        elevation: 0,
        minimumSize: const Size(64, 50),
        shape: dugmeSekli,
        textStyle: const TextStyle(
            fontSize: 15, fontFamily: yaziTipi, fontWeight: FontWeight.w600),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 50), shape: dugmeSekli),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: koyuMu ? const Color(0xFFECECEE) : const Color(0xFF26262A),
      contentTextStyle: TextStyle(color: koyuMu ? const Color(0xFF1C1C1F) : Colors.white),
      actionTextColor: koyuMu ? tema.acik.vurgu : tema.koyu.vurgu,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kose.clamp(0, 14).toDouble())),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: r.vurgu,
      foregroundColor: renkler.onPrimary,
      elevation: 0,
      highlightElevation: 0,
      shape: dugmeSekli,
    ),
    chipTheme: ChipThemeData(
      showCheckmark: false,
      shape: dugmeSekli,
      side: tasarim == Tasarim.sade ? cizgi : BorderSide.none,
      color: WidgetStateProperty.resolveWith((d) => d.contains(WidgetState.selected)
          ? r.vurgu
          : tasarim == Tasarim.sade
              ? Colors.transparent
              : secili),
      labelStyle: TextStyle(
        fontFamily: yaziTipi,
        fontWeight: FontWeight.w500,
        color: WidgetStateColor.resolveWith(
            (d) => d.contains(WidgetState.selected) ? renkler.onPrimary : seciliYazi),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(dugmeSekli),
        side: WidgetStatePropertyAll(cizgi),
        backgroundColor: WidgetStateProperty.resolveWith(
            (d) => d.contains(WidgetState.selected) ? r.vurgu : Colors.transparent),
        foregroundColor: WidgetStateProperty.resolveWith(
            (d) => d.contains(WidgetState.selected) ? renkler.onPrimary : yazi),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: r.kart,
      titleTextStyle: baslikStili,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kose)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: r.kart,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(kose)),
      ),
    ),
  );
}

/// Ekranların kullandığı, temaya göre değişen renkler.
extension TemaRenkleri on BuildContext {
  Tasarim get tasarim =>
      Theme.of(this).extension<TasarimSecimi>()?.tasarim ?? Tasarim.halka;
  TextStyle baslik(double boyut) =>
      tasarim.baslik(boyut).copyWith(color: Theme.of(this).colorScheme.onSurface);
  bool get _koyu => Theme.of(this).brightness == Brightness.dark;
  Color get vurgu => Theme.of(this).colorScheme.primary;
  Color get soluk => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get hata => Theme.of(this).colorScheme.error;
  Color get basari => _koyu ? const Color(0xFF6FCF97) : const Color(0xFF1E7A45);
  Color get uyari => _koyu ? const Color(0xFFFFB866) : const Color(0xFF945200);
  Color get protein => _koyu ? const Color(0xFFB9A2FF) : const Color(0xFF6A49C2);
  Color get karbonhidrat => _koyu ? const Color(0xFFF5B041) : const Color(0xFFB87300);
  Color get yag => _koyu ? const Color(0xFFEE8468) : const Color(0xFFC4492B);
}

typedef TemaSecimi = ({String tema, ThemeMode mod, Tasarim tasarim});

final ValueNotifier<TemaSecimi> temaSecimi =
    ValueNotifier((tema: 'orman', mod: ThemeMode.light, tasarim: Tasarim.halka));

Future<void> temaYukle() async {
  final a = await database.select(database.temaAyarlari).getSingleOrNull();
  temaSecimi.value = (
    tema: temaBul(a?.tema ?? 'orman').kod,
    mod: ThemeMode.values.asNameMap()[a?.mod] ?? ThemeMode.light,
    tasarim: Tasarim.values.asNameMap()[a?.tasarim] ?? Tasarim.halka,
  );
}

Future<void> temaKaydet({String? tema, ThemeMode? mod, Tasarim? tasarim}) async {
  final yeni = (
    tema: tema ?? temaSecimi.value.tema,
    mod: mod ?? temaSecimi.value.mod,
    tasarim: tasarim ?? temaSecimi.value.tasarim,
  );
  temaSecimi.value = yeni;
  await database.into(database.temaAyarlari).insertOnConflictUpdate(
        TemaAyar(
            id: 1, tema: yeni.tema, mod: yeni.mod.name, tasarim: yeni.tasarim.name),
      );
}

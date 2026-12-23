# 🍽️ Beslenme Sayacı

Günlük kalori ve makro besin takibi yapan Android uygulaması.

## Özellikler

- 📅 Günlük kalori, protein, karbonhidrat ve yağ takibi, takvimden gün seçme
- 🔎 698 besin: 11 kategori, arama, marka ve porsiyon seçimi (gram, ml, adet, dilim vb.)
- 🍳 85 hazır menü ve kişisel menü oluşturma, menüyü porsiyonuyla günlüğe ekleme
- 🎯 Kalori ve makro hedefi, yağ oranına ve aktiviteye göre kalori hesaplayıcı (Katch-McArdle)
- 🔥 Hedefe ulaşılan ardışık günlerin sayısı
- ⚖️ Yağ oranı (US Navy yöntemi), beden kitle indeksi, ideal kilo aralığı ve ölçüm geçmişi
- 👥 Başka kişiler için ayrı ölçüm geçmişi
- 🎨 3 tasarım ve 8 renk, açık ve koyu mod

Üyelik yok, internet gerekmez. Kayıtlar yalnızca telefonda durur.

## Ekran Görüntüleri

<p float="left">
  <img src="1.jpg" width="200" alt="Günlük"/>
  <img src="2.jpg" width="200" alt="Besin ekleme, kategoriler"/>
  <img src="3.jpg" width="200" alt="Besin ekleme, peynirler"/>
  <img src="4.jpg" width="200" alt="Hazır menüler"/>
  <img src="5.jpg" width="200" alt="Menü detayı"/>
  <img src="6.jpg" width="200" alt="Vücut ölçümleri"/>
  <img src="7.jpg" width="200" alt="Görünüm seçimi"/>
  <img src="8.jpg" width="200" alt="Günlük, Pano tasarımı"/>
</p>

Görüntülerdeki kayıtlar örnek veridir.

## Teknolojiler

- **Flutter / Dart**
- **SQLite** (drift ORM)

## Çalıştırma

```
flutter pub get
flutter run
```

Testler: `flutter test`

## Besin verisi

Besinler `assets/besinler.json`, hazır menüler `assets/menuler.json` dosyasında. Dosyalar değişince uygulama besin listesini açılışta günceller, kullanıcı kayıtları korunur. Her besinin `kaynak` alanı var:

| Kaynak | Besin | `kaynak_id` |
|---|---|---|
| USDA SR Legacy | 259 | USDA kayıt numarası |
| Paket etiketi, [Open Food Facts](https://world.openfoodfacts.org)'teki fotoğraflardan okundu | 244 | Barkod |
| Üreticinin kendi sitesi | 170 | Sayfanın adresi |
| Tahmin | 25 | - |

- Birden çok barkod varsa değer o etiketlerin ortalamasıdır.
- Porsiyon ağırlıkları USDA kayıtlarından ve paket etiketlerinden alındı. Yumurta boyları AB ağırlık sınıflarından kabuk payı düşülerek hesaplandı.
- Hazır menülerdeki miktarlar bir porsiyonluk, çiğ ağırlıkla ve yaklaşıktır.

Paket etiketi kaynaklı ürünlerin verileri © Open Food Facts katkıcıları, [ODbL](https://opendatacommons.org/licenses/odbl/1-0/) lisansıyla. `assets/besinler.json` içindeki bu kayıtlar da aynı lisansla paylaşılıyor.

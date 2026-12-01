# Sail & Solve — Test stratejisi

## GC-01 doğrulaması

Saf Dart testleri public `package:game_core/game_core.dart` üzerinden çalışır.
Mevcut `gameCorePackageName` erişim testi korunur. Yeni kontroller:

- Kimliklerde boş/kenar boşluklu/kontrol karakterli değerlerin reddi ve değer eşitliği.
- Pozitif/pozitif olmayan boyutlar; yerel koordinatlar ve dört 90 derecelik yönelim.
- Boyut yöneliminin asıl nesneyi değiştirmemesi.
- Ağırlık, gemi ve depo kapasitesinde sıfır/negatif/NaN/sonsuz değerlerin reddi.
- Entity alanlarının ve iç içe listelerin değişmezliği; dış kaynak listesi değişse
  bile snapshot'ın değişmemesi; girdi sırasının korunması.
- Aynı vagon/depo içindeki yinelenen yük kimlikleri, yinelenen vagon kimlikleri
  ve aynı trenin farklı vagonlarına kopyalanan yük kimliklerinin reddi.
- Saf Dart sınırı: Game Core kaynakları Flutter/Flame veya platform API'si
  kullanmaz; runtime bağımlılık eklenmez.
- Public export'ların korunması ve mobil uygulamadaki paket erişim bağlantısı.

Testlerdeki boyut/ağırlık sayıları yalnızca doğrulama fixture'larıdır; ürünün
boyut-ağırlık tablosu, eşikleri, zorluk ayarları veya örnek bölümleri değildir.

## Komutlar

Depo kökünde statik analiz:

```powershell
C:\dev\flutter\bin\dart.bat analyze --fatal-infos
```

`packages/game_core` içinde:

```powershell
C:\dev\flutter\bin\dart.bat test
```

Public giriş noktası değiştiği için `apps/mobile` içinde hedefli bağlantı regresyonu:

```powershell
C:\dev\flutter\bin\flutter.bat test --no-pub test/app_test.dart --plain-name "Mobile application can access Game Core"
```

Mobil ekranlar değişmediği sürece bütün UI test matrisi yeniden çalıştırılmaz.
GC-01 kapsamında APK, iOS, web release veya CI derlemesi yoktur.

## İleriki görevlerin test hedefleri; henüz test edilmedi

Fiziksel sınır/çakışma ve erişilebilirlik; geçersiz hamlenin tur tüketmemesi;
global üç gemi/FIFO/görünür üçlü; eşzamanlı ayrılma sırası; LIFO; rezervasyon ve
kaynak kilitleri; deterministik Future Move/iptal/bekleme; atomik bağlı yükler
ve dönüşüm; denge/ayrılma; undo ve kontrol noktaları; mod kayıtları ve zaman
determinismi gerçek davranışları uygulandığında test edilecektir.

Her yayımlanacak bölümün çözülebilirliği kontrol edilmelidir; ücretli yardımsız
temel çözüm doğrulanmalıdır. Çözücü zaman aşımı bilinmeyen sonuçtur, kanıtlanmış
çözülemezlik değildir. Karma mekanik testleri bağımsız etkinleştirme ve birlikte
kullanımı kapsamalıdır; GC-01 bunu başarmış gibi raporlamaz.

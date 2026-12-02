# Teknoloji kararları — PRO-01

Yerel SDK: Flutter 3.50.1, Dart 3.14.0. SDK güncellenmedi. Game Core saf Dart
olarak kalır; prototip Flutter CustomPainter, widget ve AnimationController kullanır.
Oyun kuralları GameEngine'dedir. Zaman tabanlı fizik, çarpışma veya oyun döngüsü
gerekmeyen bu aşamada ek bir motor bağımlılığı gerekli değildir.

2026-12-02 tarihinde resmi [Flame paket verisi](https://pub.dev/api/packages/flame)
ve [Flame 1.38.2](https://pub.dev/packages/flame/versions/1.38.2) incelendi:
yayımlanmış kararlı sürüm Dart >=3.11.0 <4.0.0 ve Flutter >=3.41.0 ister.
Yerel SDK bu alt sınırları karşılar; bu, henüz kurulmamış paketin bütün API'lerinin
çalışma zamanında test edildiği anlamına gelmez. Flame eklenmedi, sürüm kilidi veya
SDK değiştirilmedi. İleride gerekirse görsel sahne değişebilir, Core otoritesi değişmez.

Mevcut uygulama deprecated Flutter Material uyumluluk export'unu kullanır.
Yeni düzeltilen dosyalarda da projenin mevcut dar import uyumluluk notu uygulanır;
genel lint kapatılmaz. Tam material_ui geçişi bu prototipte yapılmaz.
Asset'ler ve kullanıcının tasarım dosyaları korunur; yeni ücretli servis,
görsel üretimi veya platform bağımlılığı eklenmez.

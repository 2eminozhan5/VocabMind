# VocabMind

VocabMind, İngilizce kelime öğrenme sürecini kişiselleştiren, Flutter ile geliştirilmiş bir mobil eğitim uygulamasıdır.

## Projenin Amacı

Kullanıcının İngilizce kelime bilgisini geliştirmek, öğrendiği kelimeleri kalıcı hâle getirmek ve öğrenme sürecini düzenli olarak takip etmesini sağlamak.

## Uygulamanın Özellikleri

- A1, A2, B1 ve B2 seviyelerinde 540 İngilizce kelime
- Seviye belirleme testi
- Kişiselleştirilmiş günlük çalışma programı
- Öğretme, pekiştirme ve ölçme aşamaları
- Aralıklı tekrar (Spaced Repetition) algoritması
- Akıllı kelime tekrar sistemi
- Farklı soru ve alıştırma türleri
- Sesli kelime telaffuzu
- Örnek cümleler ve kelime açıklamaları
- Kişisel kelime listesi oluşturma
- Otomatik çeviri desteği
- Öğrenme istatistikleri ve ilerleme takibi
- Yerel kullanıcı hesabı ve misafir modu

## Kullanılan Teknolojiler

| Teknoloji | Kullanım amacı |
|---|---|
| Flutter | Mobil uygulama geliştirme |
| Dart | Programlama dili |
| SQLite | Yerel veritabanı |
| SharedPreferences | Kullanıcı ayarları ve ilerleme kayıtları |
| Flutter TTS | Sesli kelime telaffuzu |
| MyMemory API | Otomatik çeviri |
| HTTP | API iletişimi |
| Flutter Test | Otomatik yazılım testleri |

## Öğrenme Algoritması

Uygulama, kullanıcının kelimelere verdiği cevapları değerlendirerek tekrar zamanlarını belirler. Doğru cevaplanan kelimelerin tekrar aralığı artırılırken yanlış cevaplanan kelimeler daha kısa süre içerisinde yeniden çalışılır.

## Proje Yapısı

- `lib/data/` — Kelime verileri
- `lib/models/` — Veri modelleri
- `lib/screens/` — Uygulama ekranları
- `lib/services/` — İş mantığı ve öğrenme algoritmaları
- `lib/widgets/` — Arayüz bileşenleri
- `lib/theme/` — Görsel tasarım
- `test/` — Otomatik testler

## Kurulum

Projenin kaynak kodlarını indirdikten sonra Flutter geliştirme ortamında aşağıdaki komutları çalıştırabilirsiniz.

`flutter pub get`

`flutter run`

Android APK dosyası oluşturmak için:

`flutter build apk --release`

## APK İndirme

Android kurulum dosyasına GitHub Releases bölümünden ulaşılabilir.

## Testler

Projenin geliştirme sürecinde öğrenme algoritmaları, kullanıcı işlemleri, günlük çalışma sistemi ve diğer uygulama işlevleri otomatik testlerle kontrol edilmiştir. Son test çalıştırmasında 84 test başarıyla tamamlanmıştır.

## Geliştirici

**Mehmet Emin Özhan**

İstanbul Beykent Üniversitesi

Mobil Uygulama Programlama Dersi — 2026


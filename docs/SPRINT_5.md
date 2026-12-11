# Sprint 5 — Rotalar

## Kurulum
1. Yama ZIP'ini proje köküne aç. `sql/012_travel.sql` dosyasını Supabase SQL Editor'da bir kez çalıştır.
2. Live Server ile `admin/routes.html` aç; mevcut yönetici oturumunu kullan. `rotalar.html` ziyaretçi sayfasıdır.
3. Başlık, ülke ve şehir zorunlu; koordinatlar birlikte girilir veya ikisi boş bırakılır. Haritada tıklama koordinatları doldurur. Tarih, kategori, etiket, ulaşım, konaklama, maliyet, özet ve gezi yazısı isteğe bağlıdır.
4. Fotoğraf seçip yükleme düğmesine bas; ardından taslak kaydet veya yayınla. Fotoğraflar 5 MB/dosya ve 20 galeri görseli ile sınırlı. Bir fotoğrafı kayıttan kaldırmak Storage dosyasını silmez.

## Tasarım
- Leaflet 1.9.4 ve OpenStreetMap harita döşemeleri; CDN veya harita başarısızlığında liste ve manuel koordinat girişi kullanılabilir. Harita atfı korunur. Üretim öncesi https://operations.osmfoundation.org/policies/tiles/ gözden geçirilmeli.
- Tek rota kaydı bir konumu temsil eder. Çok duraklı güzergâh, otomatik adres arama ve yol tarifi yoktur.
- Zengin metin için mevcut `editorial-rich.js` ve `editorial-data.js` kullanılır. Rota paneli mevcut editör araç çubuğu davranışını tekrar kullanır; editör kontrolcüsünün ortak modüle ayrılması ileride yapılabilir.
- Ayrı `travel_routes` tablosu, mevcut `contents` kaydı ve etkileşim motoru; admin kontrolüyle RPC, RLS ve yeni Storage bucket. Harita istatistikleri yayınlanmış ve ziyaret edilmiş kayıtların benzersiz ülke/şehir/mekân adlarına dayanır.
- Galeri ve kapak dosyaları herkese açıktır, taslak olsa bile URL ile erişilebilir. Özel konum, gelecek seyahat ayrıntıları ve EXIF konum bilgisi içeren dosyalar yüklenmemeli. Silme, ilişkili etkileşimleri siler ancak dosyaları silmez. Rota kapak kırpma özelliği yoktur.

## Kabul testleri
- Admin girişi; yetkisiz ziyaretçinin taslak okuyamaması ve RPC yazamaması.
- Yeni rota, taslak, yerel taslak geri yükleme, yayınlama, düzenleme, yayından kaldırma, silme.
- Haritadan konum seçme, manuel koordinat, geçersiz tarih/koordinat, harita işaretçileri.
- Kapak ve birden fazla fotoğraf, fotoğraf kaldırma, zengin metin, önizleme.
- Şehir, ülke, kategori, yıl ve durum filtreleri; istatistikler; rota detayı; yorum ve tepkiler.
- Mobil görünüm, CDN ve Storage erişim politikaları, XSS ve RLS kontrolleri.

## Doğrulama
JavaScript sözdizimi ve HTML ID kontrolleri başarılı. Chromium testi ortamın ERR_BLOCKED_BY_ADMINISTRATOR hatası nedeniyle başlayamadı. Gerçek Supabase, harita ağı ve güvenlik testleri yapılmadı.

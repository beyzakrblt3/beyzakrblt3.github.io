# Sprint 7 — Projeler

Kurulum: dosyaları proje köküne aç, sql/015_projects.sql çalıştır, admin/projects.html ve projeler.html üzerinden test et. Mevcut data/projects.json boş ve değiştirilmedi.

Yeni tablo portfolio_projects, admin kontrollü save_project/delete_project RPC ve ayrı bk-project-photos bucket. Fotoğraflar 20 adet, giriş 15 MB, optimize JPEG 1600 piksel. Görseller yüklenince herkese açıktır; silinen projelerin dosyaları otomatik temizlenmez. Kategoriler kaydedilen projelerden türetilir; kullanılmamış özel kategoriler tarayıcıda saklanır. Zengin editör mevcut sanitizer ve renderText kullanır; temel formatlar desteklenir, yazı içi yükleme yerine ayrı görsel alanı bulunur.

Kabul: taslak anonim görünmemeli, yayın görünmeli; kategori, teknoloji, durum, kapak, tarih, URL, yorum/tepki, düzenleme ve silme denenmeli. SQL ve RLS canlı ortam testleri gereklidir.

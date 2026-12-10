# Sprint 3 — Kütüphane
1. Supabase SQL Editor: sql/008_library.sql tamamını bir kez çalıştır.
2. ZIP'i proje köküne çıkar. Mevcut moderasyon dosyaları değişmez.
3. Live Server ile admin/index.html üzerinden giriş yap; admin/books.html adresini aç.
4. Yeni kitap ekle, taslak kaydet, gizli pencerede görünmediğini kontrol et; yayınla, kutuphanem.html sayfasını yenile. Sahiplik ve okuma filtreleri bağımsızdır.
5. Kitap detayındaki Kitap / İnceleme / Analiz butonları ayrı etkileşim kimlikleri kullanır. İnceleme ve analiz, kitapla birlikte yayınlanır; boşaltılırsa ilgili etkileşim içeriği yayından kalkar.
6. Test kitabını taslak yap. Commit/push öncesi güvenlik ve canlı ortam testleri gerekir.

Supabase tek gerçek veri kaynağıdır. books.json boş bırakılır. Kapak HTTPS bağlantısı veya ISBN ile Open Library üzerinden denenir; eşleşme garantisi yoktur. Toplu giriş sekme veya noktalı virgülle ayrılmış satırlardır, gerçek CSV alıntı/kaçış işleme yoktur. Var olan başlık+yazar kayıtları atlanır; sahiplik güncellemesi düzenleme formundan yapılır. Kalıcı silme, kapak dosyası yükleme, bağımsız inceleme taslakları ve MFA henüz yoktur. SQL gerçek Supabase ortamında test edilmemiştir. 

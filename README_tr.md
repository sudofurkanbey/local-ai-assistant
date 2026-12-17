# 🤖 Yerel Yapay Zeka Asistanı

**LM Studio için eksik olan Android istemcisi** — ve çok daha fazlası.

LM Studio üzerinde çalışan yerel dil modellerinizi (LLM) Android telefonunuzdan kullanmanın bir yolu yoktu. Bu uygulama bu sorunu çözüyor. Bilgisayarınızdaki LM Studio sunucusuna yerel ağınız üzerinden bağlanın ve modellerinizle dilediğiniz yerden sohbet edin.

Ancak hepsi bu kadar değil — bulut modellerini kullanmak için **OpenAI**, **Google Gemini**, **Groq** ve **Nvidia NIM** API anahtarlarınızı da ekleyebilir ve hepsini aynı şık arayüzden yönetebilirsiniz.

<p align="center">
  <img src="assets/icon.png" width="120" alt="App Icon" />
</p>

---

## ✨ Özellikler

### 🏠 Yerel Yapay Zeka (LM Studio)
- Yerel ağınızdaki herhangi bir LM Studio sunucusuna bağlanın
- SSE akışıyla (streaming) tam yerel API desteği (`/api/v1/chat`)
- Yüklü modelleri otomatik keşfetme ve anında geçiş yapma
- **Hız Göstergesi (t/s)**: Yerel modelin yanıt oluştururken ulaştığı saniyedeki token üretim hızını (token/second) anlık hesaplar ve gösterir.
- **MCP (Model Bağlam Protokolü)** desteği — Tavily veya herhangi bir MCP eklentisi aracılığıyla yapay zekanızın web'de arama yapmasını sağlayın
- Bearer token kimlik doğrulama desteği

### 🧠 Akıllı Bellek (Memory) & Klasör Sistemi
- **Otomatik Bellek (Cognitive Profiling)**: Yapay zeka, sizinle konuştuğu konulardan sizin hakkınızda önemli bilgileri (meslek, ilgi alanları, kodlama tercihleri vb.) akıllıca süzerek yerel hafızaya kaydeder ve sonraki konuşmalarda sizi hatırlar.
- **Bellek Yönetimi**: Kaydedilen anıları dilediğiniz zaman inceleyebilir, silebilir veya manuel ekleme yapabilirsiniz.
- **Klasör Yönetimi**: Sohbet geçmişinizi klasörlere ayırarak kategorize edebilir, klasörlere kaynak ekleyebilir, limitsiz genel veya klasör bazlı persona prompt'u tanımlayabilir ve klasör belleğini yönetebilirsiniz.

### ☁️ Bulut Yapay Zeka Sağlayıcıları
- **OpenAI**, **Google Gemini**, **Groq** ve **Nvidia NIM** desteği
- **Otomatik Canlı Model Keşfi**: Sağlayıcıların `/models` API'lerinden sohbet modellerini canlı çeker; TTS, embedding, görsel ve eski snapshot'ları otomatik filtreler, 12 saat önbellekte tutar ve tek dokunuşla yenileme + çevrimdışı yedek liste sunar.
- **Otomatik 400 Uyumluluk Onarımı**: Yeni modeller `temperature` veya `max_tokens` / `max_completion_tokens` parametrelerini reddederse uyumsuz parametreyi ayıklayıp isteği otomatik olarak bir kez yeniden dener.
- Hızlı menü üzerinden anında sağlayıcı değiştirme

### 🎙️ Ses & Metin Okuma (TTS)
- **Sesli Sohbet Modu** — İsteğe bağlı 3D avatar desteğiyle tamamen eller serbest sohbet edin
- **Sesle Yazma** — Cihazınızın mikrofonunu kullanarak mesajlarınızı dikte edin
- **Metinden Sese (TTS)** — Yapay zeka yanıtlarını şu motorlarla dinleyin:
  - OpenAI TTS (Nova, Echo, Alloy, Onyx, Fable, Shimmer)
  - Gemini TTS (`gemini-3.8-flash-tts` ile Puck, Charon, Kore, Fenrir, Aoede)
  - Edge TTS (Ücretsiz, API anahtarı gerektirmez)

### 🧊 3D Avatar (Kendi Modelini Kullan)
- Telif hakları nedeniyle bu açık kaynak depoda üçüncü parti 3D karakter dosyaları bulunmaz.
- Sesli sohbet modunda 3D avatar kullanmak için kendi `.glb` modelinizi (`idle`, `talking` ve `thinking` animasyonlarıyla) `assets/models/model.glb` konumuna yerleştirebilir veya Ayarlar'dan kendi yerel model yolunuzu belirleyebilirsiniz.

### 💬 Sohbet Deneyimi ve Premium Kartlar
- **Matematik & LaTeX Desteği**: Satır içi ve blok LaTeX formülleri (`math_markdown.dart`) ile temiz bilimsel/teknik çıktı render'ı.
- **Gelişmiş Alıntı (Quote) Kartı**: Çoklu degrade geçişi, büyük alıntı ikonu ve kopyalama animasyonuyla donatılmış premium alıntı kartları.
- **Kod Blokları**: Sözdizimi vurgulama (syntax highlighting), programlama dili tespiti ve tek dokunuşla kopyalama özelliği.
- **Çoklu Görsel & Döküman Yükleme**: Kameradan/galeriden çoklu fotoğraf veya PDF/TXT belgeleri yükleyip yapay zekaya analiz ettirin.
- **Taktil Dokunma (Haptic Feedback)**: Buton tıklamaları, kopyalamalar ve ses açma/kapama durumlarında dokunsal geri bildirim.
- **Kusursuz Akış Scroll'u**: Siz mesajı okurken ekrana parmağınızı bastığınızda ekranı kilitleyen ve titremeleri tamamen sıfırlayan kararlı kaydırma sistemi.

### 🎨 Arayüz (UI / UX)
- **Glassmorphism tasarımı** — bulanık cam arka planlar, animasyonlu parlayan kenarlıklar ve Android Adaptive Icon (Material You monokrom dahil) desteği
- **Dinamik yazıyor göstergesi** — bağlam inceleniyor → web'de araştırılıyor → düşünüyor aşamalarından geçip patlayan modern animasyon
- MCP araçları aktifken "Web'de araştırılıyor" bildirimleri
- Koyu ve Açık mod (sistem temasına uyar)
- Çift Dil Desteği — İngilizce ve Türkçe (cihaz diline göre otomatik seçilir)
- Özelleştirilebilir asistan ismi ve profil fotoğrafı

---

## 🚀 Başlangıç

### Sürümü Kurma (Tavsiye Edilen)
En son APK dosyasını bu deponun Releases (Sürümler) sayfasından indirip telefonunuza kurabilirsiniz.

### Kaynaktan Derleme Gereksinimleri
- [Flutter SDK](https://flutter.dev/docs/get-started/install) (>= 3.11)
- Android SDK
- (İsteğe bağlı) Bilgisayarınızda çalışan [LM Studio](https://lmstudio.ai/)

### Kurulum

Depoyu klonlayın veya indirin, proje klasörünü açın ve şu komutları çalıştırın:

```bash
flutter pub get
flutter run
```

---

## 🏗️ Proje Yapısı

```
lib/
├── main.dart                          # Uygulama başlangıcı
├── screens/
│   ├── setup_screen.dart              # İlk kurulum sihirbazı
│   ├── chat_screen.dart               # Ana sohbet arayüzü
│   ├── settings_screen.dart           # Ayarlar paneli
│   ├── folder_screen.dart             # Klasör yönetim ekranı
│   ├── memory_list_screen.dart        # Yapay zeka bellek listesi ekranı
│   └── voice_screen.dart              # İsteğe bağlı 3D avatarlı sesli sohbet modu
├── services/
│   ├── lmstudio_service.dart          # Temel API servisi (yerel + bulut)
│   ├── localization_service.dart      # Çift dil servisi (EN/TR)
│   ├── groq_stt_service.dart          # Groq STT entegrasyonu
│   ├── openai_tts_service.dart        # OpenAI ses entegrasyonu
│   └── gemini_tts_service.dart        # Gemini ses entegrasyonu
└── widgets/
    ├── glass_header.dart              # Üst bilgi çubuğu
    ├── glass_input.dart               # Mesaj yazma, kamera ve ses butonu
    ├── glass_drawer.dart              # Sohbet geçmişi yan menüsü
    ├── glass_menu_button.dart         # Menü açma butonu
    ├── voice_input_overlay.dart       # Sesli giriş dairesel efekti
    ├── math_markdown.dart             # LaTeX matematik ve markdown bileşeni
    ├── message_bubble.dart            # Cam görünümlü mesaj balonu
    └── dynamic_typing_indicator.dart  # Animasyonlu düşünme göstergesi
```

---

## 🔐 Güvenlik ve Gizlilik

- **Sabitlenmiş API Anahtarı Yok** — Tüm API anahtarları kullanıcı tarafından uygulama içinden girilir ve yalnızca cihazda yerel olarak (`SharedPreferences` içinde) saklanır.
- **Bellek ve Sohbetler Çevrimdışı** — Tüm otomatik hafıza verileri ve sohbet geçmişiniz cihazınızın içinde kalır; asla herhangi bir telemetri sunucusuna yüklenmez.
- **Sıfır İzleme** — Analiz, telemetri veya veri toplama kesinlikle yoktur.

---

## 📄 Lisans

Bu proje MIT Lisansı altında açık kaynaktır. Ayrıntılar için [LICENSE](LICENSE) dosyasına bakın.

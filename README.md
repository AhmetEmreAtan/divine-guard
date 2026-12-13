# Divine Guard Prototipi (Godot 4)

Küçük, oynanabilir bir prototip: hareket eden karakter, yukarıdan takip eden kamera, kılıç saldırısı, atılma ve dalga dalga gelen düşmanlar. Tüm görseller koddan üretilen basit şekillerdir (dış varlık yok).

**Tarayıcıda oyna:** https://ahmetemreatan.github.io/divine-guard/

## Çalıştırma
- **Godot editörü:** Godot 4.3 veya üstünü aç, "Import" ile bu klasördeki `project.godot` dosyasını seç, F5'e bas.
- **Tarayıcı:** yukarıdaki bağlantı. Web build `docs/` klasöründe ve GitHub Pages oradan yayınlıyor. Kodu değiştirdikten sonra Godot'da Proje > Dışa Aktar > Web ile `docs/index.html` yoluna yeniden dışa aktar ve commit et.
- **Kurulumsuz düzenleme:** https://editor.godotengine.org adresindeki Godot web editörüne bu reponun zip'ini (Code > Download ZIP) içe aktarabilirsin.

## Menüler
Oyun bir giriş ekranıyla açılır (Yeni Oyun / Çıkış). Ardından sınıf seçme ekranı gelir: dört ilahi yol kart olarak görünür. Şimdilik yalnızca Kutsal Savaşçı oynanabilir, diğer üçü "Yakında" olarak işaretli. Bir karta tıkla ve Başla'ya bas; çift tıklamak da oyunu başlatır.

## Kontroller
| Tuş | İş |
|---|---|
| WASD / ok tuşları | Hareket |
| Fare | Nişan (karakter imlece döner) |
| Sol tık / J | Kılıç savurma (önde 120° yay, 10 hasar) |
| Sağ tık / Boşluk / K | Atılma (kısa süre hasar almazsın) |
| Shift | Divine Speed: süreli hareket hızı artışı |
| C | Divine Heal: can yeniler |
| X | Light Burst: çevredeki düşmanlara yıldırım |
| Z | Guardian Aura: daha az hasar al, yakındaki düşmanları kendine çek |
| L | Test: tüm yeteneklerin seviyesini 1 artır (5'ten sonra 1'e döner) |
| R | Öldükten sonra yeniden başla |
| Esc | Ana menüye dön |

## Kutsal Savaşçı yetenekleri
Yeteneklerin seviye tabloları `scripts/skill_data.gd` dosyasında. Denge ayarı için sadece oradaki sayıları değiştirmek yeterli. Değerler tasarım belgesindeki taslak tablolardan geliyor. Oyuncunun canı 100, kılıç 10 hasar verir.

## Düşmanlar
- **Kırmızı:** hızlı, 30 can, 6 hasar. Saldırmadan önce turuncu parlar; vurursan saldırısı bozulur.
- **Mor (2. dalgadan itibaren):** yavaş, 80 can, 12 hasar, vurulunca durmaz.

## Dosyalar
- `menu.tscn`, `scripts/menu.gd` – giriş ve sınıf seçme ekranı (oyunun açılış sahnesi)
- `scripts/class_data.gd` – dört sınıfın bilgileri (ad, rol, silah, yetenekler, oynanabilir mi)
- `scripts/game_state.gd` – seçilen sınıfı sahneler arasında taşır
- `scripts/main.gd` – arena, ışık, girdi haritası, dalga sistemi
- `scripts/player.gd` – oyuncu hareketi, saldırı, atılma, can, yetenekler ve efektleri
- `scripts/skill_data.gd` – yetenek seviye tabloları
- `scripts/enemy.gd` – düşman yapay zekası (kovala → hazırlan → vur)
- `scripts/top_down_camera.gd` – takip kamerası ve sarsıntı
- `scripts/hud.gd` – arayüz

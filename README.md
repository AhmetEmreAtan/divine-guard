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
| O | Test: Ocak seviyesini değiştir (1-6), köy ve çevresi yeniden kurulur |
| N | Test: zamanı 40 kat hızlandır / normale döndür |
| B | Test: saati 6 saat ileri al |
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

## Açık dünya ve ilk köy (`scripts/world/`)
Oyun artık arenada değil, açık dünyanın ortasındaki **Ocak Köyü**'nde başlar. Köyün içi güvenlidir; kapılardan Kül Ovası'na çıkınca Solgunluk yaratıkları dalga dalga gelir.

- **Parçalar (chunk):** Dünya 64 m'lik karelere bölünür; oyuncunun çevresindeki 3x3 parça yüklenir, uzaklaşanlar kaldırılır. Şimdilik dünya 7x7 parça (yaklaşık 450 m), kenarı kalın sis ve görünmez duvar.
- **Bölgeler:** `world_map.gd` içindeki `REGIONS` parça koordinatını el yapımı bir sahneye bağlar. Köy `world/regions/hearth_village.tscn`. Yeni bir biyom ya da yer eklemek için yeni bir bölge sahnesi yapıp buraya eklemek yeterli. Bölgesi olmayan parçalar biyomun dolgu kurallarıyla süslenir (`wild_chunk.gd`: yanmış tarlalar, ölü ağaçlar, kayalar, kırık çitler, terk edilmiş çiftlik evleri).
- **Yollar:** Köyün kuzey (mezarlık), doğu (Fısıltılı Orman) ve güney (çiftlikler) kapılarından dünyaya uzanır.
- **Ocak seviyesi (1-6):** Köy hikâyedeki aşamalara göre büyür: Kamp → Ahşap köy → Tapınak ve Pazar → Taş kasaba → Işık şehri. Yapıların yerleri sabittir, her seviyede yeni hâlleri kurulur. Seviye arttıkça sis geri çekilir, kül ovası yeşerir.
- **Gün/gece:** 8 dakikada bir tam gün. Geceleri Ocak, fenerler ve pencereler yanar, sis koyulaşır.
- **Önizleme:** `world_preview.tscn` köyü oyuncusuz, yukarıdan gösterir (fareyle kaydır, tekerlekle yakınlaş).

| Dosya | İş |
|---|---|
| `scripts/world/world.gd` | Işık, gün/gece, parça akışı, köy güvenli alanı, sağ üstteki saat |
| `scripts/world/world_map.gd` | Parça ızgarası, bölge kaydı, biyomlar, yollar, zemin rengi |
| `scripts/world/wild_chunk.gd` | Parça zemini, Kül Ovası dolgusu, Solgunluk sisi |
| `scripts/world/day_night.gd` | Gün/gece döngüsü |
| `scripts/world/regions/hearth_village.gd` | Ocak Köyü: Ocak, tapınak, yapı yerleri, sur, fenerler |
| `scripts/world/village_buildings.gd` | Köy yapılarının seviye seviye modelleri |
| `scripts/world/mesh_kit.gd` | Ortak malzeme ve şekil yardımcıları |

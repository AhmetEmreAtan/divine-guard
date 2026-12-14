# Divine Guard Prototipi (Godot 4)

Oynanabilir prototip: dört ilahi yol, izometrik kamera, Hades tarzı dövüş, açık dünya ve büyüyen Ocak Köyü. Tüm görseller koddan üretilen basit şekillerdir (dış varlık yok).

**Tarayıcıda oyna:** https://ahmetemreatan.github.io/divine-guard/

## Çalıştırma
- **Godot editörü:** Godot 4.3 veya üstünü aç, "Import" ile bu klasördeki `project.godot` dosyasını seç, F5'e bas.
- **Tarayıcı:** yukarıdaki bağlantı. Web build `docs/` klasöründe ve GitHub Pages oradan yayınlıyor. Kodu değiştirdikten sonra Godot'da Proje > Dışa Aktar > Web ile `docs/index.html` yoluna yeniden dışa aktar ve commit et.
- **Kurulumsuz düzenleme:** https://editor.godotengine.org adresindeki Godot web editörüne bu reponun zip'ini (Code > Download ZIP) içe aktarabilirsin.

## Menüler
Oyun bir giriş ekranıyla açılır. Kayıt varsa **Devam et** (Enter) en üstte durur; **Yeni Oyun** kaydı siler. Sınıf seçme ekranında dört ilahi yolun hepsi oynanabilir: karta tıkla ya da A/D veya 1-4 ile seç, Enter veya Başla ile başla.

## Giriş ekranı
Arka planda gün batımında Ocak Köyü ve onu kayalıktan izleyen Alden: oyunun gerçek köy ve Kül Ovası modelleri kurulur (`scripts/ui/title_backdrop.gd`), kamera yavaşça süzülür ve fareyle hafif kayar; Ocak'tan kıvılcım, havada kül uçuşur. Kayıt varsa köy kayıttaki Ocak seviyesinde, Alden seçtiğin sınıfın kıyafetiyle görünür. Menü: Devam et, Yeni oyun, Kontroller, Ayarlar (ana ses, müzik sesi, tam ekran, kaydı sil; `user://settings.cfg`, `scripts/settings.gd`), masaüstünde Çıkış. Arma: `scripts/ui/title_emblem.gd`.

## Kontroller
| Tuş | İş |
|---|---|
| WASD / ok tuşları | Hareket |
| Fare | Nişan (karakter imlece döner) |
| Sol tık / J | 3'lü kombo (sınıfa göre kılıç, ışık kıvılcımı, ok, hançer) |
| Sağ tık / U | Ağır saldırı (sert vuruş, yüklü küre, gerilmiş ok, saplama) |
| Boşluk | Zıpla (kayalara, basamaklara, çatılara çık; parkur) |
| Ctrl / Q / K | Atılma (kısa süre hasar almazsın; havada bir kez). Tarayıcıda Ctrl+W sekmeyi kapatır, webde Q önerilir |
| Shift, C, X, Z | Sınıfın 4 yeteneği (karakter seviyesi 1, 3, 6, 10'da açılır) |
| 1 | Can iksiri (Ocak'ta dolar) |
| E | Ocak'ta: kristal parçasını sun / iksirleri doldur. Köylülerle konuş |
| G | Ocak'ta: iksir kapasitesi +1. Mira'nın yanında: Şafak Dişi'ni bile |
| V | Kül Kısrak'a bin / in (ilk Mezar Bekçisi'nden sonra) |
| M | Dünya haritası (aç / kapat). Sağ üstteki mini harita her zaman açık |
| T | Karakter ağacı: Nitelikler, Yetenekler, Erdemler (Tab sekme, 1-4 puan harca) |
| L | Test: +1 karakter seviyesi |
| O / N / B | Test: Ocak seviyesi, hızlı zaman, +6 saat |
| P | Müzik aç / kapat (her ekranda) |
| - / + | Müzik sesini azalt / artır (ayar tarayıcıda saklanır) |
| Esc | Kaydedip ana menüye dön |

## Oyun döngüsü
Köyden çık, Kül Ovası'nda dalgalarla savaş. Düşmanlar deneyim ve **Kül özü** bırakır. Her 5. dalgada bölgenin komutanı **Mezar Bekçisi** gelir (kırmızı daireyle uyarıp yere vurur, iskelet çağırır) ve **Şafak Kristali parçası** düşürür. Parçayı Ocak'a sun: Ocak seviyesi artar, köy büyür, sis çekilir. Kül özüyle Mira'da silahını biler, Ocak'ta iksir kapasiteni artırırsın. Ölünce Ocak'ta uyanırsın; deneyim kalır, taşınan Kül özünün yarısı kaybolur. Oyun kendini otomatik kaydeder (web'de tarayıcıda kalır).

## Harita
Sağ üstte bronz çerçeveli mini harita var. Dünya başta karanlıktır; dolaştıkça çevrendeki yerler açılır ve kayda yazılır. Harita ekranla aynı açıda döner (ekranda yukarı = haritada yukarı), kenardaki **K** taşı kuzeyi gösterir. Ortadaki altın ok sensin, kırmızı noktalar düşmanlar. **Ocak Köyü** hep işaretlidir: harita dışına çıkınca kenarda köyün yönünü gösteren altın ok ve uzaklık (m) belirir. Keşfedilen zindan girişleri taş kapı simgesiyle görünür. Zindanda harita, girdiğin odaları gösterir. **M** ile büyük dünya haritası açılır. Kod: `scripts/ui/minimap.gd`.

## Sınıflar
Saldırı ve nitelik sayıları `scripts/attack_data.gd`, yetenek seviye tabloları `scripts/skill_data.gd`, karakter ağacı (nitelikler, erdemler, puan oranları) `scripts/tree_data.gd` dosyasında (taslak değerler).

**Seviye ve karakter ağacı:** maks seviye 30; gereken deneyim her seviyede katlanarak artar (`attack_data.gd` `xp_needed`). Her seviyede 3 nitelik puanı (Güç, Dayanıklılık, Çeviklik, İrade; her birinde 10/20/30 puanda pasif açılır) ve 1 yetenek puanı; her 2 seviyede 1 erdem puanı. Erdemler (Cesaret, Merhamet, Adalet, Sabır) Alden'in kişiliğidir: her dalda Sv 2/6/10/15/20'de 5 kademe, 2. ve 4. kademede iki seçenekten biri; 15 puan, 20 düğüm. Yetenekler Sv 3 ve Sv 5'te iki uzmanlıktan birini seçtirir (`skill_data.gd` `SKILL_MODS`). Ocak'ta Kül özü karşılığı tüm puanlar sıfırlanabilir. Denge için yalnızca oradaki sayıları değiştirmek yeterli.

## Düşmanlar (Kül Ovası)
Solgunluk yalnızca ölüleri kaldırır. Bütün düşmanların ve oyuncunun yürüme animasyonu var (bacak/kol salınımı, adım zıplaması). İskelet savaşçı, iskelet okçu (mesafe korur, ok atar; 2. dalgadan; yaklaşınca yavaşça ve en fazla ~1 sn geri çekilir, sonra yerinde durup ateş eder), **Kül Tazısı** sürüsü (2. dalgadan çift dalgalarda; etrafında döner, kırmızı çizgiyle uyarıp sıçrar), **leş faresi** sürüsü (3. dalgadan), **Solgun Rahip** (3. dalgadan; uzakta durur, iskelet kemik yığınlarını diriltir, dostlarına kemik kalkanı verir, ışık küresi atar; vurunca büyüsü bozulur), kül devi (4. dalgadan), komutan Mezar Bekçisi (her 5. dalga).

**Uyarılar (Arkham tarzı):** her saldırıdan önce düşmanın başında şimşek çıkar. Beyaz = normal saldırı (vurarak bozabilir ya da atılabilirsin), kırmızı = bozulmaz saldırı (kül devi, boss, tazı sıçraması; atıl), sarı = menzilli (yerde gideceği çizgi de görünür). Düşmanları oyundaki açıyla görmek için `enemy_preview.tscn` sahnesini aç.

## Gece ve gündüz
Gündüz (05:30 - 19:30) dalga gelmez: her biyomun düşmanları **yuvalarında** sürüler hâlinde dolaşır (ovada parça başına 3, orman ve bataklıkta 5 yuva). Sürü yaklaşınca ya da vurulunca saldırır ve yakındaki arkadaşlarını da uyandırır; köyden uzaklaştıkça sürüler kalabalıklaşır. Temizlenen yuva ertesi gün yeniden dolar. **Gece** çökünce Solgunluk dalga dalga saldırır (her 5. dalga biyomun bossu, Şafak Kristali parçası); Ocak'ın ışığında dalgalar duraklar. Kod: `scripts/world/residents.gd`, `main.gd` (`is_night`).

## Fısıltılı Orman (doğu)
Köyün doğu yolunu ~100 m izleyince Fısıltılı Orman başlar: koyu ağaçlar, ölü beyaz ağaçlar, ışıyan mantarlar ve ovadan koyu bir ruh sisi. Buradaki dalgalar ova dalgalarından bir kademe zordur. Ruhlar, sınıf **yeteneklerinin** ışığından %25 fazla hasar alır.
- **Fısıltı:** görünmez yaklaşır (yerde soluk ayak izleri), arkanda belirip vurur; görünmezken vurulamaz, görünürken kırılgandır.
- **Kök Ölüsü:** ağaca gömülü ceset; yavaş ve bozulmaz, yerden kök fırlatır (kırmızı daire); sırtından vurunca çok hasar alır.
- **Hayalet Avcı:** uzun sarı çizgiyle seni işaretler, güçlü tek ok atar.
- **Yas Tutan:** ağıdı yakındaki ruhları hızlandırır, ayağının dibine seni yavaşlatan sarı halka bırakır; vurunca ağıdı bozulur.
- **Kuzgun Ruhları:** sürüyle havada döner, beyaz uyarıyla dalış yapar.
- **Ağlayan Ana** (ormanda her 5. dalga): kırmızı çığlık konisi, sisin içinde kaybolup başka yerde belirir, Fısıltı çağırır.

## Çürük Bataklık (güneydoğu)
Köyün güney yolundan ayrılan patika güneydoğudaki bataklığa iner: sığ su birikintileri, eğri kökleri sudan çıkan ölü ağaçlar, sazlar, nilüferler ve yeşil yanan bataklık fenerleri. Sığ su seni **%25 yavaşlatır**. Zehirli saldırılar can çubuğunun üstündeki **zehir sayacını** doldurur; sayaç dolunca 5 sn can kaybedersin (öldürmez). Buradaki dalgalar ormandan bir kademe zordur. Düşmanlar (kod: `scripts/swamp_enemy.gd`, modeller `swamp_model.gd`, efektler `swamp_fx.gd`):
- **Boğulmuş:** balçığın altından çıkar (önce kabarcık), uzanıp yakalar ve seni durdurur (beyaz). Sudan çıkarken iki kat hasar alır; uzaktaysan suya dalıp yanında belirir.
- **Şişkin:** yanına gelince şişip patlar (kırmızı daire, bozulmaz: atıl), zehir bulutu bırakır. Öldürülünce de küçük bir bulut kalır; uzaktan öldür.
- **Zıpkıncı:** zincirli zıpkın (sarı çizgi); vurursa seni kendine çeker (atılma zinciri koparır), ıskalarsa birkaç saniye savunmasız kalır.
- **Sülük Sürüsü:** üstüne sıçrayıp yapışır, can emer; atılmayla silkelenir.
- **Fenerci:** fenerinin ışığındaki dostları %30 az hasar alır (altın halka). Sert vuruş ya da birkaç vuruş feneri kırar, Fenerci kaçar.
- **Paslı Şövalye:** önden gelen vuruşları kalkanla %70 azaltır; sert vuruş kalkanı kırar. Kalkan darbesi kırmızıdır.
- **Balçık Kusan:** yay çizen balçık topu atar (sarı hedef dairesi, son anda kilitlenir); düştüğü yerde zehirli birikinti kalır.
- **Batık Kral** (bataklıkta her 5. dalga): çapa dalgası (sarı çizgi, canı yarıya inince üçlü), balçığa dalıp altından çıkma (kırmızı daire: atıl), Boğulmuş muhafız çağırma.

## Zindanlar
Köyün kuzeyindeki mezarlıkta, yolun batısında taş bir mahzen kapısı var: **[E] İçeri gir**. İçeri girince açık dünya kaldırılıp ayrı bir harita yüklenir. Mahzende 6 oda kuzeye doğru sıralanır: odaya girince arkandaki kapı kapanır, düşmanlar iki dalga hâlinde gelir, oda temizlenince kapılar açılır. Zindan düşmanları açık dünyadakilerden %50 dayanıklı, %30 sert vurur, gruplar kalabalıktır ve her odada fazladan bir seçkin dalga gelir; bosslar daha dayanıklıdır ve daha çok yardım çağırır. Son odada **Solgun Başrahip Morvan** (ışık küresi yelpazesi, yakına gelene kemik halkası, canı azaldıkça ölü çağırır) bekler; yenilince sandıktan 40 Kül özü çıkar ve yüzeye dönüş ışığı belirir. İlk odadaki merdivenden her an yüzeye çıkabilirsin. Zindanda ölürsen Ocak'ta uyanırsın. Ormanda doğu yolunun kuzeyinde **Kovuk Ağacı** var: dev ölü ağacın kökleri arasında 6 oda, sonunda **Sessiz Bekçi** (görünmez yaklaşır, belirince çevresini biçer, Fısıltı çağırır), sandıkta 60 Kül özü. Bataklıkta, patikanın sonunda **Batık Çan Kulesi**: odalar su basmış (yavaşlatır), oda temizlenince su çekilir ve kapı açılır; sonda **Çan Bekçisi** çanını çalınca dışa yayılan halkalar gelir, **Boşluk ile üstünden zıpla**; sandıkta 80 Kül özü. Kod: `scripts/dungeon/` (`dungeon_manager.gd` giriş ve geçiş, `crypt.gd` harita, odalar ve iki zindanın verileri `DATA`); yeni zindan = `world_map.gd` içindeki `DUNGEONS` listesine giriş + `crypt.gd` `DATA` içine odalar.

## Müzik
Altı parça var ve oyun duruma göre aralarında yumuşak geçiş yapar: **Külün Altındaki Kor** (menü), **Ocak Başında** (köy, Ocak'ın ışığı), **Kül Ovası** (keşif), **Unutulmuş Mahzen** (zindan), **Solgunluk Geliyor** (yakında düşman varken dövüş) ve **Mezar Bekçisi** (boss). Dövüş bitince birkaç saniye sonra keşif parçası kaldığı yerden devam eder. Tarayıcı sesi ancak ilk tıklama ya da tuştan sonra açar.

Bütün müzik `tools/music/compose.py` ile sıfırdan sentezlendi (hazır örnek ya da başkasının eseri yok), bu yüzden telif ya da atıf gerekmez; oyunla aynı lisansla kullanılabilir. Değiştirmek için betikteki notaları düzenleyip `python3 tools/music/compose.py [parça]` çalıştır (numpy, scipy, ffmpeg gerekir); çıktı `audio/music/*.ogg`. Çalma ve geçişler `scripts/music.gd` (autoload `Music`), hangi parçanın çalacağı `scripts/music_director.gd`.

## Efekt sesleri
26 efekt sesi var: silah savurma (hafif / ağır, hançerde daha ince), isabet (etli, kemik, ruh, kritik vuruşta metal çınlaması, kalkana çarpma), yay, büyü, patlama, zincir şimşek, atılma, zıplama, yere iniş, yaralanma, ölüm, iksir, yetenek, seviye atlama, ganimet toplama, düşman savurması / oku / küresi, iri düşman ve boss yere vuruşu, düşman ölümü (ruhlar ayrı). Düşman sesleri oyuncudan uzaklaştıkça kısılır. Ses düzeyi Ayarlar'daki **Efektler** kaydırıcısında.

Hepsi `tools/music/sfx.py` ile sıfırdan sentezlendi (telif/atıf gerekmez); değiştirmek için `python3 tools/music/sfx.py [ses]`, çıktı `audio/sfx/*.wav`. Çalma `scripts/sound.gd` (autoload `Sound`: `Sound.play("hit")`, `Sound.play_at("enemy_die", konum)`).

## Dosyalar
- `menu.tscn`, `scripts/menu.gd`: giriş ve sınıf seçme ekranı (açılış sahnesi)
- `scripts/main.gd`: dalgalar, ganimet, Ocak etkileşimi, köylüler, ölüm/uyanma, kayıt
- `scripts/player.gd`: hareket, saldırılar, yetenekler, seviye, iksir, binek
- `scripts/attack_data.gd`, `scripts/skill_data.gd`, `scripts/class_data.gd`: sınıf verileri
- `scripts/tree_data.gd`: karakter ağacı verileri
- `scripts/enemy.gd`, `scripts/enemy_model.gd`, `scripts/enemy_arrow.gd`: düşmanlar
- `scripts/projectile.gd`, `scripts/area_effect.gd`, `scripts/fx.gd`: mermiler, alan hasarı, efektler
- `scripts/loot.gd`, `scripts/save_game.gd`, `scripts/mount_model.gd`: ganimet, kayıt, binek
- `scripts/world/villagers.gd`: köy halkı ve repliklar
- `scripts/hud.gd`, `scripts/ui/`: arayüz

## Açık dünya ve ilk köy (`scripts/world/`)
Oyun artık arenada değil, açık dünyanın ortasındaki **Ocak Köyü**'nde başlar. Köyün içi güvenlidir; kapılardan Kül Ovası'na çıkınca Solgunluk yaratıkları dalga dalga gelir.

- **Parçalar (chunk):** Dünya 64 m'lik karelere bölünür; oyuncunun çevresindeki 3x3 parça yüklenir, uzaklaşanlar kaldırılır. Şimdilik dünya 7x7 parça (yaklaşık 450 m), kenarı kalın sis ve görünmez duvar.
- **Bölgeler:** `world_map.gd` içindeki `REGIONS` parça koordinatını el yapımı bir sahneye bağlar. Köy `world/regions/hearth_village.tscn`. Yeni bir biyom ya da yer eklemek için yeni bir bölge sahnesi yapıp buraya eklemek yeterli. Bölgesi olmayan parçalar biyomun dolgu kurallarıyla süslenir (`wild_chunk.gd`: yanmış tarlalar, ölü ağaçlar, kayalar, kırık çitler, terk edilmiş çiftlik evleri).
- **Yollar:** Köyün kuzey (mezarlık), doğu (Fısıltılı Orman) ve güney (çiftlikler) kapılarından dünyaya uzanır; güney yolundan bir patika Çürük Bataklık'a ayrılır.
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

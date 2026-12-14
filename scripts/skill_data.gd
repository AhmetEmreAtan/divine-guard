extends RefCounted
## Dört ilahi yolun yetenek seviye tabloları (tasarım belgesindeki taslak değerler).
## Denge ayarı için yalnızca bu dosyadaki sayıları değiştirmek yeterli.
## Her sınıfın 4 yeteneği aynı tuşları kullanır: Shift hareket, C savunma/destek, X alan hasarı, Z güçlü yetenek.
## Yetenekler karakter seviyesiyle açılır (UNLOCK) ve yetenek puanıyla Sv 5'e kadar yükselir.

const MAX_LEVEL := 5
const KEYS := ["Shift", "C", "X", "Z"]
const ACTIONS := ["skill_speed", "skill_heal", "skill_burst", "skill_aura"]
## Yuva sırasına göre yeteneğin açıldığı karakter seviyesi (belge: Shift 1, C 3, X 6, Z 10).
const UNLOCK := [1, 3, 6, 10]

const CLASS_SKILLS := {
	"kutsal_savasci": ["divine_speed", "divine_heal", "light_burst", "guardian_aura"],
	"isik_buyucusu": ["holy_blink", "light_shield", "holy_fireball", "sky_rain"],
	"isik_okcusu": ["wind_step", "holy_arrow", "arrow_rain", "hawk_eye"],
	"ilahi_yargic": ["light_step", "judgment_mark", "blade_storm", "final_verdict"],
}

## icon: HUD simgesi (scripts/ui/skill_icon.gd), desc: yetenek panelindeki kısa açıklama.
const SKILLS := {
	# ------------------------------------------------ Kutsal Savaşçı
	"divine_speed": {
		"name": "Divine Speed", "icon": "speed",
		"desc": "Süreli hareket hızı artışı",
		# bonus: hız artışı (0.10 = %10), duration: süre (sn), cooldown: bekleme (sn)
		"levels": [
			{"bonus": 0.10, "duration": 5.0, "cooldown": 20.0},
			{"bonus": 0.15, "duration": 5.0, "cooldown": 18.0},
			{"bonus": 0.25, "duration": 8.0, "cooldown": 16.0},
			{"bonus": 0.35, "duration": 8.0, "cooldown": 14.0},
			{"bonus": 0.50, "duration": 10.0, "cooldown": 10.0},
		],
	},
	"divine_heal": {
		"name": "Divine Heal", "icon": "heal",
		"desc": "Can yeniler",
		"levels": [
			{"heal": 10.0, "cooldown": 15.0},
			{"heal": 15.0, "cooldown": 14.0},
			{"heal": 20.0, "cooldown": 12.0},
			{"heal": 30.0, "cooldown": 10.0},
			{"heal": 40.0, "cooldown": 8.0},
		],
	},
	"light_burst": {
		"name": "Light Burst", "icon": "burst",
		"desc": "Çevredeki düşmanlara yıldırım",
		"levels": [
			{"damage": 30.0, "radius": 4.0, "cooldown": 12.0},
			{"damage": 40.0, "radius": 4.0, "cooldown": 11.0},
			{"damage": 55.0, "radius": 5.0, "cooldown": 10.0},
			{"damage": 70.0, "radius": 5.0, "cooldown": 9.0},
			{"damage": 90.0, "radius": 6.0, "cooldown": 8.0},
		],
	},
	"guardian_aura": {
		"name": "Guardian Aura", "icon": "aura",
		"desc": "Hasarı azaltır, düşmanları üstüne çeker",
		"levels": [
			{"reduction": 0.10, "duration": 6.0, "radius": 5.0, "cooldown": 25.0},
			{"reduction": 0.15, "duration": 6.0, "radius": 5.0, "cooldown": 23.0},
			{"reduction": 0.20, "duration": 8.0, "radius": 6.0, "cooldown": 21.0},
			{"reduction": 0.25, "duration": 8.0, "radius": 6.0, "cooldown": 19.0},
			{"reduction": 0.30, "duration": 10.0, "radius": 7.0, "cooldown": 16.0},
		],
	},
	# ------------------------------------------------ Işık Büyücüsü
	"holy_blink": {
		"name": "Kutsal Işınlanma", "icon": "blink",
		"desc": "Fare yönüne kısa ışınlanma",
		"levels": [
			{"distance": 4.0, "cooldown": 12.0},
			{"distance": 5.0, "cooldown": 11.0},
			{"distance": 5.0, "cooldown": 10.0},
			{"distance": 6.0, "cooldown": 9.0},
			{"distance": 7.0, "cooldown": 8.0},
		],
	},
	"light_shield": {
		"name": "Işık Kalkanı", "icon": "shield",
		"desc": "Hasar emen kalkan",
		"levels": [
			{"absorb": 20.0, "duration": 5.0, "cooldown": 18.0},
			{"absorb": 30.0, "duration": 5.0, "cooldown": 16.0},
			{"absorb": 40.0, "duration": 6.0, "cooldown": 15.0},
			{"absorb": 55.0, "duration": 6.0, "cooldown": 13.0},
			{"absorb": 70.0, "duration": 8.0, "cooldown": 12.0},
		],
	},
	"holy_fireball": {
		"name": "Kutsal Ateş Topu", "icon": "fireball",
		"desc": "Çarptığı yerde patlayan ateş topu",
		# Belgedeki mana maliyeti henüz yok: mana sistemi gelince eklenecek (T)
		"levels": [
			{"damage": 35.0, "radius": 2.0, "cooldown": 6.0},
			{"damage": 45.0, "radius": 2.0, "cooldown": 6.0},
			{"damage": 60.0, "radius": 3.0, "cooldown": 5.0},
			{"damage": 80.0, "radius": 3.0, "cooldown": 5.0},
			{"damage": 100.0, "radius": 3.5, "cooldown": 4.0},
		],
	},
	"sky_rain": {
		"name": "Gök Yağmuru", "icon": "rain",
		"desc": "Fare noktasına ışık okları yağar",
		"levels": [
			{"dps": 15.0, "duration": 4.0, "radius": 5.0, "cooldown": 30.0},
			{"dps": 20.0, "duration": 4.0, "radius": 5.0, "cooldown": 28.0},
			{"dps": 25.0, "duration": 5.0, "radius": 6.0, "cooldown": 26.0},
			{"dps": 30.0, "duration": 5.0, "radius": 6.0, "cooldown": 24.0},
			{"dps": 40.0, "duration": 6.0, "radius": 7.0, "cooldown": 20.0},
		],
	},
	# ------------------------------------------------ Işık Okçusu
	"wind_step": {
		"name": "Rüzgâr Adımı", "icon": "leap",
		"desc": "Geriye sıçrar, sonra hızlanır",
		# speed: sıçradıktan sonra 2 sn hız artışı
		"levels": [
			{"distance": 3.0, "speed": 0.0, "cooldown": 10.0},
			{"distance": 3.5, "speed": 0.10, "cooldown": 9.0},
			{"distance": 4.0, "speed": 0.15, "cooldown": 8.0},
			{"distance": 4.5, "speed": 0.20, "cooldown": 7.0},
			{"distance": 5.0, "speed": 0.30, "cooldown": 6.0},
		],
	},
	"holy_arrow": {
		"name": "Kutsal Ok", "icon": "arrow",
		"desc": "Düşmanları delip geçen ok",
		"levels": [
			{"damage": 40.0, "pierce": 2, "cooldown": 8.0},
			{"damage": 50.0, "pierce": 2, "cooldown": 8.0},
			{"damage": 65.0, "pierce": 3, "cooldown": 7.0},
			{"damage": 85.0, "pierce": 3, "cooldown": 6.0},
			{"damage": 110.0, "pierce": 4, "cooldown": 5.0},
		],
	},
	"arrow_rain": {
		"name": "Ok Yağmuru", "icon": "rain",
		"desc": "Fare noktasına ok yağar",
		"levels": [
			{"dps": 12.0, "duration": 3.0, "radius": 4.0, "cooldown": 14.0},
			{"dps": 16.0, "duration": 3.0, "radius": 4.0, "cooldown": 13.0},
			{"dps": 20.0, "duration": 4.0, "radius": 5.0, "cooldown": 12.0},
			{"dps": 26.0, "duration": 4.0, "radius": 5.0, "cooldown": 11.0},
			{"dps": 34.0, "duration": 5.0, "radius": 6.0, "cooldown": 10.0},
		],
	},
	"hawk_eye": {
		"name": "Şahin Gözü", "icon": "eye",
		"desc": "Süreli kritik vuruş şansı",
		"levels": [
			{"crit": 0.15, "duration": 6.0, "cooldown": 30.0},
			{"crit": 0.20, "duration": 6.0, "cooldown": 28.0},
			{"crit": 0.25, "duration": 8.0, "cooldown": 26.0},
			{"crit": 0.30, "duration": 8.0, "cooldown": 24.0},
			{"crit": 0.40, "duration": 10.0, "cooldown": 20.0},
		],
	},
	# ------------------------------------------------ İlahi Yargıç
	"light_step": {
		"name": "Işık Adımı", "icon": "step",
		"desc": "Faredeki düşmanın arkasına ışınlanır",
		# bonus: ışınlandıktan sonraki ilk saldırıya ek hasar
		"levels": [
			{"range": 6.0, "bonus": 0.20, "cooldown": 12.0},
			{"range": 7.0, "bonus": 0.25, "cooldown": 11.0},
			{"range": 8.0, "bonus": 0.30, "cooldown": 10.0},
			{"range": 9.0, "bonus": 0.40, "cooldown": 9.0},
			{"range": 10.0, "bonus": 0.50, "cooldown": 8.0},
		],
	},
	"judgment_mark": {
		"name": "Yargı Mührü", "icon": "mark",
		"desc": "İşaretli düşman fazla hasar alır",
		"levels": [
			{"amp": 0.15, "duration": 5.0, "cooldown": 14.0},
			{"amp": 0.20, "duration": 5.0, "cooldown": 13.0},
			{"amp": 0.25, "duration": 6.0, "cooldown": 12.0},
			{"amp": 0.30, "duration": 6.0, "cooldown": 11.0},
			{"amp": 0.40, "duration": 8.0, "cooldown": 10.0},
		],
	},
	"blade_storm": {
		"name": "Kılıç Fırtınası", "icon": "storm",
		"desc": "Dönerek çevreye hasar",
		"levels": [
			{"dps": 18.0, "duration": 2.0, "radius": 3.0, "cooldown": 12.0},
			{"dps": 24.0, "duration": 2.0, "radius": 3.0, "cooldown": 11.0},
			{"dps": 30.0, "duration": 2.5, "radius": 3.5, "cooldown": 10.0},
			{"dps": 38.0, "duration": 2.5, "radius": 3.5, "cooldown": 9.0},
			{"dps": 48.0, "duration": 3.0, "radius": 4.0, "cooldown": 8.0},
		],
	},
	"final_verdict": {
		"name": "Son Hüküm", "icon": "execute",
		"desc": "Canı eşiğin altındaki düşmanı infaz eder",
		# threshold: infaz eşiği (can oranı), damage: eşik üstündeyse verilen hasar
		"levels": [
			{"threshold": 0.15, "damage": 80.0, "cooldown": 35.0},
			{"threshold": 0.18, "damage": 100.0, "cooldown": 32.0},
			{"threshold": 0.20, "damage": 120.0, "cooldown": 30.0},
			{"threshold": 0.25, "damage": 150.0, "cooldown": 27.0},
			{"threshold": 0.30, "damage": 180.0, "cooldown": 24.0},
		],
	},
}


static func order_for(class_id: String) -> Array:
	return CLASS_SKILLS.get(class_id, CLASS_SKILLS["kutsal_savasci"])


## Oyuncuya yeteneğin ne yaptığını ve nasıl kullanılacağını anlatan açıklamalar
## (karakter ağacındaki Yetenekler sekmesi ve yetenek çubuğu üzerine gelince açılan kart).
const GUIDE := {
	# Kutsal Savaşçı
	"divine_speed": "Birkaç saniyeliğine çok daha hızlı koşarsın. Kaçmak, kuşatmadan çıkmak ya da uzaktaki düşmana hızla yetişmek için kullan.",
	"divine_heal": "Anında biraz can yenilersin. İksirden bağımsızdır; canın azalınca bekleme süresi dolduysa hemen bas.",
	"light_burst": "Etrafındaki herkese ışık patlamasıyla hasar verirsin. Düşmanlar seni sardığında en etkili yetenek.",
	"guardian_aura": "Bir süre aldığın hasar azalır ve yakındaki düşmanlar sana çekilir. Kalabalığı toplayıp sonra Light Burst ile vurmak için ideal.",
	# Işık Büyücüsü
	"holy_blink": "Farenin gösterdiği yöne kısa mesafe ışınlanırsın; ışınlanırken bir an hasar almazsın. Yakına gelen düşmandan kurtulmak için kullan.",
	"light_shield": "Belli miktarda hasarı emen bir kalkan oluşur. Kalkan bitene ya da süre dolana kadar önce o hasar alır.",
	"holy_fireball": "Farenin yönüne bir ateş topu atarsın; çarptığı yerde patlar ve çevresindekilere de hasar verir. Bekleme süresi kısa, sık kullan.",
	"sky_rain": "Farenin gösterdiği noktaya birkaç saniye boyunca ışık okları yağar. Düşmanları alana çek ya da toplu durdukları yere at.",
	# Işık Okçusu
	"wind_step": "Baktığın yönün tersine geriye sıçrarsın; yüksek seviyede ardından kısa süre hızlanırsın. Düşmanla aranı açıp ok atmaya devam et.",
	"holy_arrow": "Önündeki düşmanları delip geçen güçlü bir ok atarsın. Düşmanları bir sıraya dizip hepsini birden vur.",
	"arrow_rain": "Farenin gösterdiği noktaya birkaç saniye boyunca ok yağar. Kalabalık gruplar ve yavaş düşmanlar için.",
	"hawk_eye": "Bir süre kritik vuruş şansın çok artar. Güçlü bir düşmana ya da komutana saldırmadan hemen önce kullan.",
	# İlahi Yargıç
	"light_step": "Farenin yakınındaki düşmanın arkasına ışınlanırsın ve sonraki ilk vuruşun ek hasar verir. Yargıç arkadan vurunca zaten fazla hasar verir.",
	"judgment_mark": "Farenin yakınındaki düşmanı işaretlersin; işaret sürerken ona yapılan tüm hasar artar. Önce işaretle, sonra saldır.",
	"blade_storm": "Birkaç saniye dönerek etrafındaki herkese sürekli hasar verirsin; fırtına seninle birlikte hareket eder.",
	"final_verdict": "Farenin yakınındaki düşmanın canı eşiğin altındaysa tek vuruşta öldürürsün; değilse yine büyük hasar verir. Komutanlarda infaz çalışmaz.",
}

## Temel saldırıların açıklamaları (sınıfa göre).
const BASIC_GUIDE := {
	"kutsal_savasci": {
		"combo": "Sol tıkla art arda üç vuruş: yatay kesik, ters kesik ve öne atılarak tepeden vuruş. Üçüncü vuruş en güçlüsüdür.",
		"heavy": "Sağ tık: kısa bir hazırlıktan sonra geniş açılı güçlü bir vuruş, düşmanları geri iter.",
	},
	"isik_buyucusu": {
		"combo": "Sol tıkla farenin yönüne ışık kıvılcımları atarsın; üçüncü atış patlayan bir küredir.",
		"heavy": "Sağ tık: yüklü, büyük bir küre atarsın; çarptığı yerde geniş alanda patlar.",
	},
	"isik_okcusu": {
		"combo": "Sol tıkla farenin yönüne ok atarsın; üçüncü atışta yelpaze gibi üç ok çıkar.",
		"heavy": "Sağ tık: yayı gerip birkaç düşmanı delip geçen güçlü bir ok atarsın; atarken biraz geri çekilirsin.",
	},
	"ilahi_yargic": {
		"combo": "Sol tıkla hızlı iki hançer vuruşu ve bir çapraz kesik. Düşmana arkadan vurursan fazla hasar verirsin.",
		"heavy": "Sağ tık: öne doğru uzun atılıp hançeri saplarsın; arkadan vurursan çok daha güçlüdür.",
	},
}
const DASH_GUIDE := "Hareket ettiğin yöne hızla atılırsın; atılma sırasında hasar almazsın. Saldırılardan kaçmak için en önemli hareket."


## Yetenek uzmanlıkları: yetenek Sv 3'e ve Sv 5'e ulaşınca iki seçenekten biri seçilir (sıfırlamadan değişmez).
## mul: değeri çarpar, add: değere ekler (skill_stats'ta uygulanır). Özel davranışlı olanların kimliği
## player.gd içinde kontrol edilir (ör. "fireball_triple").
const MOD_LEVELS := [3, 5]
const SKILL_MODS := {
	# ------------------------------------------------ Kutsal Savaşçı
	"divine_speed": [
		[{"id": "ds_wind", "name": "Rüzgâr Gibi", "desc": "Hız artışı %50 daha fazla.", "mul": {"bonus": 1.5}},
		 {"id": "ds_long", "name": "Uzun Yol", "desc": "Süre %60 daha uzun.", "mul": {"duration": 1.6}}],
		[{"id": "speed_invuln", "name": "Işık Perdesi", "desc": "Hızlanınca 1 sn hiç hasar almazsın."},
		 {"id": "ds_fresh", "name": "Tazelenme", "desc": "Bekleme süresi -%35.", "mul": {"cooldown": 0.65}}],
	],
	"divine_heal": [
		[{"id": "dh_more", "name": "Bol Şifa", "desc": "İyileşme %60 daha fazla.", "mul": {"heal": 1.6}},
		 {"id": "dh_fast", "name": "Çabuk Dua", "desc": "Bekleme süresi -%35.", "mul": {"cooldown": 0.65}}],
		[{"id": "heal_burst", "name": "Kutsal Işık", "desc": "İyileşirken 3 m çevreye 20 hasar verirsin."},
		 {"id": "heal_ward", "name": "Arınma", "desc": "İyileştikten sonra 4 sn alınan hasar -%25."}],
	],
	"light_burst": [
		[{"id": "lb_wide", "name": "Geniş Patlama", "desc": "Alan %40 daha büyük.", "mul": {"radius": 1.4}},
		 {"id": "lb_dense", "name": "Yoğun Işık", "desc": "Hasar +%35.", "mul": {"damage": 1.35}}],
		[{"id": "burst_double", "name": "Çifte Patlama", "desc": "0,6 sn sonra yarı hasarlı ikinci bir patlama."},
		 {"id": "lb_fast", "name": "Kör Edici", "desc": "Bekleme süresi -%30.", "mul": {"cooldown": 0.7}}],
	],
	"guardian_aura": [
		[{"id": "ga_iron", "name": "Demir İrade", "desc": "Hasar azaltma %60 daha fazla.", "mul": {"reduction": 1.6}},
		 {"id": "ga_long", "name": "Uzun Koruma", "desc": "Süre %50 daha uzun.", "mul": {"duration": 1.5}}],
		[{"id": "ga_pull", "name": "Geniş Çekim", "desc": "Çekim alanı %60 daha büyük.", "mul": {"radius": 1.6}},
		 {"id": "ga_fast", "name": "Kalkan Duvarı", "desc": "Bekleme süresi -%30.", "mul": {"cooldown": 0.7}}],
	],
	# ------------------------------------------------ Işık Büyücüsü
	"holy_blink": [
		[{"id": "hb_far", "name": "Uzak Işık", "desc": "Mesafe %50 daha uzun.", "mul": {"distance": 1.5}},
		 {"id": "hb_fast", "name": "Kıpırtı", "desc": "Bekleme süresi -%30.", "mul": {"cooldown": 0.7}}],
		[{"id": "blink_burst", "name": "Işık İzi", "desc": "Ayrıldığın yerde 2,5 m'lik 25 hasarlık patlama kalır."},
		 {"id": "blink_haste", "name": "Yankı", "desc": "Işınlanınca 3 sn +%25 koşu hızı."}],
	],
	"light_shield": [
		[{"id": "ls_thick", "name": "Kalın Kalkan", "desc": "Emilim %60 daha fazla.", "mul": {"absorb": 1.6}},
		 {"id": "ls_long", "name": "Kalıcı Kalkan", "desc": "Süre %60 daha uzun.", "mul": {"duration": 1.6}}],
		[{"id": "shield_nova", "name": "Patlayan Kalkan", "desc": "Kalkan kırılınca 3 m çevreye 30 hasar verir."},
		 {"id": "ls_fast", "name": "Hızlı Örgü", "desc": "Bekleme süresi -%30.", "mul": {"cooldown": 0.7}}],
	],
	"holy_fireball": [
		[{"id": "hf_hot", "name": "Kızgın Alev", "desc": "Hasar +%30.", "mul": {"damage": 1.3}},
		 {"id": "hf_wide", "name": "Büyük Patlama", "desc": "Patlama alanı %50 daha büyük.", "mul": {"radius": 1.5}}],
		[{"id": "fireball_triple", "name": "Üçlü Ateş", "desc": "Yelpaze gibi üç ateş topu atarsın."},
		 {"id": "hf_fast", "name": "Ateş Seli", "desc": "Bekleme süresi -%35.", "mul": {"cooldown": 0.65}}],
	],
	"sky_rain": [
		[{"id": "sr_long", "name": "Uzun Yağmur", "desc": "Süre %50 daha uzun.", "mul": {"duration": 1.5}},
		 {"id": "sr_wide", "name": "Geniş Gök", "desc": "Alan %35 daha büyük.", "mul": {"radius": 1.35}}],
		[{"id": "sr_hard", "name": "Sağanak", "desc": "Saniyedeki hasar +%40.", "mul": {"dps": 1.4}},
		 {"id": "sr_fast", "name": "Sık Bulut", "desc": "Bekleme süresi -%35.", "mul": {"cooldown": 0.65}}],
	],
	# ------------------------------------------------ Işık Okçusu
	"wind_step": [
		[{"id": "ws_far", "name": "Uzun Sıçrayış", "desc": "Mesafe %50 daha uzun.", "mul": {"distance": 1.5}},
		 {"id": "ws_fast", "name": "Hafif Ayak", "desc": "Bekleme süresi -%30.", "mul": {"cooldown": 0.7}}],
		[{"id": "step_volley", "name": "Geri Atış", "desc": "Sıçrarken önüne 3 ok atarsın (her biri 15 hasar)."},
		 {"id": "ws_spirit", "name": "Rüzgâr Ruhu", "desc": "Sıçradıktan sonra +%25 koşu hızı.", "add": {"speed": 0.25}}],
	],
	"holy_arrow": [
		[{"id": "ha_sharp", "name": "Keskin Uç", "desc": "Hasar +%35.", "mul": {"damage": 1.35}},
		 {"id": "ha_pierce", "name": "Delici", "desc": "2 düşmanı daha delip geçer.", "add": {"pierce": 2}}],
		[{"id": "arrow_multi", "name": "Çoklu Ok", "desc": "Yelpaze gibi üç ok atarsın."},
		 {"id": "ha_fast", "name": "Seri El", "desc": "Bekleme süresi -%35.", "mul": {"cooldown": 0.65}}],
	],
	"arrow_rain": [
		[{"id": "ar_wide", "name": "Geniş Sağanak", "desc": "Alan %35 daha büyük.", "mul": {"radius": 1.35}},
		 {"id": "ar_long", "name": "Uzun Sağanak", "desc": "Süre %50 daha uzun.", "mul": {"duration": 1.5}}],
		[{"id": "ar_hard", "name": "Çelik Yağmur", "desc": "Saniyedeki hasar +%40.", "mul": {"dps": 1.4}},
		 {"id": "ar_fast", "name": "Dolu Sadak", "desc": "Bekleme süresi -%35.", "mul": {"cooldown": 0.65}}],
	],
	"hawk_eye": [
		[{"id": "he_sharp", "name": "Keskin Bakış", "desc": "Kritik artışı %50 daha fazla.", "mul": {"crit": 1.5}},
		 {"id": "he_long", "name": "Sabırlı Av", "desc": "Süre %50 daha uzun.", "mul": {"duration": 1.5}}],
		[{"id": "hawk_dmg", "name": "Avcı Gözü", "desc": "Şahin Gözü sürerken +%20 hasar."},
		 {"id": "he_fast", "name": "Tetikte", "desc": "Bekleme süresi -%30.", "mul": {"cooldown": 0.7}}],
	],
	# ------------------------------------------------ İlahi Yargıç
	"light_step": [
		[{"id": "lst_far", "name": "Uzun Gölge", "desc": "Menzil %40 daha uzun.", "mul": {"range": 1.4}},
		 {"id": "lst_deep", "name": "Derin Yara", "desc": "Sonraki vuruşun ek hasarı %50 daha fazla.", "mul": {"bonus": 1.5}}],
		[{"id": "step_invuln", "name": "Gölge Dansı", "desc": "Işınlandıktan sonra 1 sn hiç hasar almazsın."},
		 {"id": "lst_fast", "name": "Sessiz Adım", "desc": "Bekleme süresi -%35.", "mul": {"cooldown": 0.65}}],
	],
	"judgment_mark": [
		[{"id": "jm_deep", "name": "Ağır Mühür", "desc": "Ek hasar %40 daha fazla.", "mul": {"amp": 1.4}},
		 {"id": "jm_long", "name": "Kalıcı Mühür", "desc": "Süre %50 daha uzun.", "mul": {"duration": 1.5}}],
		[{"id": "mark_spread", "name": "Yayılan Hüküm", "desc": "Hedefin yakınındaki 2 düşman daha işaretlenir."},
		 {"id": "jm_fast", "name": "Hızlı Yargı", "desc": "Bekleme süresi -%35.", "mul": {"cooldown": 0.65}}],
	],
	"blade_storm": [
		[{"id": "bs_wide", "name": "Geniş Girdap", "desc": "Alan %30 daha büyük.", "mul": {"radius": 1.3}},
		 {"id": "bs_long", "name": "Uzun Fırtına", "desc": "Süre %50 daha uzun.", "mul": {"duration": 1.5}}],
		[{"id": "bs_hard", "name": "Keskin Rüzgâr", "desc": "Saniyedeki hasar +%40.", "mul": {"dps": 1.4}},
		 {"id": "storm_haste", "name": "Kasırga", "desc": "Fırtına sürerken +%30 koşu hızı."}],
	],
	"final_verdict": [
		[{"id": "fv_wide", "name": "Geniş Hüküm", "desc": "İnfaz eşiği %30 daha yüksek.", "mul": {"threshold": 1.3}},
		 {"id": "fv_heavy", "name": "Ağır Ceza", "desc": "İnfaz edilemeyene verdiği hasar +%40.", "mul": {"damage": 1.4}}],
		[{"id": "verdict_reset", "name": "Zincirleme", "desc": "İnfaz edince bekleme süresi sıfırlanır."},
		 {"id": "fv_fast", "name": "Sık Hüküm", "desc": "Bekleme süresi -%30.", "mul": {"cooldown": 0.7}}],
	],
}


static func find_mod(skill_id: String, mod_id: String) -> Dictionary:
	for tier in SKILL_MODS.get(skill_id, []):
		for o in tier:
			if o["id"] == mod_id:
				return o
	return {}


## Seviye değerlerine seçilen uzmanlıkları uygular (yeni sözlük döner).
static func apply_mods(skill_id: String, base: Dictionary, chosen: Array) -> Dictionary:
	if chosen.is_empty():
		return base
	var st := base.duplicate()
	for mid in chosen:
		var o := find_mod(skill_id, str(mid))
		for k in o.get("mul", {}):
			if st.has(k):
				st[k] = st[k] * o["mul"][k]
		for k in o.get("add", {}):
			st[k] = st.get(k, 0) + o["add"][k]
	if st.has("pierce"):
		st["pierce"] = int(st["pierce"])
	return st

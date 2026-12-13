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

extends RefCounted
## Dört ilahi yol (sınıf). Tasarım belgesindeki sınıf tablosundan gelir.
## playable = false olanlar seçim ekranında "Yakında" olarak görünür.

const ORDER := ["kutsal_savasci", "isik_buyucusu", "isik_okcusu", "ilahi_yargic"]

const CLASSES := {
	"kutsal_savasci": {
		"name": "Kutsal Savaşçı",
		"role": "Yakın dövüş, savunma",
		"weapon": "Kılıç",
		"color": Color(1.0, 0.82, 0.35),
		"playable": true,
		"skills": [
			"[Shift] Divine Speed: süreli hız artışı",
			"[C] Divine Heal: can yeniler",
			"[X] Light Burst: çevreye yıldırım",
			"[Z] Guardian Aura: hasar azaltır, düşmanı çeker",
		],
	},
	"isik_buyucusu": {
		"name": "Işık Büyücüsü",
		"role": "Uzaktan alan hasarı",
		"weapon": "Asa",
		"color": Color(0.55, 0.75, 1.0),
		"playable": false,
		"skills": [
			"[Shift] Kutsal Işınlanma",
			"[C] Işık Kalkanı",
			"[X] Kutsal Ateş Topu",
			"[Z] Gök Yağmuru",
		],
	},
	"isik_okcusu": {
		"name": "Işık Okçusu",
		"role": "Uzaktan tek hedef",
		"weapon": "Yay",
		"color": Color(0.55, 0.95, 0.6),
		"playable": false,
		"skills": [
			"[Shift] Rüzgâr Adımı",
			"[C] Kutsal Ok",
			"[X] Ok Yağmuru",
			"[Z] Şahin Gözü",
		],
	},
	"ilahi_yargic": {
		"name": "İlahi Yargıç",
		"role": "Suikastçı",
		"weapon": "Çift hançer",
		"color": Color(0.85, 0.6, 1.0),
		"playable": false,
		"skills": [
			"[Shift] Işık Adımı",
			"[C] Yargı Mührü",
			"[X] Kılıç Fırtınası",
			"[Z] Son Hüküm",
		],
	},
}

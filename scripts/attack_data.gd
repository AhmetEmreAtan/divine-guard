extends RefCounted
## Sınıflara göre temel saldırılar (sol tık 3'lü kombo, sağ tık ağır saldırı) ve temel nitelikler.
## Denge için yalnızca bu dosyadaki sayıları değiştirmek yeterli. Tüm değerler taslak (T).
##
## Vuruş alanları: windup hazırlık (sn), active vuruş anı, recover toparlanma, dmg hasar,
## move saldırırken hız çarpanı, lunge öne atılma hızı.
## Yakın dövüş: reach menzil (m), arc açı (derece), knock geri itme.
## Uzak (shot doluysa): speed hız, range menzil, pierce delme, explode patlama yarıçapı,
## spread mermi sayısı, spread_deg yelpaze açısı, shape orb/arrow, size top boyu.

const STATS := {
	# hp: can, speed: koşu hızı (m/sn), crit: temel kritik şansı
	"kutsal_savasci": {"hp": 100.0, "speed": 7.0, "crit": 0.05},
	"isik_buyucusu": {"hp": 80.0, "speed": 6.8, "crit": 0.05},
	"isik_okcusu": {"hp": 85.0, "speed": 7.3, "crit": 0.10},
	"ilahi_yargic": {"hp": 75.0, "speed": 7.6, "crit": 0.10},
}

const ATTACKS := {
	"kutsal_savasci": {
		"combo": [
			{"name": "Yatay kesik", "windup": 0.07, "active": 0.12, "recover": 0.12, "dmg": 10.0, "reach": 2.6, "arc": 120.0, "knock": 1.0, "lunge": 3.0, "move": 0.45},
			{"name": "Ters kesik", "windup": 0.07, "active": 0.12, "recover": 0.12, "dmg": 12.0, "reach": 2.6, "arc": 120.0, "knock": 1.0, "lunge": 3.0, "move": 0.45},
			{"name": "Tepeden vuruş", "windup": 0.16, "active": 0.1, "recover": 0.24, "dmg": 20.0, "reach": 3.0, "arc": 70.0, "knock": 1.6, "lunge": 7.0, "move": 0.2},
		],
		"heavy": {"name": "Sert vuruş", "windup": 0.45, "active": 0.1, "recover": 0.35, "dmg": 35.0, "reach": 3.2, "arc": 160.0, "knock": 2.2, "lunge": 4.0, "move": 0.15},
		"heavy_cd": 0.6,
	},
	"isik_buyucusu": {
		"combo": [
			{"name": "Işık kıvılcımı", "windup": 0.1, "active": 0.05, "recover": 0.16, "dmg": 9.0, "knock": 0.5, "lunge": 0.0, "move": 0.6,
				"shot": {"speed": 20.0, "range": 14.0, "shape": "orb", "size": 0.18}},
			{"name": "Işık kıvılcımı", "windup": 0.1, "active": 0.05, "recover": 0.16, "dmg": 9.0, "knock": 0.5, "lunge": 0.0, "move": 0.6,
				"shot": {"speed": 20.0, "range": 14.0, "shape": "orb", "size": 0.18}},
			{"name": "Işık küresi", "windup": 0.2, "active": 0.05, "recover": 0.25, "dmg": 16.0, "knock": 1.2, "lunge": 0.0, "move": 0.4,
				"shot": {"speed": 16.0, "range": 14.0, "shape": "orb", "size": 0.3, "explode": 1.6}},
		],
		"heavy": {"name": "Yüklü küre", "windup": 0.5, "active": 0.05, "recover": 0.3, "dmg": 30.0, "knock": 2.0, "lunge": 0.0, "move": 0.25,
			"shot": {"speed": 13.0, "range": 13.0, "shape": "orb", "size": 0.42, "explode": 2.6}},
		"heavy_cd": 1.0,
	},
	"isik_okcusu": {
		"combo": [
			{"name": "Ok", "windup": 0.12, "active": 0.04, "recover": 0.12, "dmg": 11.0, "knock": 0.6, "lunge": 0.0, "move": 0.65,
				"shot": {"speed": 32.0, "range": 20.0, "shape": "arrow"}},
			{"name": "Ok", "windup": 0.12, "active": 0.04, "recover": 0.12, "dmg": 11.0, "knock": 0.6, "lunge": 0.0, "move": 0.65,
				"shot": {"speed": 32.0, "range": 20.0, "shape": "arrow"}},
			{"name": "Üçlü ok", "windup": 0.18, "active": 0.04, "recover": 0.22, "dmg": 9.0, "knock": 0.8, "lunge": 0.0, "move": 0.5,
				"shot": {"speed": 30.0, "range": 18.0, "shape": "arrow", "spread": 3, "spread_deg": 16.0}},
		],
		"heavy": {"name": "Gerilmiş ok", "windup": 0.55, "active": 0.04, "recover": 0.25, "dmg": 42.0, "knock": 2.0, "lunge": -3.0, "move": 0.2,
			"shot": {"speed": 44.0, "range": 24.0, "shape": "arrow", "pierce": 3}},
		"heavy_cd": 0.9,
	},
	"ilahi_yargic": {
		# Yargıç arkadan vurunca BACKSTAB kat hasar verir
		"combo": [
			{"name": "Sağ hançer", "windup": 0.04, "active": 0.08, "recover": 0.07, "dmg": 8.0, "reach": 2.2, "arc": 110.0, "knock": 0.6, "lunge": 4.0, "move": 0.6},
			{"name": "Sol hançer", "windup": 0.04, "active": 0.08, "recover": 0.07, "dmg": 8.0, "reach": 2.2, "arc": 110.0, "knock": 0.6, "lunge": 4.0, "move": 0.6},
			{"name": "Çapraz kesik", "windup": 0.1, "active": 0.08, "recover": 0.16, "dmg": 17.0, "reach": 2.5, "arc": 140.0, "knock": 1.3, "lunge": 6.0, "move": 0.35},
		],
		"heavy": {"name": "Saplama", "windup": 0.25, "active": 0.08, "recover": 0.25, "dmg": 28.0, "reach": 2.8, "arc": 50.0, "knock": 1.5, "lunge": 13.0, "move": 0.2},
		"heavy_cd": 0.8,
	},
}

const BACKSTAB := 1.5
const CRIT_MULT := 1.75
## Her karakter seviyesinde: + can, + hasar oranı (T)
const HP_PER_LEVEL := 6.0
const DMG_PER_LEVEL := 0.03
const MAX_CHAR_LEVEL := 30


## Bir sonraki seviyeye gereken deneyim (T). Her seviyede katlanarak artar:
## Sv1→2: 90, Sv5: 366, Sv10: 981, Sv20: 3111, Sv29: 5052 (sıradan düşman 4-22 XP verir).
static func xp_needed(level: int) -> int:
	var n := level - 1
	return 90 + 45 * n + 6 * n * n

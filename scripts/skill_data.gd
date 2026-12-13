extends RefCounted
## Kutsal Savaşçı yeteneklerinin seviye tabloları (tasarım belgesindeki taslak değerler).
## Denge ayarı için yalnızca bu dosyadaki sayıları değiştirmek yeterli.

const ORDER := ["divine_speed", "divine_heal", "light_burst", "guardian_aura"]

const SKILLS := {
	"divine_speed": {
		"name": "Divine Speed",
		"key": "Shift",
		"action": "skill_speed",
		# bonus: hareket hızı artışı (0.10 = %10), duration: süre (sn), cooldown: bekleme (sn)
		"levels": [
			{"bonus": 0.10, "duration": 5.0, "cooldown": 20.0},
			{"bonus": 0.15, "duration": 5.0, "cooldown": 18.0},
			{"bonus": 0.25, "duration": 8.0, "cooldown": 16.0},
			{"bonus": 0.35, "duration": 8.0, "cooldown": 14.0},
			{"bonus": 0.50, "duration": 10.0, "cooldown": 10.0},
		],
	},
	"divine_heal": {
		"name": "Divine Heal",
		"key": "C",
		"action": "skill_heal",
		# heal: yenilenen can (maksimum canı aşamaz)
		"levels": [
			{"heal": 10.0, "cooldown": 15.0},
			{"heal": 15.0, "cooldown": 14.0},
			{"heal": 20.0, "cooldown": 12.0},
			{"heal": 30.0, "cooldown": 10.0},
			{"heal": 40.0, "cooldown": 8.0},
		],
	},
	"light_burst": {
		"name": "Light Burst",
		"key": "X",
		"action": "skill_burst",
		# damage: hasar, radius: yarıçap (m)
		"levels": [
			{"damage": 30.0, "radius": 4.0, "cooldown": 12.0},
			{"damage": 40.0, "radius": 4.0, "cooldown": 11.0},
			{"damage": 55.0, "radius": 5.0, "cooldown": 10.0},
			{"damage": 70.0, "radius": 5.0, "cooldown": 9.0},
			{"damage": 90.0, "radius": 6.0, "cooldown": 8.0},
		],
	},
	"guardian_aura": {
		"name": "Guardian Aura",
		"key": "Z",
		"action": "skill_aura",
		# reduction: hasar azaltma (0.10 = %10), radius: düşmanları çekme yarıçapı (m)
		"levels": [
			{"reduction": 0.10, "duration": 6.0, "radius": 5.0, "cooldown": 25.0},
			{"reduction": 0.15, "duration": 6.0, "radius": 5.0, "cooldown": 23.0},
			{"reduction": 0.20, "duration": 8.0, "radius": 6.0, "cooldown": 21.0},
			{"reduction": 0.25, "duration": 8.0, "radius": 6.0, "cooldown": 19.0},
			{"reduction": 0.30, "duration": 10.0, "radius": 7.0, "cooldown": 16.0},
		],
	},
}

const MAX_LEVEL := 5

extends Node
## Gün/gece döngüsü: güneşi (geceleri ayı) döndürür, ışık ve ortam renklerini saate göre karıştırır,
## fenerleri ve Ocak'ı geceleri güçlendirir, sisi geceleri koyulaştırır.
## Saat 0-24. DAY_LENGTH gerçek saniyede bir tam gün geçer (T: 8 dakika).

const MK := preload("res://scripts/world/mesh_kit.gd")
const WildChunk := preload("res://scripts/world/wild_chunk.gd")

signal hour_changed(hour: int)

const DAY_LENGTH := 480.0

## Saat anahtarları: [saat, ışık rengi, ışık gücü, ortam rengi, ortam gücü, gökyüzü/arka plan]
const KEYS := [
	[0.0, Color(0.55, 0.65, 1.0), 0.32, Color(0.3, 0.36, 0.6), 0.55, Color(0.03, 0.04, 0.08)],
	[4.5, Color(0.55, 0.65, 1.0), 0.3, Color(0.3, 0.36, 0.6), 0.55, Color(0.04, 0.05, 0.1)],
	[6.0, Color(1.0, 0.55, 0.4), 0.3, Color(0.55, 0.45, 0.55), 0.55, Color(0.35, 0.25, 0.3)],
	[7.5, Color(1.0, 0.78, 0.55), 0.8, Color(0.6, 0.55, 0.58), 0.5, Color(0.45, 0.42, 0.45)],
	[12.0, Color(1.0, 0.96, 0.88), 1.0, Color(0.6, 0.62, 0.7), 0.5, Color(0.5, 0.52, 0.55)],
	[16.5, Color(1.0, 0.85, 0.65), 0.9, Color(0.6, 0.56, 0.6), 0.5, Color(0.48, 0.45, 0.45)],
	[18.0, Color(1.0, 0.5, 0.3), 0.35, Color(0.55, 0.4, 0.45), 0.55, Color(0.32, 0.2, 0.22)],
	[19.5, Color(0.55, 0.65, 1.0), 0.3, Color(0.3, 0.36, 0.6), 0.55, Color(0.05, 0.05, 0.1)],
	[24.0, Color(0.55, 0.65, 1.0), 0.32, Color(0.3, 0.36, 0.6), 0.55, Color(0.03, 0.04, 0.08)],
]

var hour := 9.0
var day := 1
var time_scale := 1.0
var paused := false
## 0 = tam gündüz, 1 = tam gece
var night := 0.0

var sun: DirectionalLight3D
var env: Environment
var _last_hour := -1


func _process(delta: float) -> void:
	if not paused:
		hour += delta * time_scale * 24.0 / DAY_LENGTH
		if hour >= 24.0:
			hour -= 24.0
			day += 1
	apply()
	if int(hour) != _last_hour:
		_last_hour = int(hour)
		hour_changed.emit(_last_hour)


func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	apply()


func apply() -> void:
	if sun == null or env == null:
		return
	var a: Array = KEYS[0]
	var b: Array = KEYS[1]
	for i in KEYS.size() - 1:
		if hour >= KEYS[i][0] and hour <= KEYS[i + 1][0]:
			a = KEYS[i]
			b = KEYS[i + 1]
			break
	var t: float = 0.0 if b[0] == a[0] else (hour - a[0]) / (b[0] - a[0])
	t = smoothstep(0.0, 1.0, t)
	sun.light_color = (a[1] as Color).lerp(b[1], t)
	sun.light_energy = lerpf(a[2], b[2], t)
	env.ambient_light_color = (a[3] as Color).lerp(b[3], t)
	env.ambient_light_energy = lerpf(a[4], b[4], t)
	env.background_color = (a[5] as Color).lerp(b[5], t)

	# Gündüz güneş, gece ay: ikisi de gökyüzünde doğudan batıya yay çizer
	var is_day := hour >= 6.0 and hour < 18.0
	var arc := fposmod(hour - 6.0, 12.0) / 12.0
	var elevation := 18.0 + 52.0 * sin(PI * arc)
	sun.rotation_degrees = Vector3(-elevation, 90.0 - 180.0 * arc - 35.0, 0)
	sun.shadow_opacity = 1.0 if is_day else 0.6

	# Gecelik: 0 gündüz .. 1 gece (alacakaranlıkta yumuşak geçiş)
	var n := 0.0
	if hour < 5.0 or hour >= 19.5:
		n = 1.0
	elif hour < 7.5:
		n = 1.0 - smoothstep(5.0, 7.5, hour)
	elif hour >= 17.0:
		n = smoothstep(17.0, 19.5, hour)
	night = n
	MK.lamp().emission_energy_multiplier = lerpf(0.4, 3.2, n)
	WildChunk.get_mist_material().set_shader_parameter("night", n)
	for l in get_tree().get_nodes_in_group("lamp_lights"):
		var lamp := l as OmniLight3D
		lamp.light_energy = lamp.get_meta("base_energy", 1.0) * lerpf(0.0, 1.0, n)
		lamp.visible = n > 0.05
	for l in get_tree().get_nodes_in_group("hearth_lights"):
		var hl := l as OmniLight3D
		hl.set_meta("night_boost", lerpf(1.0, 2.2, n))


func clock_text() -> String:
	var m := int((hour - floorf(hour)) * 60.0)
	return "Gün %d · %02d:%02d" % [day, int(hour), m]

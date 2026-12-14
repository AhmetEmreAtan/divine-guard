extends RefCounted
## Açık dünyanın haritası: parça (chunk) ızgarası, el yapımı bölgelerin kaydı, yollar ve zemin rengi.
##
## Dünya CHUNK_SIZE metrelik kare parçalara bölünür. Bir parçanın el yapımı bir bölge sahnesi
## varsa (REGIONS) o sahne yüklenir; yoksa parça, bulunduğu biyomun "dolgu" kurallarıyla
## (wild_chunk.gd) süslenir. Yeni biyom eklemek = BIOMES'a bir giriş + istenirse REGIONS'a
## el yapımı sahneler. Bütün koordinatlar dünya metresi; -Z kuzey, +X doğu.

const CHUNK_SIZE := 64.0
## Şimdilik oynanabilir alan: merkez parçanın etrafında 3'er parça (yaklaşık 450 x 450 m).
const WORLD_CHUNK_RADIUS := 3
const WORLD_HALF := CHUNK_SIZE * (WORLD_CHUNK_RADIUS + 0.5)

## El yapımı bölge sahneleri: parça koordinatı -> sahne yolu.
const REGIONS := {
	Vector2i(0, 0): "res://world/regions/hearth_village.tscn",
}

## Biyomlar. Yalnızca Kül Ovası kurulu; diğerleri hikâyedeki sıraya göre yer tutucu (T: yönler tahmin).
const BIOMES := {
	"kul_ovasi": {"name": "Kül Ovası", "built": true, "ground": Color(0.34, 0.32, 0.29), "alt": Color(0.27, 0.25, 0.23)},
	"fisiltili_orman": {"name": "Fısıltılı Orman", "built": true, "dir": Vector2(1, 0), "ground": Color(0.2, 0.25, 0.21), "alt": Color(0.16, 0.2, 0.18)},
	"curuk_bataklik": {"name": "Çürük Bataklık", "built": true, "dir": Vector2(1, 1), "ground": Color(0.23, 0.22, 0.15), "alt": Color(0.17, 0.18, 0.12)},
	"kizil_corak": {"name": "Kızıl Çorak Topraklar", "built": false, "dir": Vector2(-1, 1)},
	"antik_kalintilar": {"name": "Antik Kalıntılar", "built": false, "dir": Vector2(-1, -1)},
}

## Zindan girişleri: açık dünyada kapı, içeri girince ayrı harita yüklenir (scripts/dungeon/).
## pos = kapının yeri, exit = yüzeye çıkınca durulan nokta. (T: ileride her biyomda 1-2 tane)
const DUNGEONS := [
	{"id": "unutulmus_mahzen", "name": "Unutulmuş Mahzen", "pos": Vector2(-11, -62), "exit": Vector2(-6.5, -62), "theme": "crypt"},
	{"id": "kovuk_agaci", "name": "Kovuk Ağacı", "pos": Vector2(126, -9), "exit": Vector2(130.5, -9), "theme": "hollow"},
	{"id": "batik_kule", "name": "Batık Çan Kulesi", "pos": Vector2(84, 152), "exit": Vector2(88.5, 152), "theme": "bell"},
]

## Köy merkezi (Ocak) ve köy sınırı.
const HEARTH_POS := Vector2(0, 0)
const VILLAGE_RADIUS := 27.0

## Yollar: köyün kapılarından dünyaya açılan patikalar (kırık çizgi). Diğer biyomlara uzanacaklar.
const ROADS := [
	# Kuzey: Kül Ovası'ndan eski mezarlığa (1. kristal parçası)
	[Vector2(0, -6), Vector2(0, -27), Vector2(-4, -55), Vector2(3, -90), Vector2(-2, -130), Vector2(0, -224)],
	# Doğu: Fısıltılı Orman'a giden uzun yol
	[Vector2(6, 0), Vector2(27, 0), Vector2(60, 5), Vector2(100, -4), Vector2(150, 6), Vector2(224, 0)],
	# Güney: terk edilmiş çiftliklere
	[Vector2(0, 6), Vector2(0, 27), Vector2(5, 50), Vector2(-3, 85), Vector2(2, 130)],
	# Güneydoğu: çiftlik yolundan ayrılıp Çürük Bataklık'a ve batık çan kulesine
	[Vector2(5, 50), Vector2(30, 82), Vector2(52, 112), Vector2(80, 148), Vector2(84, 152)],
]
const ROAD_HALF_WIDTH := 1.3


static func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK_SIZE + 0.5), floori(p.z / CHUNK_SIZE + 0.5))


static func chunk_center(c: Vector2i) -> Vector3:
	return Vector3(c.x * CHUNK_SIZE, 0, c.y * CHUNK_SIZE)


static func in_world(c: Vector2i) -> bool:
	return absi(c.x) <= WORLD_CHUNK_RADIUS and absi(c.y) <= WORLD_CHUNK_RADIUS


## Fısıltılı Orman doğuda başlar (x > FOREST_X). Diğer biyomlar kurulunca yöne göre eklenecek.
const FOREST_X := 96.0


## Çürük Bataklık güneydoğuda başlar (z > SWAMP_Z, x > SWAMP_X, ormanın güneyi).
const SWAMP_Z := 96.0
const SWAMP_X := 20.0


static func biome_at(p: Vector2) -> String:
	if absf(p.x) > WORLD_HALF + 40.0 or absf(p.y) > WORLD_HALF + 40.0:
		return "kul_ovasi"  # dünyanın dışı (zindanlar ORIGIN'de)
	if p.x > FOREST_X and absf(p.y) < p.x:
		return "fisiltili_orman"
	if p.y > SWAMP_Z and p.x > SWAMP_X:
		return "curuk_bataklik"
	return "kul_ovasi"


## 0 = Kül Ovası, 1 = bataklık (sınırda yumuşak geçiş).
static func swamp_weight(p: Vector2) -> float:
	if absf(p.x) > WORLD_HALF + 40.0 or absf(p.y) > WORLD_HALF + 40.0:
		return 0.0
	if p.x > 0.0 and absf(p.y) < p.x and p.x > FOREST_X - 10.0:
		return 0.0
	return smoothstep(SWAMP_Z - 10.0, SWAMP_Z + 8.0, p.y) * smoothstep(SWAMP_X - 10.0, SWAMP_X + 8.0, p.x)


static var _water_noise: FastNoiseLite


## Sığ su birikintisi mi? Oyuncuyu yavaşlatır, Boğulmuşlar buradan çıkar. Yollar ve zindan kapısı kuru.
static func is_water(p: Vector2) -> bool:
	if swamp_weight(p) < 0.6:
		return false
	if road_distance(p) < ROAD_HALF_WIDTH + 1.2:
		return false
	for d in DUNGEONS:
		if p.distance_to(d["pos"]) < 9.0:
			return false
	if _water_noise == null:
		_water_noise = FastNoiseLite.new()
		_water_noise.seed = 4242
		_water_noise.frequency = 0.055
		_water_noise.fractal_octaves = 2
	return _water_noise.get_noise_2d(p.x, p.y) > 0.06


## 0 = Kül Ovası, 1 = orman. Zemin renginin biyom sınırında yumuşak geçmesi için.
static func forest_weight(p: Vector2) -> float:
	if absf(p.y) >= p.x:
		return 0.0
	return smoothstep(FOREST_X - 10.0, FOREST_X + 8.0, p.x)


static func region_name_at(p: Vector3) -> String:
	if Vector2(p.x, p.z).distance_to(HEARTH_POS) < VILLAGE_RADIUS + 2.0:
		return "Ocak Köyü"
	return BIOMES[biome_at(Vector2(p.x, p.z))]["name"]


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func road_distance(p: Vector2) -> float:
	var best := INF
	for road in ROADS:
		for i in road.size() - 1:
			best = minf(best, _seg_dist(p, road[i], road[i + 1]))
	return best


## Ocak seviyesine göre sisin çekildiği yarıçap. Seviye 1: köyün hemen kenarı.
static func fog_clear_radius(level: int) -> float:
	return VILLAGE_RADIUS + 3.0 + (level - 1) * 32.0


static var _noise: FastNoiseLite


static func noise(p: Vector2) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 1307
		_noise.frequency = 0.045
		_noise.fractal_octaves = 3
	return _noise.get_noise_2d(p.x, p.y)


## Zeminin bir noktadaki rengi. Kül → (Ocak büyüdükçe) çimen, yollar, köy meydanı.
static func ground_color(p: Vector2, level: int) -> Color:
	var n := noise(p)
	var b: Dictionary = BIOMES["kul_ovasi"]
	var ash: Color = (b["ground"] as Color).lerp(b["alt"], clampf(n * 0.5 + 0.5, 0.0, 1.0))
	var fw := forest_weight(p)
	if fw > 0.0:
		var f: Dictionary = BIOMES["fisiltili_orman"]
		ash = ash.lerp((f["ground"] as Color).lerp(f["alt"], clampf(n * 0.5 + 0.5, 0.0, 1.0)), fw)
	var sw := swamp_weight(p)
	if sw > 0.0:
		var sb: Dictionary = BIOMES["curuk_bataklik"]
		ash = ash.lerp((sb["ground"] as Color).lerp(sb["alt"], clampf(n * 0.5 + 0.5, 0.0, 1.0)), sw)
		if is_water(p):
			return Color(0.1, 0.15, 0.13).lerp(Color(0.13, 0.17, 0.12), clampf(n * 0.5 + 0.5, 0.0, 1.0))
	# Kül arasında yer yer yanmış buğdayın kalıntısı: koyu kahve
	if n > 0.35:
		ash = ash.lerp(Color(0.24, 0.2, 0.16), 0.5)

	# Ocak'ın ışığı yeşili geri getirir: seviye arttıkça çimen alanı genişler
	var d := p.distance_to(HEARTH_POS)
	var green_r := 0.0 if level <= 1 else fog_clear_radius(level) * 0.8
	var grass := Color(0.27, 0.36, 0.19).lerp(Color(0.33, 0.41, 0.21), n * 0.5 + 0.5)
	var col := ash
	if green_r > 0.0:
		col = ash.lerp(grass, 1.0 - smoothstep(green_r * 0.7, green_r, d))
	# Köy içi zemin: seviye 1-2'de çiğnenmiş toprak, 3+ çimen
	if d < VILLAGE_RADIUS:
		var inner := Color(0.4, 0.35, 0.28).lerp(Color(0.35, 0.3, 0.24), n * 0.5 + 0.5) if level <= 2 else grass
		col = col.lerp(inner, 1.0 - smoothstep(VILLAGE_RADIUS - 4.0, VILLAGE_RADIUS, d))

	# Yollar
	var rd := road_distance(p)
	var road_col := Color(0.47, 0.39, 0.29)
	if level >= 5 and d < VILLAGE_RADIUS:
		road_col = Color(0.55, 0.53, 0.5)
	col = col.lerp(road_col, 1.0 - smoothstep(ROAD_HALF_WIDTH * 0.6, ROAD_HALF_WIDTH * 1.4, rd + n * 0.4))
	return col

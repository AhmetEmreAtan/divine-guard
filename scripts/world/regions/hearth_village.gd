extends Node3D
## Ocak Köyü: Alden'in köyü, dünyanın (0,0) parçasında el yapımı bölge.
## Merkezde yıkık tapınağın içindeki Ocak durur; Solgunluk sisine karşı son ışık.
## Yapı yerleri SABİT (tasarım kararı); her yapı Ocak seviyesine göre başka bir hâlde kurulur:
##   1 Kamp · 2 Kamp + ahır · 3 Ahşap köy · 4 Tapınak ve Pazar · 5 Taş kasaba · 6 Işık şehri
## Kapılar kuzey (mezarlık yolu), doğu (Fısıltılı Orman yolu) ve güneyde (çiftlikler) dünyaya açılır.

const MK := preload("res://scripts/world/mesh_kit.gd")
const VB := preload("res://scripts/world/village_buildings.gd")
const WM := preload("res://scripts/world/world_map.gd")
const WildChunk := preload("res://scripts/world/wild_chunk.gd")

const STAGES := {1: "Kamp", 2: "Kamp", 3: "Ahşap köy", 4: "Tapınak ve Pazar", 5: "Taş kasaba", 6: "Işık şehri"}

## Sabit yapı yerleri (dünya koordinatı, köy merkezi = Ocak). Kapılar Ocak'a bakar.
const PLOTS := [
	{"id": "demirhane", "name": "Mira'nın Demirhanesi", "pos": Vector2(-10, 8), "kind": "smithy"},
	{"id": "ahir", "name": "Bram'ın Ahırı", "pos": Vector2(15, 13), "kind": "barn"},
	{"id": "pazar", "name": "Fenn'in Pazarı", "pos": Vector2(11, -10), "kind": "market", "from": 4},
	{"id": "kule", "name": "Gözcü Kulesi", "pos": Vector2(7, -21), "kind": "tower", "from": 5},
	{"id": "sifahane", "name": "Şifahane", "pos": Vector2(-11, -10), "kind": "healer", "from": 5},
	{"id": "kuyu", "name": "", "pos": Vector2(4.5, 10.5), "kind": "well"},
	{"id": "ev_alden", "name": "Alden'in Evi", "pos": Vector2(-7, -17), "kind": "house", "v": 0},
	{"id": "ev_1", "name": "", "pos": Vector2(-18.5, -4.5), "kind": "house", "v": 1},
	{"id": "ev_2", "name": "", "pos": Vector2(-19, 7), "kind": "house", "v": 2},
	{"id": "ev_3", "name": "", "pos": Vector2(-6.5, 19), "kind": "house", "v": 3},
	{"id": "ev_4", "name": "", "pos": Vector2(7, 19.5), "kind": "house", "v": 4},
	{"id": "ev_5", "name": "", "pos": Vector2(19, -4.5), "kind": "house", "v": 5},
	{"id": "ev_6", "name": "", "pos": Vector2(17, -17), "kind": "house", "v": 6},
]
## Kül Gecesi'nden kalan yıkıntılar (yalnızca seviye 1-2).
const RUINS := [Vector2(-20, -14), Vector2(14, 5), Vector2(-14, 16.5), Vector2(22, 8), Vector2(-23, -1)]
## Köy içindeki ağaçlar: 1-2 kömürleşmiş, 3+ yeşil, 6 çiçek açmış.
const TREES := [Vector2(-21, 15), Vector2(-15, 22), Vector2(22, 16), Vector2(-23, -9), Vector2(13, -21), Vector2(-3, -22), Vector2(24, -9), Vector2(3.5, 23.5)]
## Kapı yönleri (derece, atan2(z, x)): kuzey -90, doğu 0, güney 90. Batı kapalı.
const GATES := [-90.0, 0.0, 90.0]

var level := 1
var tracked: Node3D

var _flame: Node3D
var _hearth_light: OmniLight3D
var _shards: Node3D
var _signs: Array[Label3D] = []
var _t := 0.0


func _ready() -> void:
	build()


func set_level(l: int) -> void:
	level = clampi(l, 1, 6)
	for c in get_children():
		c.queue_free()
	_signs.clear()
	build()


func build() -> void:
	_build_hearth()
	_build_temple()
	_build_plots()
	_build_walls()
	_build_lamps()
	_build_nature()
	_build_outskirts()
	MK.bake(self)


# ---------------------------------------------------------------- Ocak

func _build_hearth() -> void:
	var h := Node3D.new()
	h.name = "Ocak"
	add_child(h)
	var stone := MK.mat(VB.STONE)
	var dark := MK.mat(VB.STONE_DARK)
	var flame_y := 0.25
	if level <= 3:
		# Taş halka içinde sönmeye yüz tutmuş ateş
		for i in 10:
			var a := TAU * i / 10.0
			MK.add(h, MK.sphere(0.32, 5), dark, Vector3(cos(a) * 1.15, 0.2, sin(a) * 1.15), Vector3(0, i * 37, 0), Vector3(1.2, 0.8, 1))
		MK.add(h, MK.cyl(1.0, 1.0, 0.06, 10), MK.mat(Color(0.18, 0.16, 0.15)), Vector3(0, 0.03, 0))
		if level == 3:
			MK.add(h, MK.cyl(1.55, 1.65, 0.35, 12), stone, Vector3(0, 0.17, 0))
			MK.add(h, MK.cyl(1.25, 1.25, 0.37, 12), MK.mat(Color(0.18, 0.16, 0.15)), Vector3(0, 0.18, 0))
			flame_y = 0.35
		MK.solid_round(h, Vector3.ZERO, 1.5, 1.0)
	else:
		# Basamaklı kaide üstünde taş mangal (tapınak yeniden kuruldu)
		var top := MK.mat(VB.LIGHT_STONE if level >= 6 else VB.STONE)
		MK.add(h, MK.cyl(2.6, 2.8, 0.3, 12), dark, Vector3(0, 0.15, 0))
		MK.add(h, MK.cyl(2.0, 2.1, 0.3, 12), top, Vector3(0, 0.45, 0))
		var ped := 0.9 if level == 4 else 1.4
		MK.add(h, MK.cyl(0.45, 0.6, ped, 8), top, Vector3(0, 0.6 + ped / 2, 0))
		MK.add(h, MK.cyl(1.2, 0.55, 0.55, 10), MK.mat(VB.GOLD.darkened(0.2) if level >= 6 else VB.STONE_DARK, 0.5), Vector3(0, 0.6 + ped + 0.27, 0))
		flame_y = 0.6 + ped + 0.5
		MK.solid_round(h, Vector3.ZERO, 2.7, 1.0)

	# Alev: üç katmanlı koni, seviye arttıkça büyür
	_flame = Node3D.new()
	_flame.add_to_group("no_bake")
	_flame.position.y = flame_y
	_flame.scale = Vector3.ONE * (0.55 + 0.17 * level)
	h.add_child(_flame)
	MK.add(_flame, MK.cone(0.7, 1.6, 7), MK.glow(Color(1.0, 0.45, 0.12), 2.2), Vector3(0, 0.8, 0))
	MK.add(_flame, MK.cone(0.48, 1.25, 7), MK.glow(Color(1.0, 0.72, 0.25), 2.6), Vector3(0.05, 0.65, 0.05), Vector3(0, 30, 0))
	MK.add(_flame, MK.cone(0.25, 0.8, 6), MK.glow(Color(1.0, 0.95, 0.75), 3.0), Vector3(0, 0.45, 0))
	MK.add(_flame, MK.cyl(0.75, 0.75, 0.12, 8), MK.ember(), Vector3(0, 0.05, 0))

	_hearth_light = OmniLight3D.new()
	_hearth_light.light_color = Color(1.0, 0.7, 0.4)
	_hearth_light.omni_range = 10.0 + level * 3.0
	_hearth_light.omni_attenuation = 1.2
	_hearth_light.position.y = flame_y + 1.5
	_hearth_light.set_meta("base_energy", 1.4 + level * 0.25)
	_hearth_light.add_to_group("hearth_lights")
	h.add_child(_hearth_light)

	# Ocak'a yerleştirilmiş kristal parçaları (seviye = parça sayısı + 1), alevin etrafında döner
	_shards = Node3D.new()
	_shards.add_to_group("no_bake")
	_shards.position.y = flame_y + 1.1
	h.add_child(_shards)
	var shard_mat := MK.glow(Color(1.0, 0.86, 0.45), 2.5)
	for i in level - 1:
		var a := TAU * i / maxf(level - 1, 1)
		MK.add(_shards, MK.sphere(0.2, 4), shard_mat, Vector3(cos(a) * 1.2, sin(i * 1.7) * 0.15, sin(a) * 1.2), Vector3(0, 0, 0), Vector3(0.7, 1.6, 0.7))

	if level >= 6:
		# Işık sütunu: göğe yükselen ışık (Solgun Kale'yi gösteren an)
		MK.add(h, MK.cyl(0.9, 0.9, 80.0, 12), MK.clear_glow(Color(1.0, 0.9, 0.6), 0.28), Vector3(0, 40, 0))
		MK.add(h, MK.cyl(0.4, 0.4, 80.0, 8), MK.clear_glow(Color(1.0, 0.97, 0.85), 0.45), Vector3(0, 40, 0))
	if level >= 2:
		# Tobi'nin Ocak'ın kenarına bıraktığı sarı çiçek
		_flower(h, Vector3(1.65 if level <= 3 else 2.3, 0.0 if level <= 3 else 0.6, 0.9), Color(1.0, 0.85, 0.2))
	_sign(h, "Ocak", Vector3(0, flame_y + 3.2, 0))


func _flower(parent: Node3D, pos: Vector3, c: Color) -> void:
	MK.add(parent, MK.cyl(0.015, 0.02, 0.35, 4), MK.mat(Color(0.3, 0.5, 0.25)), pos + Vector3(0, 0.17, 0))
	MK.add(parent, MK.sphere(0.08, 5), MK.mat(c), pos + Vector3(0, 0.37, 0), Vector3.ZERO, Vector3(1, 0.5, 1))


# ---------------------------------------------------------------- Tapınak (Elara)

func _build_temple() -> void:
	var t := Node3D.new()
	t.name = "Tapinak"
	add_child(t)
	var r := 6.2
	var rebuilt := level >= 4
	var stone := MK.mat(VB.LIGHT_STONE if level >= 6 else VB.STONE)
	# Meydan taşları: 4+ döşenmiş meydan
	if rebuilt:
		MK.add(t, MK.cyl(7.4, 7.4, 0.05, 24), MK.mat(Color(0.6, 0.58, 0.54) if level < 6 else Color(0.82, 0.79, 0.72)), Vector3(0, 0.025, 0))
		MK.add(t, MK.cyl(4.0, 4.0, 0.07, 24), MK.mat(Color(0.5, 0.48, 0.45) if level < 6 else Color(0.75, 0.68, 0.55)), Vector3(0, 0.035, 0))
	else:
		MK.add(t, MK.cyl(7.0, 7.0, 0.04, 16), MK.mat(Color(0.4, 0.38, 0.35)), Vector3(0, 0.02, 0))
	# Sütunlar kapı yollarını boş bırakacak şekilde 22.5 + 45k derecede
	var broken_h := [1.6, 3.4, 0.7, 2.2, 1.1, 3.0, 0.5, 2.6]
	var tops: Array[Vector3] = []
	for i in 8:
		var a := deg_to_rad(22.5 + 45.0 * i)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var h: float = 3.6 if rebuilt else broken_h[i]
		MK.add(t, MK.box(Vector3(1.0, 0.3, 1.0)), MK.mat(VB.STONE_DARK), p + Vector3(0, 0.15, 0))
		MK.add(t, MK.cyl(0.36, 0.42, h, 8), stone, p + Vector3(0, 0.3 + h / 2, 0))
		if rebuilt:
			MK.add(t, MK.box(Vector3(0.95, 0.3, 0.95)), MK.mat(VB.GOLD) if level >= 6 else stone, p + Vector3(0, 0.3 + h + 0.15, 0))
			tops.append(p + Vector3(0, 0.3 + h + 0.4, 0))
		elif i % 3 == 0:
			# Devrilmiş sütun parçası
			var dir := Vector3(cos(a), 0, sin(a)).rotated(Vector3.UP, 1.2)
			MK.add(t, MK.cyl(0.36, 0.36, 1.8, 8), stone, p + Vector3(0, 0.36, 0) + dir * 1.4, Vector3(90, rad_to_deg(atan2(dir.x, dir.z)), 0))
		MK.solid_round(t, p, 0.5, 3.0)
	if rebuilt:
		# Sütunları birleştiren üst kirişler (kapı yönlerinin üstü de kemer olur)
		for i in 8:
			var a: Vector3 = tops[i]
			var b: Vector3 = tops[(i + 1) % 8]
			var mid := (a + b) / 2.0
			var beam := MK.add(t, MK.box(Vector3(0.6, 0.4, a.distance_to(b) + 0.6)), stone, mid)
			beam.look_at_from_position(mid, b, Vector3.UP)
		if level >= 6:
			var ring := TorusMesh.new()
			ring.inner_radius = r - 0.25
			ring.outer_radius = r + 0.25
			ring.rings = 32
			ring.ring_segments = 4
			MK.add(t, ring, MK.glow(VB.GOLD, 0.8), Vector3(0, 4.85, 0))
	_sign(t, "Elara'nın Tapınağı" if rebuilt else "Yıkık Tapınak", Vector3(2.4, 3.2 if not rebuilt else 5.2, 5.7))


# ---------------------------------------------------------------- Yapı yerleri

func _build_plots() -> void:
	for p in PLOTS:
		var pos := Vector3(p["pos"].x, 0, p["pos"].y)
		var node: Node3D
		match p["kind"]:
			"smithy": node = VB.smithy(level)
			"barn": node = VB.barn(level)
			"market": node = VB.market(level)
			"tower": node = VB.watchtower(level)
			"healer": node = VB.healer(level)
			"well": node = VB.well(level)
			"house": node = VB.house(level, p.get("v", 0))
		node.position = pos
		node.rotation_degrees.y = MK.face_center(pos)
		node.name = p["id"]
		add_child(node)
		var unlocked: bool = level >= p.get("from", 1)
		var label: String = p["name"]
		if label != "":
			if not unlocked:
				label += " (Ocak Sv %d)" % p["from"]
			elif p["kind"] == "barn" and level <= 1:
				label = "Yıkık Ahır"
			_sign(self, label, pos + Vector3(0, 4.0, 0))
	if level <= 2:
		for i in RUINS.size():
			var r := VB.ruin(i)
			r.position = Vector3(RUINS[i].x, 0, RUINS[i].y)
			r.rotation_degrees.y = i * 67.0
			add_child(r)


# ---------------------------------------------------------------- Çit / sur

func _is_gate(deg: float) -> bool:
	for g in GATES:
		if absf(wrapf(deg - g, -180.0, 180.0)) < 6.0:
			return true
	return false


func _build_walls() -> void:
	var w := Node3D.new()
	w.name = "Sur"
	add_child(w)
	var r := WM.VILLAGE_RADIUS
	var n := 40
	var chord := 2.0 * r * sin(PI / n) + 0.15
	for i in n:
		var deg := 360.0 * (i + 0.5) / n
		if _is_gate(deg):
			continue
		var a := deg_to_rad(deg)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var yaw := -deg  # segment teğet yönde uzanır
		if level <= 2:
			# Kamp: yalnızca yer yer sivri kazık barikatlar (seviye 2'de daha sık)
			if (level == 1 and i % 4 != 0) or (level == 2 and i % 2 != 0):
				continue
			_stake_barricade(w, p, yaw)
		elif level <= 4:
			_palisade(w, p, yaw, chord)
		else:
			_stone_wall(w, p, yaw, chord)
	# Kapılar
	for g in GATES:
		var a := deg_to_rad(g)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		_gate(w, p, -g)
	# Taş surun köşe kuleleri
	if level >= 5:
		for i in 4:
			var a := deg_to_rad(45.0 + 90.0 * i)
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			var stone := MK.mat(VB.LIGHT_STONE if level >= 6 else VB.STONE)
			MK.add(w, MK.cyl(1.6, 1.8, 4.4, 8), stone, p + Vector3(0, 2.2, 0))
			MK.add(w, MK.cone(2.0, 1.8, 8), MK.mat(VB.GOLD.darkened(0.1) if level >= 6 else VB.ROOF_RED.darkened(0.2)), p + Vector3(0, 5.3, 0))
			MK.solid_round(w, p, 1.8, 4.4)


func _stake_barricade(parent: Node3D, p: Vector3, yaw: float) -> void:
	var s := Node3D.new()
	s.position = p
	s.rotation_degrees.y = yaw
	parent.add_child(s)
	var wood := MK.mat(VB.WOOD_DARK)
	MK.add(s, MK.box(Vector3(0.18, 0.18, 3.0)), wood, Vector3(0, 0.5, 0))
	for z in [-1.2, -0.4, 0.4, 1.2]:
		MK.add(s, MK.cyl(0.0, 0.08, 1.6, 4), wood, Vector3(0, 0.6, z), Vector3(0, 0, 45))
		MK.add(s, MK.cyl(0.0, 0.08, 1.6, 4), wood, Vector3(0, 0.6, z), Vector3(0, 0, -45))
	MK.solid(s, Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 3.0))


func _palisade(parent: Node3D, p: Vector3, yaw: float, chord: float) -> void:
	var s := Node3D.new()
	s.position = p
	s.rotation_degrees.y = yaw
	parent.add_child(s)
	var logs := int(chord / 0.42)
	for k in logs:
		var z := -chord / 2.0 + (k + 0.5) * chord / logs
		var h := 2.4 + (k % 2) * 0.25
		var c := VB.WOOD.lerp(VB.WOOD_DARK, float(k % 3) / 3.0)
		MK.add(s, MK.cyl(0.2, 0.21, h, 6), MK.mat(c), Vector3(0, h / 2, z))
		MK.add(s, MK.cone(0.2, 0.4, 6), MK.mat(c), Vector3(0, h + 0.2, z))
	MK.add(s, MK.box(Vector3(0.12, 0.15, chord)), MK.mat(VB.WOOD_DARK), Vector3(-0.22, 1.6, 0))
	MK.solid(s, Vector3(0, 1.3, 0), Vector3(0.5, 2.6, chord))


func _stone_wall(parent: Node3D, p: Vector3, yaw: float, chord: float) -> void:
	var s := Node3D.new()
	s.position = p
	s.rotation_degrees.y = yaw
	parent.add_child(s)
	var stone := MK.mat(VB.LIGHT_STONE if level >= 6 else VB.STONE)
	MK.add(s, MK.box(Vector3(1.1, 2.8, chord)), stone, Vector3(0, 1.4, 0))
	MK.add(s, MK.box(Vector3(1.2, 0.2, chord)), MK.mat(VB.STONE_DARK), Vector3(0, 0.1, 0))
	# Mazgallar
	for k in 2:
		MK.add(s, MK.box(Vector3(1.1, 0.5, chord * 0.3)), stone, Vector3(0, 3.05, -chord * 0.25 + k * chord * 0.5))
	MK.solid(s, Vector3(0, 1.4, 0), Vector3(1.1, 2.8, chord))


func _gate(parent: Node3D, p: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation_degrees.y = yaw
	parent.add_child(g)
	if level <= 2:
		# Kamp girişi: iki meşale direği
		for z in [-2.2, 2.2]:
			MK.add(g, MK.cyl(0.07, 0.09, 2.0, 5), MK.mat(VB.WOOD_DARK), Vector3(0, 1.0, z))
			MK.add(g, MK.cone(0.16, 0.4, 5), MK.ember(), Vector3(0, 2.2, z))
		return
	var stone := level >= 5
	var mat := MK.mat((VB.LIGHT_STONE if level >= 6 else VB.STONE) if stone else VB.WOOD_DARK)
	var ph := 4.2 if stone else 3.4
	for z in [-2.3, 2.3]:
		MK.add(g, MK.box(Vector3(1.3 if stone else 0.5, ph, 1.0 if stone else 0.5)), mat, Vector3(0, ph / 2, z))
		MK.solid(g, Vector3(0, ph / 2, z), Vector3(1.3, ph, 1.0))
	if level >= 4:
		MK.add(g, MK.box(Vector3(1.0 if stone else 0.4, 0.6, 5.6)), mat, Vector3(0, ph + 0.1, 0))
		# Aurel'in güneşi kapı üstünde
		MK.add(g, MK.cyl(0.45, 0.45, 0.08, 10), MK.glow(VB.GOLD, 0.9), Vector3(-0.55 if stone else -0.25, ph + 0.1, 0), Vector3(0, 0, 90))


# ---------------------------------------------------------------- Fenerler

func _build_lamps() -> void:
	# Kapı fenerleri gerçek ışık verir (gece yanar). Diğerleri yalnızca parlar.
	var lit := [Vector2(-2.6, -24.5), Vector2(24.5, 2.6), Vector2(2.6, 24.5)]
	var deco := [Vector2(2.2, -9), Vector2(-2.2, 9), Vector2(9, -2.2), Vector2(-2.2, -15), Vector2(15, 2.2), Vector2(2.2, 16)]
	for p in lit:
		_lamp_post(Vector3(p.x, 0, p.y), true)
	if level >= 3:
		for p in deco:
			_lamp_post(Vector3(p.x, 0, p.y), false)


func _lamp_post(pos: Vector3, with_light: bool) -> void:
	var l := Node3D.new()
	l.position = pos
	add_child(l)
	if level <= 2:
		MK.add(l, MK.cyl(0.06, 0.08, 1.8, 5), MK.mat(VB.WOOD_DARK), Vector3(0, 0.9, 0))
		MK.add(l, MK.cone(0.15, 0.35, 5), MK.ember(), Vector3(0, 1.95, 0))
	else:
		var metal := MK.mat(Color(0.2, 0.2, 0.22), 0.5)
		MK.add(l, MK.cyl(0.07, 0.1, 2.6, 6), MK.mat(VB.WOOD_DARK) if level < 5 else metal, Vector3(0, 1.3, 0))
		MK.add(l, MK.box(Vector3(0.6, 0.06, 0.06)), metal, Vector3(0.25, 2.5, 0))
		MK.add(l, MK.box(Vector3(0.26, 0.34, 0.26)), MK.lamp(), Vector3(0.5, 2.25, 0))
		MK.add(l, MK.cone(0.22, 0.18, 4), metal, Vector3(0.5, 2.5, 0))
	if with_light:
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.75, 0.45)
		ol.omni_range = 7.0
		ol.position = Vector3(0.3, 2.3, 0)
		ol.set_meta("base_energy", 1.3)
		ol.add_to_group("lamp_lights")
		ol.visible = false
		l.add_child(ol)


# ---------------------------------------------------------------- Doğa

func _build_nature() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in TREES.size():
		var p := Vector3(TREES[i].x, 0, TREES[i].y)
		_village_tree(p, rng)
	if level >= 3:
		# Çiçek tarhları meydan çevresinde ve evlerin önünde
		var cols := [Color(1.0, 0.85, 0.2), Color(0.95, 0.45, 0.4), Color(0.85, 0.85, 1.0), Color(0.75, 0.5, 0.9)]
		for i in 18 + level * 6:
			var a := rng.randf() * TAU
			var d := rng.randf_range(7.8, 9.5) if i % 2 == 0 else rng.randf_range(10, 24)
			var p := Vector3(cos(a) * d, 0, sin(a) * d)
			if WM.road_distance(Vector2(p.x, p.z)) < 1.8:
				continue
			_flower(self, p, cols[i % cols.size()])
	if level >= 3:
		# Sebze bahçesi (ahşap köyden itibaren)
		var g := Node3D.new()
		g.position = Vector3(-20.5, 0, 16.5)
		g.rotation_degrees.y = 35
		add_child(g)
		MK.add(g, MK.box(Vector3(5, 0.12, 3.4)), MK.mat(Color(0.32, 0.24, 0.17)), Vector3(0, 0.06, 0))
		for row in 3:
			for k in 6:
				MK.add(g, MK.sphere(0.22, 5), MK.mat(Color(0.35, 0.58, 0.28).lerp(Color(0.5, 0.65, 0.3), rng.randf())), Vector3(-2.0 + k * 0.8, 0.2, -1.1 + row * 1.1))


func _village_tree(p: Vector3, rng: RandomNumberGenerator) -> void:
	var t := Node3D.new()
	t.position = p
	t.rotation.y = rng.randf() * TAU
	add_child(t)
	var h := rng.randf_range(2.6, 3.6)
	if level <= 2:
		var bark := MK.mat(Color(0.13, 0.11, 0.1))
		MK.add(t, MK.cyl(0.14, 0.26, h, 6), bark, Vector3(0, h / 2, 0), Vector3(0, 0, rng.randf_range(-6, 6)))
		for b in 3:
			var br := Node3D.new()
			br.position = Vector3(0, h * (0.55 + b * 0.12), 0)
			br.rotation_degrees = Vector3(0, b * 120.0 + rng.randf() * 40.0, 50)
			t.add_child(br)
			MK.add(br, MK.cyl(0.04, 0.08, 1.2, 5), bark, Vector3(0, 0.6, 0))
	else:
		MK.add(t, MK.cyl(0.16, 0.26, h, 6), MK.mat(Color(0.38, 0.27, 0.18)), Vector3(0, h / 2, 0))
		var leaf := Color(0.32, 0.5, 0.24).lerp(Color(0.45, 0.6, 0.28), rng.randf())
		if level >= 6:
			leaf = Color(0.96, 0.82, 0.86).lerp(Color(1.0, 0.92, 0.7), rng.randf())
		MK.add(t, MK.sphere(1.5, 6), MK.mat(leaf), Vector3(0, h + 0.6, 0), Vector3.ZERO, Vector3(1, 0.85, 1))
		MK.add(t, MK.sphere(1.0, 6), MK.mat(leaf.darkened(0.08)), Vector3(0.8, h, 0.4))
	MK.solid_round(self, p, 0.4, 2.0)


## Surun dışı ama köy parçasının içi: yanmış tarla kalıntıları, kayalar, sis.
func _build_outskirts() -> void:
	var rng := WildChunk.rng_for(Vector2i(0, 0))
	for i in 14:
		var a := rng.randf() * TAU
		var d := rng.randf_range(WM.VILLAGE_RADIUS + 2.5, 31.0)
		var p := Vector2(cos(a) * d, sin(a) * d)
		if absf(p.x) > 31 or absf(p.y) > 31 or WM.road_distance(p) < 2.5:
			continue
		if i % 2 == 0:
			var s := rng.randf_range(0.5, 1.1)
			MK.add(self, MK.sphere(1.0, 5), MK.mat(Color(0.38, 0.37, 0.35)), Vector3(p.x, s * 0.3, p.y), Vector3(0, rng.randf() * 360, 0), Vector3(s * 1.3, s * 0.6, s))
		else:
			var green := level >= 2
			var t := Node3D.new()
			t.position = Vector3(p.x, 0, p.y)
			add_child(t)
			var h := rng.randf_range(2.2, 3.2)
			MK.add(t, MK.cyl(0.12, 0.22, h, 6), MK.mat(Color(0.36, 0.27, 0.2) if green else Color(0.15, 0.13, 0.12)), Vector3(0, h / 2, 0))
			if green:
				MK.add(t, MK.sphere(1.2, 6), MK.mat(Color(0.33, 0.47, 0.23)), Vector3(0, h + 0.4, 0))
			MK.solid_round(self, t.position, 0.35, 2.0)
	WildChunk.add_mist(self, rng, Vector2i(0, 0), level)


# ---------------------------------------------------------------- Tabelalar

func _sign(parent: Node3D, text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.pixel_size = 0.008
	l.font_size = 56
	l.outline_size = 14
	l.modulate = Color(1.0, 0.93, 0.75)
	l.outline_modulate = Color(0.1, 0.07, 0.05, 0.9)
	l.render_priority = 10
	l.visible = false
	parent.add_child(l)
	_signs.append(l)


## true: bütün tabelalar görünür (önizleme / harita görünümü için).
var show_all_signs := false


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_flame):
		var f := 1.0 + sin(_t * 9.0) * 0.06 + sin(_t * 23.0) * 0.04
		_flame.scale.y = (0.55 + 0.17 * level) * f
		_flame.rotation.y += delta * 0.8
	if is_instance_valid(_hearth_light):
		var boost: float = _hearth_light.get_meta("night_boost", 1.0)
		_hearth_light.light_energy = _hearth_light.get_meta("base_energy", 1.5) * boost * (0.92 + 0.08 * sin(_t * 13.0))
	if is_instance_valid(_shards):
		_shards.rotation.y += delta * 0.6
		_shards.position.y += sin(_t * 2.0) * 0.002
	var tp := tracked.global_position if is_instance_valid(tracked) else Vector3(INF, 0, INF)
	for s in _signs:
		if not is_instance_valid(s):
			continue
		var sp := s.global_position
		s.visible = show_all_signs or Vector2(sp.x - tp.x, sp.z - tp.z).length() < 7.5

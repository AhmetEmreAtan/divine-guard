extends RefCounted
## Köy yapılarının modelleri. Her yapı Ocak seviyesine (1-6) göre başka bir hâlde kurulur:
## 1-2 Kamp (çadırlar, yıkıntılar) · 3 Ahşap köy · 4 Tapınak ve Pazar · 5 Taş kasaba · 6 Işık şehri.
## Her fonksiyon kapısı -Z yönüne bakan bir Node3D döndürür; çarpışmaları kendi içinde kurar.

const MK := preload("res://scripts/world/mesh_kit.gd")

const WOOD := Color(0.45, 0.31, 0.2)
const WOOD_DARK := Color(0.3, 0.21, 0.14)
const CHAR := Color(0.12, 0.1, 0.09)
const STONE := Color(0.55, 0.53, 0.5)
const STONE_DARK := Color(0.42, 0.4, 0.38)
const LIGHT_STONE := Color(0.86, 0.83, 0.76)
const THATCH := Color(0.7, 0.58, 0.34)
const ROOF_RED := Color(0.62, 0.28, 0.2)
const GOLD := Color(0.95, 0.75, 0.3)
const CANVAS := [Color(0.8, 0.72, 0.58), Color(0.68, 0.6, 0.5), Color(0.72, 0.52, 0.4), Color(0.6, 0.62, 0.55)]


static func _node(name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	return n


static func _window(p: Node3D, pos: Vector3, rot_y := 0.0) -> void:
	MK.add(p, MK.box(Vector3(0.6, 0.55, 0.06)), MK.lamp(), pos, Vector3(0, rot_y, 0))
	MK.add(p, MK.box(Vector3(0.72, 0.08, 0.1)), MK.mat(WOOD_DARK), pos + Vector3(0, -0.32, 0).rotated(Vector3.UP, deg_to_rad(rot_y)), Vector3(0, rot_y, 0))


# ---------------------------------------------------------------- Evler

## Hayatta kalanların evi. variant küçük renk/biçim farkları için.
static func house(level: int, variant: int) -> Node3D:
	if level <= 2:
		return tent(variant)
	if level <= 4:
		return wood_hut(level, variant)
	return stone_house(level, variant)


static func tent(variant: int) -> Node3D:
	var t := _node("Tent")
	var canvas: Color = CANVAS[variant % CANVAS.size()]
	MK.add(t, MK.prism(Vector3(2.8, 2.0, 3.2)), MK.mat(canvas), Vector3(0, 1.0, 0))
	# Yamalar ve giriş
	MK.add(t, MK.box(Vector3(0.7, 0.6, 0.05)), MK.mat(canvas.darkened(0.25)), Vector3(0.55, 0.9, 0.6), Vector3(0, 0, -35))
	MK.add(t, MK.prism(Vector3(1.0, 1.3, 0.06)), MK.mat(Color(0.18, 0.14, 0.12)), Vector3(0, 0.65, -1.62))
	for x in [-1.0, 1.0]:
		MK.add(t, MK.cyl(0.04, 0.04, 2.3, 4), MK.mat(WOOD_DARK), Vector3(0, 1.1, x * 1.62))
	# Gergi ipleri ve kazıklar
	for s in [-1.0, 1.0]:
		MK.add(t, MK.box(Vector3(0.03, 0.03, 1.4)), MK.mat(Color(0.6, 0.55, 0.45)), Vector3(s * 1.7, 0.9, -1.0), Vector3(0, s * -50, s * 0) + Vector3(-40, 0, 0))
	# Önünde küçük eşya: sandık ya da çuval
	if variant % 2 == 0:
		MK.add(t, MK.box(Vector3(0.6, 0.45, 0.45)), MK.mat(WOOD), Vector3(1.6, 0.23, -1.2), Vector3(0, 20, 0))
	else:
		MK.add(t, MK.sphere(0.32, 6), MK.mat(Color(0.65, 0.55, 0.4)), Vector3(-1.6, 0.3, -1.0), Vector3.ZERO, Vector3(1, 1.2, 1))
	MK.solid(t, Vector3(0, 1, 0), Vector3(2.6, 2, 3.1))
	return t


static func wood_hut(level: int, variant: int) -> Node3D:
	var h := _node("WoodHut")
	var wood := MK.mat(WOOD.lerp(WOOD_DARK, 0.3 * (variant % 3)))
	MK.add(h, MK.box(Vector3(4.2, 0.25, 4.2)), MK.mat(STONE_DARK), Vector3(0, 0.12, 0))
	MK.add(h, MK.box(Vector3(4.0, 2.2, 4.0)), wood, Vector3(0, 1.35, 0))
	# Kütük çizgileri
	for y in [0.7, 1.3, 1.9]:
		MK.add(h, MK.box(Vector3(4.06, 0.06, 4.06)), MK.mat(WOOD_DARK), Vector3(0, y, 0))
	for c in [Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)]:
		MK.add(h, MK.box(Vector3(0.28, 2.4, 0.28)), MK.mat(WOOD_DARK), Vector3(c.x, 1.3, c.y))
	MK.add(h, MK.prism(Vector3(5.0, 1.7, 4.8)), MK.mat(THATCH.darkened(0.08 * (variant % 2))), Vector3(0, 3.3, 0), Vector3(0, 90 * (variant % 2), 0))
	MK.add(h, MK.box(Vector3(0.9, 1.6, 0.08)), MK.mat(WOOD_DARK), Vector3(0, 1.05, -2.02))
	_window(h, Vector3(1.3, 1.5, -2.03))
	_window(h, Vector3(-2.03, 1.5, 0.6), 90)
	if level >= 4:
		# Çiçek kasası, kapı feneri ve baca
		MK.add(h, MK.box(Vector3(0.9, 0.25, 0.3)), MK.mat(WOOD_DARK), Vector3(1.3, 1.05, -2.15))
		for i in 3:
			MK.add(h, MK.sphere(0.12, 5), MK.mat([Color(0.95, 0.8, 0.25), Color(0.9, 0.4, 0.35), Color(0.85, 0.85, 0.9)][i]), Vector3(1.0 + i * 0.3, 1.25, -2.15))
		MK.add(h, MK.box(Vector3(0.5, 1.4, 0.5)), MK.mat(STONE_DARK), Vector3(1.2, 3.8, 1.0))
		MK.add(h, MK.box(Vector3(0.2, 0.25, 0.2)), MK.lamp(), Vector3(-0.75, 1.9, -2.12))
	MK.solid(h, Vector3(0, 1.2, 0), Vector3(4.2, 2.4, 4.2))
	return h


static func stone_house(level: int, variant: int) -> Node3D:
	var h := _node("StoneHouse")
	var city := level >= 6
	var wall := MK.mat(LIGHT_STONE if city else STONE.lerp(STONE_DARK, 0.3 * (variant % 2)))
	var roof := MK.mat(GOLD.darkened(0.1) if city else (ROOF_RED if variant % 2 == 0 else Color(0.35, 0.38, 0.5)), 0.6 if city else 0.9)
	MK.add(h, MK.box(Vector3(4.8, 0.3, 4.8)), MK.mat(STONE_DARK), Vector3(0, 0.15, 0))
	MK.add(h, MK.box(Vector3(4.6, 2.7, 4.6)), wall, Vector3(0, 1.6, 0))
	# Ahşap kirişler (yarım ahşap görünüm)
	for c in [Vector2(-2.3, -2.3), Vector2(2.3, -2.3), Vector2(2.3, 2.3), Vector2(-2.3, 2.3)]:
		MK.add(h, MK.box(Vector3(0.3, 2.8, 0.3)), MK.mat(WOOD_DARK), Vector3(c.x, 1.55, c.y))
	MK.add(h, MK.box(Vector3(4.7, 0.2, 4.7)), MK.mat(WOOD_DARK), Vector3(0, 2.95, 0))
	MK.add(h, MK.prism(Vector3(5.6, 2.0, 5.4)), roof, Vector3(0, 4.05, 0), Vector3(0, 90 * (variant % 2), 0))
	MK.add(h, MK.box(Vector3(0.6, 1.8, 0.6)), wall, Vector3(-1.3, 4.6, 1.2))
	MK.add(h, MK.box(Vector3(1.0, 1.8, 0.1)), MK.mat(WOOD_DARK), Vector3(0, 1.2, -2.32))
	MK.add(h, MK.box(Vector3(1.4, 0.15, 0.6)), MK.mat(STONE_DARK), Vector3(0, 0.38, -2.6))
	_window(h, Vector3(1.4, 1.7, -2.33))
	_window(h, Vector3(-1.4, 1.7, -2.33))
	_window(h, Vector3(2.33, 1.7, 0.5), 90)
	MK.add(h, MK.box(Vector3(0.22, 0.28, 0.22)), MK.lamp(), Vector3(0.75, 2.2, -2.45))
	if city:
		# Işık şehri: kapı üstünde altın Aurel işareti
		MK.add(h, MK.cyl(0.25, 0.25, 0.06, 8), MK.glow(GOLD, 1.2), Vector3(0, 2.5, -2.34), Vector3(90, 0, 0))
	MK.solid(h, Vector3(0, 1.4, 0), Vector3(4.8, 2.8, 4.8))
	return h


# ---------------------------------------------------------------- Mira'nın demirhanesi

static func smithy(level: int) -> Node3D:
	var s := _node("Smithy")
	var forge_pos := Vector3(1.4, 0, 0.6)
	if level <= 2:
		# Kamp: Mira'nın çadırı + enkazdan sürüklenen babasının örsü + taştan ocakçık
		var t := tent(2)
		t.position = Vector3(-1.2, 0, 0.8)
		s.add_child(t)
		forge_pos = Vector3(1.6, 0, -0.4)
		for i in 6:
			var a := TAU * i / 6.0
			MK.add(s, MK.sphere(0.28, 5), MK.mat(STONE_DARK), forge_pos + Vector3(cos(a) * 0.6, 0.18, sin(a) * 0.6))
		MK.add(s, MK.cyl(0.4, 0.45, 0.15, 6), MK.ember(), forge_pos + Vector3(0, 0.12, 0))
	elif level <= 4:
		# Ahşap köy: dört direkli açık atölye, taş ocak ve baca
		var wood := MK.mat(WOOD)
		for c in [Vector2(-2.2, -1.8), Vector2(2.2, -1.8), Vector2(2.2, 1.8), Vector2(-2.2, 1.8)]:
			MK.add(s, MK.box(Vector3(0.25, 2.6, 0.25)), wood, Vector3(c.x, 1.3, c.y))
		MK.add(s, MK.box(Vector3(5.2, 0.15, 4.4)), MK.mat(THATCH.darkened(0.15)), Vector3(0, 2.75, 0), Vector3(8, 0, 0))
		MK.add(s, MK.box(Vector3(4.4, 1.4, 0.15)), MK.mat(WOOD_DARK), Vector3(0, 0.7, 1.8))
		MK.add(s, MK.box(Vector3(1.4, 0.9, 1.2)), MK.mat(STONE_DARK), forge_pos + Vector3(0, 0.45, 0))
		MK.add(s, MK.box(Vector3(0.9, 0.1, 0.7)), MK.ember(), forge_pos + Vector3(0, 0.92, 0))
		MK.add(s, MK.box(Vector3(0.6, 3.4, 0.6)), MK.mat(STONE_DARK), forge_pos + Vector3(0, 2.0, 0.4))
		MK.solid(s, Vector3(0, 0.7, 1.8), Vector3(4.4, 1.4, 0.3))
	else:
		# Taş kasaba: kapalı taş demirhane, büyük baca
		var b := stone_house(level, 1)
		b.position = Vector3(-0.4, 0, 1.4)
		b.scale = Vector3(0.9, 0.9, 0.9)
		s.add_child(b)
		forge_pos = Vector3(2.6, 0, -1.2)
		MK.add(s, MK.box(Vector3(1.4, 0.9, 1.2)), MK.mat(STONE_DARK), forge_pos + Vector3(0, 0.45, 0))
		MK.add(s, MK.box(Vector3(0.9, 0.1, 0.7)), MK.ember(), forge_pos + Vector3(0, 0.92, 0))
		MK.add(s, MK.box(Vector3(0.7, 4.6, 0.7)), MK.mat(STONE), Vector3(1.6, 2.3, 2.4))
		MK.solid(s, Vector3(1.6, 1.2, 2.4), Vector3(0.7, 2.4, 0.7))
	MK.solid(s, forge_pos + Vector3(0, 0.5, 0), Vector3(1.4, 1.0, 1.2))
	# Örs (Mira'nın babasından)
	var anvil_pos := forge_pos + Vector3(-1.5, 0, -0.9)
	MK.add(s, MK.box(Vector3(0.4, 0.5, 0.4)), MK.mat(WOOD_DARK), anvil_pos + Vector3(0, 0.25, 0))
	MK.add(s, MK.box(Vector3(0.8, 0.25, 0.35)), MK.mat(Color(0.25, 0.26, 0.28), 0.4), anvil_pos + Vector3(0, 0.62, 0))
	MK.add(s, MK.cone(0.17, 0.35, 4), MK.mat(Color(0.25, 0.26, 0.28), 0.4), anvil_pos + Vector3(0.55, 0.62, 0), Vector3(0, 0, 90))
	MK.solid(s, anvil_pos + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.5))
	# Kızgın ocağın ışığı
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.2)
	l.light_energy = 0.8
	l.omni_range = 4.0
	l.position = forge_pos + Vector3(0, 1.2, 0)
	s.add_child(l)
	return s


# ---------------------------------------------------------------- Bram'ın ahırı

static func barn(level: int) -> Node3D:
	var b := _node("Barn")
	if level <= 1:
		# Tobi'nin saklandığı yarı yıkık ahır: kömürleşmiş çatı iskeleti
		var ch := MK.mat(CHAR)
		MK.add(b, MK.box(Vector3(6.4, 0.25, 5.0)), MK.mat(STONE_DARK), Vector3(0, 0.12, 0))
		MK.add(b, MK.box(Vector3(6.0, 2.0, 0.3)), MK.mat(WOOD_DARK.darkened(0.4)), Vector3(0, 1.0, 2.3))
		MK.add(b, MK.box(Vector3(0.3, 1.4, 4.0)), MK.mat(WOOD_DARK.darkened(0.4)), Vector3(-3.0, 0.7, 0.3))
		for i in 4:
			var z := -2.0 + i * 1.4
			MK.add(b, MK.box(Vector3(0.2, 2.8, 0.2)), ch, Vector3(-3.0, 1.4, z), Vector3(0, 0, -10 if i == 2 else 0))
			MK.add(b, MK.box(Vector3(0.2, 2.6, 0.2)), ch, Vector3(3.0, 1.3, z))
		MK.add(b, MK.box(Vector3(0.18, 0.18, 4.8)), ch, Vector3(-1.4, 3.0, 0), Vector3(0, 0, 32))
		MK.add(b, MK.box(Vector3(0.18, 0.18, 3.0)), ch, Vector3(1.6, 2.0, 0.8), Vector3(30, 0, -28))
		# Saman yığını (Tobi'nin saklandığı yer)
		MK.add(b, MK.sphere(0.9, 6), MK.mat(THATCH.darkened(0.2)), Vector3(1.2, 0.4, 1.2), Vector3.ZERO, Vector3(1.3, 0.55, 1.0))
		MK.solid(b, Vector3(0, 1.0, 2.3), Vector3(6, 2, 0.3))
		MK.solid(b, Vector3(-3.0, 0.7, 0.3), Vector3(0.3, 1.4, 4.0))
		return b
	var stone_base := level >= 5
	var wall := MK.mat(Color(0.55, 0.27, 0.2) if not stone_base else STONE)
	MK.add(b, MK.box(Vector3(6.4, 0.25, 5.0)), MK.mat(STONE_DARK), Vector3(0, 0.12, 0))
	MK.add(b, MK.box(Vector3(6.0, 2.8, 4.6)), wall, Vector3(0, 1.65, 0))
	if stone_base:
		MK.add(b, MK.box(Vector3(6.1, 1.3, 4.7)), MK.mat(Color(0.55, 0.27, 0.2)), Vector3(0, 2.4, 0))
	MK.add(b, MK.prism(Vector3(6.8, 2.2, 5.2)), MK.mat(Color(0.35, 0.25, 0.2) if level < 6 else GOLD.darkened(0.1)), Vector3(0, 4.15, 0), Vector3(0, 90, 0))
	# Büyük çapraz kirişli kapı
	MK.add(b, MK.box(Vector3(2.2, 2.2, 0.1)), MK.mat(WOOD_DARK), Vector3(0, 1.35, -2.32))
	MK.add(b, MK.box(Vector3(0.15, 3.0, 0.05)), MK.mat(Color(0.85, 0.8, 0.7)), Vector3(0, 1.35, -2.4), Vector3(0, 0, 45))
	MK.add(b, MK.box(Vector3(0.15, 3.0, 0.05)), MK.mat(Color(0.85, 0.8, 0.7)), Vector3(0, 1.35, -2.4), Vector3(0, 0, -45))
	MK.add(b, MK.prism(Vector3(1.2, 0.9, 0.1)), MK.lamp(), Vector3(0, 3.5, -2.33))
	MK.solid(b, Vector3(0, 1.5, 0), Vector3(6.2, 3, 4.8))
	# Ağıl: önünde çitli alan ve Kül Kısrak
	var wood := MK.mat(WOOD)
	for side in [-1.0, 1.0]:
		MK.add(b, MK.box(Vector3(0.08, 0.1, 3.4)), wood, Vector3(side * 3.0, 0.8, -4.0))
		MK.add(b, MK.box(Vector3(0.08, 0.1, 3.4)), wood, Vector3(side * 3.0, 0.45, -4.0))
		for z in [-2.4, -4.0, -5.6]:
			MK.add(b, MK.box(Vector3(0.14, 1.0, 0.14)), MK.mat(WOOD_DARK), Vector3(side * 3.0, 0.5, z))
		MK.solid(b, Vector3(side * 3.0, 0.5, -4.0), Vector3(0.2, 1.0, 3.4))
	MK.add(b, MK.box(Vector3(2.0, 0.1, 0.08)), wood, Vector3(-2.0, 0.8, -5.7))
	MK.add(b, MK.box(Vector3(2.0, 0.1, 0.08)), wood, Vector3(2.0, 0.8, -5.7))
	MK.add(b, MK.box(Vector3(0.9, 0.4, 0.5)), MK.mat(WOOD_DARK), Vector3(2.2, 0.2, -3.0))
	var mare := ash_mare()
	mare.position = Vector3(-1.0, 0, -4.0)
	mare.rotation_degrees.y = 70
	b.add_child(mare)
	return b


## Kül Kısrak: kül rengi, gözleri berraklaşmış bir at (basit low-poly).
static func ash_mare() -> Node3D:
	var m := _node("AshMare")
	var coat := MK.mat(Color(0.62, 0.6, 0.58))
	var mane := MK.mat(Color(0.25, 0.24, 0.26))
	MK.add(m, MK.box(Vector3(0.55, 0.6, 1.5)), coat, Vector3(0, 1.15, 0))
	for p in [Vector2(-0.18, -0.55), Vector2(0.18, -0.55), Vector2(-0.18, 0.55), Vector2(0.18, 0.55)]:
		MK.add(m, MK.box(Vector3(0.14, 0.9, 0.14)), coat, Vector3(p.x, 0.45, p.y))
		MK.add(m, MK.box(Vector3(0.16, 0.1, 0.18)), mane, Vector3(p.x, 0.05, p.y))
	MK.add(m, MK.box(Vector3(0.32, 0.75, 0.35)), coat, Vector3(0, 1.6, -0.75), Vector3(-35, 0, 0))
	MK.add(m, MK.box(Vector3(0.28, 0.3, 0.6)), coat, Vector3(0, 1.95, -1.05), Vector3(15, 0, 0))
	MK.add(m, MK.box(Vector3(0.08, 0.55, 0.5)), mane, Vector3(0, 1.75, -0.65), Vector3(-35, 0, 0))
	MK.add(m, MK.box(Vector3(0.1, 0.6, 0.12)), mane, Vector3(0, 1.0, 0.8), Vector3(20, 0, 0))
	for x in [-0.15, 0.15]:
		MK.add(m, MK.box(Vector3(0.04, 0.05, 0.05)), MK.glow(Color(0.7, 0.85, 1.0), 1.5), Vector3(x, 2.0, -1.2))
	return m


# ---------------------------------------------------------------- Fenn'in pazarı

static func market(level: int) -> Node3D:
	var m := _node("Market")
	if level <= 3:
		# Henüz pazar yok: yanmış bir araba ve dağınık sandıklar
		var ch := MK.mat(CHAR)
		MK.add(m, MK.box(Vector3(1.6, 0.5, 2.8)), MK.mat(WOOD_DARK.darkened(0.5)), Vector3(0, 0.55, 0), Vector3(0, 25, 8))
		MK.add(m, MK.cyl(0.55, 0.55, 0.1, 8), ch, Vector3(0.9, 0.5, 0.4), Vector3(0, 25, 90))
		MK.add(m, MK.cyl(0.55, 0.55, 0.1, 8), ch, Vector3(-0.6, 0.12, -1.6), Vector3(90, 0, 0))
		MK.add(m, MK.box(Vector3(0.6, 0.5, 0.6)), MK.mat(WOOD), Vector3(-1.8, 0.25, 1.2), Vector3(0, 30, 0))
		MK.add(m, MK.box(Vector3(0.5, 0.4, 0.5)), MK.mat(WOOD_DARK), Vector3(2.0, 0.2, -1.4), Vector3(15, 60, 0))
		MK.solid(m, Vector3(0, 0.5, 0), Vector3(1.8, 1, 2.8), 25)
		return m
	var awn := [Color(0.75, 0.3, 0.25), Color(0.25, 0.45, 0.65), Color(0.85, 0.7, 0.3)]
	if level >= 6:
		awn = [Color(0.95, 0.85, 0.55), Color(0.9, 0.75, 0.35), Color(0.98, 0.92, 0.75)]
	var goods := [Color(0.85, 0.3, 0.2), Color(0.95, 0.75, 0.25), Color(0.4, 0.6, 0.3), Color(0.6, 0.4, 0.7)]
	for i in 3:
		var st := Node3D.new()
		st.position = Vector3((i - 1) * 3.4, 0, (0.0 if i == 1 else 0.8))
		st.rotation_degrees.y = (i - 1) * -15.0
		m.add_child(st)
		MK.add(st, MK.box(Vector3(2.4, 0.9, 1.1)), MK.mat(WOOD), Vector3(0, 0.45, 0))
		for c in [Vector2(-1.15, -0.5), Vector2(1.15, -0.5), Vector2(-1.15, 0.5), Vector2(1.15, 0.5)]:
			MK.add(st, MK.box(Vector3(0.12, 2.3, 0.12)), MK.mat(WOOD_DARK), Vector3(c.x, 1.15, c.y))
		MK.add(st, MK.box(Vector3(2.7, 0.08, 1.6)), MK.mat(awn[i]), Vector3(0, 2.35, -0.15), Vector3(-12, 0, 0))
		for g in 4:
			MK.add(st, MK.sphere(0.16, 5), MK.mat(goods[(g + i) % 4]), Vector3(-0.8 + g * 0.5, 1.02, -0.15))
		MK.solid(st, Vector3(0, 0.5, 0), Vector3(2.4, 1, 1.1))
	# Fıçılar ve sandıklar, Fenn'in harita panosu
	MK.add(m, MK.cyl(0.35, 0.3, 0.8, 8), MK.mat(WOOD_DARK), Vector3(-5.4, 0.4, 1.6))
	MK.add(m, MK.cyl(0.35, 0.3, 0.8, 8), MK.mat(WOOD_DARK), Vector3(-5.0, 0.4, 2.3))
	MK.add(m, MK.box(Vector3(0.7, 0.6, 0.7)), MK.mat(WOOD), Vector3(5.3, 0.3, 2.0), Vector3(0, 20, 0))
	MK.add(m, MK.box(Vector3(0.12, 2.0, 0.12)), MK.mat(WOOD_DARK), Vector3(-0.8, 1.0, 2.6))
	MK.add(m, MK.box(Vector3(0.12, 2.0, 0.12)), MK.mat(WOOD_DARK), Vector3(0.8, 1.0, 2.6))
	MK.add(m, MK.box(Vector3(1.8, 1.1, 0.06)), MK.mat(Color(0.85, 0.78, 0.6)), Vector3(0, 1.4, 2.6))
	return m


# ---------------------------------------------------------------- Gözcü kulesi (Fenn) ve Şifahane

static func watchtower(level: int) -> Node3D:
	var t := _node("Watchtower")
	if level <= 4:
		# Yıkık kule temeli: taş yığını
		for i in 9:
			var a := TAU * i / 9.0
			MK.add(t, MK.box(Vector3(0.8, 0.5, 0.6)), MK.mat(STONE_DARK), Vector3(cos(a) * 1.6, 0.25 + (i % 3) * 0.3, sin(a) * 1.6), Vector3(0, rad_to_deg(-a), (i % 2) * 15))
		MK.solid_round(t, Vector3.ZERO, 2.0, 1.2)
		return t
	var city := level >= 6
	var stone := MK.mat(LIGHT_STONE if city else STONE)
	MK.add(t, MK.cyl(1.7, 2.0, 7.0, 8), stone, Vector3(0, 3.5, 0))
	MK.add(t, MK.cyl(2.2, 2.2, 0.5, 8), MK.mat(STONE_DARK), Vector3(0, 7.2, 0))
	for i in 8:
		var a := TAU * i / 8.0
		MK.add(t, MK.box(Vector3(0.6, 0.6, 0.4)), stone, Vector3(cos(a) * 1.95, 7.7, sin(a) * 1.95), Vector3(0, rad_to_deg(-a), 0))
	MK.add(t, MK.cone(2.4, 2.2, 8), MK.mat(GOLD.darkened(0.1) if city else ROOF_RED.darkened(0.15)), Vector3(0, 9.3, 0))
	MK.add(t, MK.box(Vector3(1.0, 1.9, 0.1)), MK.mat(WOOD_DARK), Vector3(0, 0.95, -1.85))
	# Fenn'in kulesinde yanan ışık
	MK.add(t, MK.sphere(0.35, 6), MK.lamp(), Vector3(0, 8.0, 0))
	_window(t, Vector3(0, 4.5, -1.78))
	MK.solid_round(t, Vector3.ZERO, 2.0, 7.0)
	return t


static func healer(level: int) -> Node3D:
	var h := _node("Healer")
	if level <= 4:
		# Boş arsa: temel taşları ve birkaç yabani ot
		MK.add(h, MK.box(Vector3(4.6, 0.25, 4.6)), MK.mat(STONE_DARK), Vector3(0, 0.12, 0))
		MK.add(h, MK.box(Vector3(4.0, 0.12, 4.0)), MK.mat(Color(0.38, 0.33, 0.27)), Vector3(0, 0.25, 0))
		return h
	var b := stone_house(level, 0)
	h.add_child(b)
	# Yeşil çatı ve şifa bahçesi
	for c in b.get_children():
		if c is MeshInstance3D and c.mesh is PrismMesh:
			c.material_override = MK.mat(Color(0.35, 0.55, 0.38) if level < 6 else GOLD.darkened(0.1))
	for i in 6:
		MK.add(h, MK.sphere(0.25, 5), MK.mat(Color(0.35, 0.6, 0.3).lerp(Color(0.6, 0.75, 0.4), i / 6.0)), Vector3(-2.0 + (i % 3) * 0.6, 0.2, -3.2 - (i / 3) * 0.6))
	MK.add(h, MK.box(Vector3(0.35, 0.35, 0.06)), MK.glow(Color(0.4, 0.9, 0.5), 1.0), Vector3(0, 2.6, -2.35))
	return h


# ---------------------------------------------------------------- Kuyu

static func well(level: int) -> Node3D:
	var w := _node("Well")
	MK.add(w, MK.cyl(0.9, 1.0, 0.8, 10), MK.mat(STONE), Vector3(0, 0.4, 0))
	MK.add(w, MK.cyl(0.7, 0.7, 0.05, 10), MK.mat(Color(0.15, 0.2, 0.28), 0.2), Vector3(0, 0.7, 0))
	if level <= 2:
		MK.add(w, MK.box(Vector3(0.14, 1.6, 0.14)), MK.mat(CHAR), Vector3(-0.8, 0.8, 0), Vector3(0, 0, 18))
	else:
		for x in [-0.8, 0.8]:
			MK.add(w, MK.box(Vector3(0.14, 1.9, 0.14)), MK.mat(WOOD_DARK), Vector3(x, 0.95, 0))
		MK.add(w, MK.prism(Vector3(2.2, 0.8, 1.6)), MK.mat(THATCH if level < 5 else ROOF_RED), Vector3(0, 2.2, 0))
		MK.add(w, MK.cyl(0.08, 0.08, 1.6, 6), MK.mat(WOOD), Vector3(0, 1.6, 0), Vector3(0, 0, 90))
		MK.add(w, MK.cyl(0.18, 0.15, 0.3, 6), MK.mat(WOOD), Vector3(0, 1.1, 0))
	MK.solid_round(w, Vector3.ZERO, 1.0, 1.0)
	return w


# ---------------------------------------------------------------- Kül Gecesi yıkıntıları

static func ruin(variant: int) -> Node3D:
	var r := _node("Ruin")
	var ch := MK.mat(CHAR)
	MK.add(r, MK.box(Vector3(3.6, 0.25, 3.2)), MK.mat(STONE_DARK), Vector3(0, 0.12, 0))
	MK.add(r, MK.box(Vector3(3.4, 0.9 + (variant % 2) * 0.6, 0.3)), MK.mat(STONE_DARK.darkened(0.2)), Vector3(0, 0.5, 1.4))
	for i in 3:
		MK.add(r, MK.box(Vector3(0.18, 0.18, 2.4 + i * 0.4)), ch, Vector3(-1.0 + i * 0.9, 0.35 + i * 0.12, -0.3), Vector3(i * 9, 30 + i * 40 + variant * 20, 12 - i * 7))
	MK.add(r, MK.box(Vector3(0.2, 1.8, 0.2)), ch, Vector3(1.5, 0.9, -1.3), Vector3(0, 0, -14))
	# Hâlâ tüten kor
	MK.add(r, MK.sphere(0.2, 5), MK.ember(), Vector3(0.3, 0.2, 0.2))
	MK.solid(r, Vector3(0, 0.6, 1.4), Vector3(3.4, 1.2, 0.3))
	return r

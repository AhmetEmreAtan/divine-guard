extends RefCounted
## Işık Büyücüsü silah adayları (taslak, kullanıcıyla seçilecek).
## build(id) -> Node3D: tutma noktası orijinde, silah +Y yönüne uzanır.

const CM := preload("res://scripts/character_model.gd")

const GOLD := Color("ffc93c")
const BLUE := Color("7fb8ff")
const SILVER := Color("c8d0dc")
const WOOD := Color("6b4a2f")
const DARK_WOOD := Color("3b2a20")
const IVORY := Color("efe6d2")
const EMBER := Color("ff8a3c")

## Öneri tablosu (T): dmg hasar çarpanı, speed atış hızı çarpanı, range menzil (m)
const WEAPONS := {
	"cirak_asasi": {"name": "Çırak Asası", "kind": "Asa", "source": "başlangıç", "dmg": 1.0, "speed": 1.0, "range": 14.0,
		"desc": "Elara'nın ilk derste verdiği asa. Dengeli ışık kıvılcımları."},
	"fener_asasi": {"name": "Elara'nın Fener Asası", "kind": "Asa", "source": "hikâye ödülü (Elara)", "dmg": 1.15, "speed": 0.95, "range": 14.0,
		"desc": "Küre patladığı yerde 3 sn ışık havuzu kalır: seni iyileştirir, düşmanı yakar."},
	"prizma_asasi": {"name": "Prizma Asa", "kind": "Asa", "source": "Mira · 90 Kül özü", "dmg": 0.9, "speed": 1.1, "range": 15.0,
		"desc": "3. kombo ve sert atış ışığı üç ışına böler, yelpaze gibi saçılır."},
	"kehanet_kuresi": {"name": "Kehanet Küresi", "kind": "Tek el küre", "source": "Mira · 70 Kül özü", "dmg": 0.75, "speed": 1.4, "range": 12.0,
		"desc": "Avucunda süzülen küre. Çok hızlı, hafif izleyen kıvılcımlar."},
	"yildiz_degnegi": {"name": "Yıldız Değneği", "kind": "Değnek", "source": "Mira · 110 Kül özü", "dmg": 0.85, "speed": 1.2, "range": 13.0,
		"desc": "Kısa değnek. Vurduğu ışık yakındaki 2 düşmana daha sıçrar."},
	"kul_koku": {"name": "Kül Kökü", "kind": "Asa", "source": "zindan · Unutulmuş Mahzen", "dmg": 1.35, "speed": 0.85, "range": 13.0,
		"desc": "Yanmış ağaç kökü, içinde köz. Küreler büyük patlar, yerde ateş bırakır."},
	"aurel_gozu": {"name": "Aurel'in Gözü", "kind": "Efsanevi asa", "source": "zindan · Kovuk Ağacı", "dmg": 1.6, "speed": 1.0, "range": 16.0,
		"desc": "Güneş halkasında süzülen kristal göz. Sert atış 1,5 sn süren ışık huzmesine dönüşür."},
}
const ORDER := ["cirak_asasi", "fener_asasi", "prizma_asasi", "kehanet_kuresi", "yildiz_degnegi", "kul_koku", "aurel_gozu"]


static func build(id: String) -> Node3D:
	var n: Node3D
	match id:
		"fener_asasi": n = _lantern()
		"prizma_asasi": n = _prism()
		"kehanet_kuresi": n = _orb()
		"yildiz_degnegi": n = _wand()
		"kul_koku": n = _root_staff()
		"aurel_gozu": n = _eye()
		_: n = _apprentice()
	n.name = "Weapon"
	return n


static func _crystal(r: float, h: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.radial_segments = 4
	s.rings = 2
	return s


static func _torus(inner: float, outer: float, seg := 4) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 16
	t.ring_segments = seg
	return t


## Düz asa gövdesi: alt uç -0.85, üst uç +top.
static func _shaft(n: Node3D, col: Color, top := 1.0, r := 0.03) -> void:
	var h := top + 0.85
	CM._add(n, CM._cyl(r, h, 6), CM._mat(col), Vector3(0, (top - 0.85) / 2.0, 0))
	CM._add(n, CM._cyl(r * 1.5, 0.14, 6), CM._mat(Color("d9c9a0")), Vector3.ZERO)  # tutamak sargısı
	CM._add(n, CM._cyl(r * 1.3, 0.06, 6), CM._mat(SILVER), Vector3(0, -0.85, 0))  # dip halkası


static func _apprentice() -> Node3D:
	var n := Node3D.new()
	_shaft(n, WOOD, 1.0)
	CM._add(n, _crystal(0.11, 0.3), CM._glow(BLUE, 2.0), Vector3(0, 1.08, 0))
	CM._add(n, _torus(0.12, 0.15), CM._mat(SILVER), Vector3(0, 1.08, 0), Vector3(90, 0, 0))
	return n


static func _lantern() -> Node3D:
	var n := Node3D.new()
	_shaft(n, WOOD.darkened(0.1), 0.9)
	# Çoban değneği gibi kıvrık baş
	for i in 6:
		var a := deg_to_rad(i * 36.0)
		var p := Vector3(-0.16 + cos(a) * 0.16, 0.9 + sin(a) * 0.16, 0)
		CM._add(n, CM._box(0.06, 0.1, 0.06), CM._mat(WOOD.darkened(0.1)), p, Vector3(0, 0, i * 36.0))
	# Zincir ve fener
	CM._add(n, CM._box(0.015, 0.14, 0.015), CM._mat(SILVER), Vector3(-0.32, 0.82, 0))
	var lamp := Node3D.new()
	lamp.position = Vector3(-0.32, 0.64, 0)
	n.add_child(lamp)
	CM._add(lamp, CM._cyl(0.08, 0.04, 6), CM._mat(GOLD.darkened(0.25)), Vector3(0, 0.12, 0))
	CM._add(lamp, CM._cyl(0.08, 0.04, 6), CM._mat(GOLD.darkened(0.25)), Vector3(0, -0.12, 0))
	CM._add(lamp, CM._cyl(0.065, 0.2, 6), CM._glow(Color("ffe6a0"), 2.4), Vector3.ZERO)
	for i in 4:
		var a := deg_to_rad(i * 90.0 + 45.0)
		CM._add(lamp, CM._box(0.015, 0.22, 0.015), CM._mat(GOLD.darkened(0.25)), Vector3(cos(a) * 0.075, 0, sin(a) * 0.075))
	CM._add(lamp, _crystal(0.035, 0.08), CM._mat(GOLD), Vector3(0, 0.17, 0))
	return n


static func _prism() -> Node3D:
	var n := Node3D.new()
	_shaft(n, Color("e9e1d6"), 0.95, 0.028)
	# İki çatal kol
	for s in [-1.0, 1.0]:
		CM._add(n, CM._box(0.04, 0.34, 0.04), CM._mat(SILVER), Vector3(s * 0.1, 1.08, 0), Vector3(0, 0, -s * 18.0))
	var pm := PrismMesh.new()
	pm.size = Vector3(0.2, 0.24, 0.12)
	CM._add(n, pm, CM._glow(Color("d9f0ff"), 1.6), Vector3(0, 1.17, 0))
	# Kırılan ışık şeritleri
	var cols := [Color("ff7a7a"), Color("ffe27a"), Color("7ad1ff")]
	for i in 3:
		CM._add(n, CM._box(0.02, 0.18, 0.02), CM._glow(cols[i], 2.0), Vector3((i - 1) * 0.06, 1.36, 0), Vector3(0, 0, (i - 1) * -22.0))
	return n


static func _orb() -> Node3D:
	var n := Node3D.new()
	# Kısa, oymalı tutamak; küre üstünde süzülür
	CM._add(n, CM._cyl(0.035, 0.22, 6), CM._mat(DARK_WOOD), Vector3.ZERO)
	CM._add(n, CM._cyl(0.08, 0.04, 8), CM._mat(GOLD.darkened(0.2)), Vector3(0, 0.12, 0))
	for i in 3:
		var a := deg_to_rad(i * 120.0)
		CM._add(n, CM._box(0.025, 0.12, 0.025), CM._mat(GOLD.darkened(0.2)), Vector3(cos(a) * 0.07, 0.18, sin(a) * 0.07), Vector3(sin(a) * 25.0, 0, -cos(a) * 25.0))
	CM._add(n, CM._sphere(0.13), CM._glow(Color("b9dcff"), 1.8), Vector3(0, 0.36, 0))
	CM._add(n, _torus(0.18, 0.2, 6), CM._glow(BLUE, 1.2), Vector3(0, 0.36, 0), Vector3(70, 0, 20))
	CM._add(n, _torus(0.22, 0.235, 6), CM._mat(SILVER), Vector3(0, 0.36, 0), Vector3(20, 0, -60))
	return n


static func _wand() -> Node3D:
	var n := Node3D.new()
	CM._add(n, CM._cyl(0.025, 0.55, 6), CM._mat(IVORY), Vector3(0, 0.15, 0))
	CM._add(n, CM._cyl(0.035, 0.14, 6), CM._mat(Color("5a3b6e")), Vector3.ZERO)
	CM._add(n, CM._sphere(0.035), CM._mat(GOLD), Vector3(0, -0.1, 0))
	# Beş köşeli yıldız uç
	var star := Node3D.new()
	star.position = Vector3(0, 0.5, 0)
	n.add_child(star)
	for i in 5:
		var a := i * 72.0
		var pm := PrismMesh.new()
		pm.size = Vector3(0.07, 0.11, 0.035)
		var dirv := Vector3(sin(deg_to_rad(a)), cos(deg_to_rad(a)), 0) * 0.07
		CM._add(star, pm, CM._glow(GOLD, 2.2), dirv, Vector3(0, 0, -a))
	CM._add(star, CM._sphere(0.045), CM._glow(Color("fff4c0"), 2.6), Vector3.ZERO)
	return n


static func _root_staff() -> Node3D:
	var n := Node3D.new()
	# Eğri büğrü kök: kayık kutular
	var prev := Vector3(0, -0.85, 0)
	var pts := [Vector3(0.03, -0.45, 0), Vector3(-0.03, -0.05, 0.02), Vector3(0.04, 0.35, -0.02), Vector3(-0.02, 0.75, 0.0), Vector3(0.0, 0.95, 0)]
	for p in pts:
		var mid: Vector3 = (prev + p) / 2.0
		var d: Vector3 = p - prev
		var seg := CM._add(n, CM._box(0.07, d.length() + 0.03, 0.07), CM._mat(DARK_WOOD), mid)
		seg.rotation.z = -atan2(d.x, d.y)
		prev = p
	CM._add(n, CM._cyl(0.05, 0.14, 6), CM._mat(Color("7a5634")), Vector3.ZERO)
	# Pençe gibi kökler ve içindeki köz
	for i in 4:
		var a := deg_to_rad(i * 90.0 + 20.0)
		CM._add(n, CM._box(0.04, 0.3, 0.04), CM._mat(DARK_WOOD), Vector3(cos(a) * 0.1, 1.12, sin(a) * 0.1), Vector3(sin(a) * 25.0, 0, -cos(a) * 25.0))
	CM._add(n, _crystal(0.1, 0.22), CM._glow(EMBER, 2.6), Vector3(0, 1.1, 0))
	CM._add(n, CM._sphere(0.05), CM._glow(Color("ffd27a"), 3.0), Vector3(0, 1.1, 0))
	return n


static func _eye() -> Node3D:
	var n := Node3D.new()
	_shaft(n, IVORY, 1.0, 0.032)
	for y in [-0.5, 0.45, 0.85]:
		CM._add(n, CM._cyl(0.045, 0.05, 6), CM._mat(GOLD), Vector3(0, y, 0))
	# Güneş halkası ve ışınları
	var head := Node3D.new()
	head.position = Vector3(0, 1.28, 0)
	n.add_child(head)
	CM._add(head, _torus(0.22, 0.26, 6), CM._mat(GOLD), Vector3.ZERO, Vector3(90, 0, 0))
	for i in 12:
		var a := i * 30.0
		var dirv := Vector3(sin(deg_to_rad(a)), cos(deg_to_rad(a)), 0)
		var l := 0.12 if i % 2 == 0 else 0.07
		CM._add(head, CM._box(0.03, l, 0.03), CM._glow(GOLD, 1.6), dirv * (0.27 + l / 2.0), Vector3(0, 0, -a))
	# Halkayı gövdeye bağlayan çatal
	CM._add(n, CM._box(0.04, 0.12, 0.04), CM._mat(GOLD), Vector3(0, 1.0, 0))
	# Kristal göz
	CM._add(head, _crystal(0.13, 0.3), CM._glow(Color("fff6d8"), 2.6), Vector3.ZERO, Vector3(0, 0, 90))
	CM._add(head, CM._sphere(0.05), CM._glow(Color("ffb02e"), 3.0), Vector3(0, 0, 0.09))
	return n

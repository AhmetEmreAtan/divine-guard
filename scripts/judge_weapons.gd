extends RefCounted
## İlahi Yargıç hançerlerinin 3D modelleri. Veriler scripts/weapon_data.gd (class "ilahi_yargic").
## build(id, left) -> Node3D: kabza orijinde, namlu +Y yönüne uzanır. left = sol eldeki eş (bazı çiftler farklı).

const CM := preload("res://scripts/character_model.gd")

const VIOLET := Color("d49bff")
const GOLD := Color("ffc93c")
const STEEL := Color("c9ccd3")
const DARK := Color("26222c")
const WOOD := Color("6b4a2f")
const SILVER := Color("dfe5ee")

const ORDER := ["yemin_hancerleri", "golge_disleri", "hilal_pencesi", "zincir_oraklari", "terazi_hancerleri", "batik_disler", "aurel_hukmu"]


static func build(id: String, left := false) -> Node3D:
	var n: Node3D
	match id:
		"golge_disleri": n = _shadow()
		"hilal_pencesi": n = _crescent(left)
		"zincir_oraklari": n = _sickle(left)
		"terazi_hancerleri": n = _scales(left)
		"batik_disler": n = _sunken()
		"aurel_hukmu": n = _verdict()
		_: n = _oath()
	n.name = "Weapon"
	return n


static func _hilt(n: Node3D, col: Color, guard: Color, gw := 0.12) -> void:
	CM._add(n, CM._box(0.045, 0.1, 0.05), CM._mat(col), Vector3.ZERO)
	CM._add(n, CM._box(gw, 0.03, 0.06), CM._mat(guard), Vector3(0, 0.065, 0))
	CM._add(n, CM._sphere(0.03), CM._mat(guard), Vector3(0, -0.07, 0))


static func _blade(n: Node3D, w: float, h: float, mat: Material, y0 := 0.08) -> void:
	var pm := PrismMesh.new()
	pm.size = Vector3(w, h, 0.02)
	CM._add(n, pm, mat, Vector3(0, y0 + h / 2.0, 0))


## 1. Yemin Hançerleri: bugünkü hançerler, namluda mor ışık çizgisi.
static func _oath() -> Node3D:
	var n := Node3D.new()
	_hilt(n, WOOD, Color("8a8f99"))
	_blade(n, 0.075, 0.38, CM._mat(STEEL))
	CM._add(n, CM._box(0.01, 0.28, 0.025), CM._glow(VIOLET, 1.5), Vector3(0.0, 0.22, 0))
	return n


## 2. Gölge Dişleri: ince, kara şiş hançerler.
static func _shadow() -> Node3D:
	var n := Node3D.new()
	_hilt(n, DARK, Color("4a4256"), 0.07)
	CM._add(n, CM._box(0.03, 0.4, 0.03), CM._mat(Color("1a1720")), Vector3(0, 0.28, 0))
	_blade(n, 0.035, 0.12, CM._mat(Color("1a1720")), 0.48)
	CM._add(n, CM._box(0.008, 0.36, 0.034), CM._glow(Color("8f6bff"), 1.3), Vector3(0, 0.27, 0))
	return n


## 3. Hilal Pençeleri: hilal biçimli kıvrık bıçaklar, parmak halkalı.
static func _crescent(left: bool) -> Node3D:
	var n := Node3D.new()
	_hilt(n, Color("3b2a3a"), SILVER, 0.06)
	var s := -1.0 if left else 1.0
	CM._add(n, CM._cyl(0.035, 0.02, 10), CM._mat(SILVER), Vector3(0, -0.11, 0), Vector3(0, 0, 90))
	_arc(n, Vector3(s * 0.2, 0.08, 0), 0.2, 180.0, 70.0, s, 0.05, 0.02, CM._mat(SILVER))
	_arc(n, Vector3(s * 0.2, 0.08, 0), 0.17, 175.0, 95.0, s, 0.012, 0.026, CM._glow(VIOLET, 1.4))
	return n


## 4. Zincir Orakları: kısa orak, kabzadan sarkan zincir.
static func _sickle(left: bool) -> Node3D:
	var n := Node3D.new()
	CM._add(n, CM._box(0.045, 0.28, 0.045), CM._mat(WOOD), Vector3(0, 0.08, 0))
	var s := -1.0 if left else 1.0
	_arc(n, Vector3(s * 0.16, 0.22, 0), 0.16, 180.0, 15.0, s, 0.06, 0.02, CM._mat(STEEL))
	_arc(n, Vector3(s * 0.16, 0.22, 0), 0.13, 170.0, 40.0, s, 0.012, 0.026, CM._glow(VIOLET, 1.3))
	for i in 5:
		CM._add(n, _link(), CM._mat(Color("8c929c")), Vector3(0, -0.1 - i * 0.05, 0), Vector3(0, 90.0 * (i % 2), 0))
	return n


## 5. Terazi Hançerleri: biri altın biri gümüş; kabzalarında terazi kefesi.
static func _scales(left: bool) -> Node3D:
	var n := Node3D.new()
	var c := SILVER if left else GOLD
	_hilt(n, Color("2a2a3a"), c, 0.16)
	_blade(n, 0.08, 0.36, CM._mat(c.lerp(Color.WHITE, 0.2)))
	for s in [-1.0, 1.0]:
		CM._add(n, CM._cyl(0.035, 0.012, 10), CM._mat(c), Vector3(s * 0.08, 0.03, 0))
	CM._add(n, CM._sphere(0.03), CM._glow(Color("fff2c8") if not left else Color("e8f0ff"), 2.0), Vector3(0, 0.065, 0.03))
	return n


## 6. Batık Dişler: deniz canavarı dişinden, yosunlu ve zehir yeşili.
static func _sunken() -> Node3D:
	var n := Node3D.new()
	_hilt(n, Color("3a4a3a"), Color("5a6a4a"), 0.09)
	var pm := PrismMesh.new()
	pm.size = Vector3(0.09, 0.4, 0.04)
	CM._add(n, pm, CM._mat(Color("e9e2c8")), Vector3(0, 0.28, 0), Vector3(0, 0, -6))
	for i in 3:
		CM._add(n, CM._box(0.02, 0.03, 0.05), CM._glow(Color("8fe05a"), 1.4), Vector3(0.025, 0.14 + i * 0.08, 0.0))
	CM._add(n, CM._box(0.1, 0.05, 0.07), CM._mat(Color("3f5a30")), Vector3(0, 0.1, 0))
	return n


## 7. Aurel'in Hükmü: saf ışıktan namlular, altın güneş kabzası.
static func _verdict() -> Node3D:
	var n := Node3D.new()
	_hilt(n, Color("f2e6c8"), GOLD, 0.18)
	CM._add(n, CM._cyl(0.05, 0.03, 10), CM._glow(GOLD, 1.8), Vector3(0, 0.065, 0.02), Vector3(90, 0, 0))
	_blade(n, 0.09, 0.44, CM._glow(Color("fff6d8"), 1.6))
	CM._add(n, CM._box(0.02, 0.36, 0.03), CM._glow(Color("ffffff"), 2.4), Vector3(0, 0.27, 0))
	return n


static func _link() -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = 0.012
	t.outer_radius = 0.03
	t.rings = 8
	t.ring_segments = 4
	return t


## Çember yayı boyunca bitişik kutular: merkez c, yarıçap r, açı from→to (derece, 0 = +X yönü), s = -1 aynalar.
static func _arc(n: Node3D, c: Vector3, r: float, from: float, to: float, s: float, w: float, d: float, mat: Material) -> void:
	var steps := 8
	for i in steps:
		var a0 := deg_to_rad(lerpf(from, to, float(i) / steps))
		var a1 := deg_to_rad(lerpf(from, to, float(i + 1) / steps))
		var p0 := c + Vector3(cos(a0) * r * s, sin(a0) * r, 0)
		var p1 := c + Vector3(cos(a1) * r * s, sin(a1) * r, 0)
		var seg := CM._add(n, CM._box(w, p0.distance_to(p1) + 0.012, d), mat, (p0 + p1) / 2.0)
		seg.rotation.z = atan2(-(p1.x - p0.x), p1.y - p0.y)

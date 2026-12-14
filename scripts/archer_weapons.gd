extends RefCounted
## Işık Okçusu yay adayları (taslak, kullanıcıyla seçilecek).
## build(id) -> Node3D "Bow": orijin kirişin ortası, uzuvlar ±Y, yayın sırtı -Z yönünde (karakter_model'deki yay ile aynı düzen).
## Çocuklar: StrTop / StrBot (kiriş yarıları), Nocked (çentikteki ok). meta "half" = kirişin yarı boyu.

const CM := preload("res://scripts/character_model.gd")

const GOLD := Color("ffc93c")
const GREEN := Color("7fe08a")
const WOOD := Color("5a3b22")
const DARK := Color("2a2430")
const IVORY := Color("efe6d2")
const SILVER := Color("c8d0dc")
const HORN := Color("c9a86a")

const ORDER := ["yosun_yayi", "kuzgun_kanadi", "gunes_boynuzu", "yildiz_kirisi", "fenn_arbaleti", "fisilti_yayi", "aurel_kanatlari"]


static func build(id: String) -> Node3D:
	match id:
		"kuzgun_kanadi": return _raven()
		"gunes_boynuzu": return _horn()
		"yildiz_kirisi": return _starstring()
		"fenn_arbaleti": return _crossbow()
		"fisilti_yayi": return _whisper()
		"aurel_kanatlari": return _wings()
	return _moss()


static func _new_bow(half: float) -> Node3D:
	var bow := Node3D.new()
	bow.name = "Bow"
	bow.set_meta("half", half)
	return bow


## Kavisli uzuvlar: n parça, boy 2*height, ortada depth kadar öne (-Z) kavis. recurve > 0 uçları geri büker.
static func _limbs(bow: Node3D, mat: Material, height: float, depth: float, thick := 0.05, n := 8, recurve := 0.0) -> void:
	for i in n:
		var t := (float(i) + 0.5) / n - 0.5
		var y := t * height * 2.0
		var u := t * 2.0
		var z := -depth * (1.0 - u * u) + recurve * pow(absf(u), 4.0)
		var seg := CM._add(bow, CM._box(thick, height * 2.0 / n + 0.02, thick), mat, Vector3(0, y, z))
		var dz := 2.0 * depth * u + 4.0 * recurve * signf(u) * pow(absf(u), 3.0)
		seg.rotation.x = atan2(dz, height)


static func _string_and_arrow(bow: Node3D, half: float, glow: Color) -> void:
	var sm := CM._glow(glow, 1.5)
	var top := CM._add(bow, CM._box(0.012, half, 0.012), sm, Vector3(0, half / 2.0, 0))
	top.name = "StrTop"
	var bot := CM._add(bow, CM._box(0.012, half, 0.012), sm, Vector3(0, -half / 2.0, 0))
	bot.name = "StrBot"
	var arrow := Node3D.new()
	arrow.name = "Nocked"
	arrow.visible = false
	bow.add_child(arrow)
	CM._add(arrow, CM._box(0.025, 0.025, 0.8), CM._mat(Color("8a6a3e")), Vector3.ZERO)
	var head := PrismMesh.new()
	head.size = Vector3(0.07, 0.12, 0.02)
	CM._add(arrow, head, CM._glow(glow, 1.6), Vector3(0, 0, -0.44), Vector3(-90, 0, 0))


## Kirişi çeker (0..1). Kartlar ve ileride oyun için.
static func set_draw(bow: Node3D, amount: float) -> void:
	var half: float = bow.get_meta("half", 0.345)
	var z := 0.38 * amount
	var top := bow.get_node("StrTop") as Node3D
	var bot := bow.get_node("StrBot") as Node3D
	var len := sqrt(half * half * 4.0 + z * z) / 2.0
	top.position = Vector3(0, half / 2.0, z * 0.5)
	top.rotation = Vector3(atan2(-z, half * 2.0), 0, 0)
	bot.position = Vector3(0, -half / 2.0, z * 0.5)
	bot.rotation = Vector3(atan2(z, half * 2.0), 0, 0)
	top.scale.y = len / half
	bot.scale.y = len / half
	var arrow := bow.get_node("Nocked") as Node3D
	arrow.visible = amount > 0.05
	arrow.position = Vector3(0, 0, z - 0.4)


static func _grip(bow: Node3D, z: float, col := Color("c9b08a")) -> void:
	CM._add(bow, CM._box(0.065, 0.17, 0.075), CM._mat(col), Vector3(0, 0, z))


## 1. Yosun Yayı: bugünkü başlangıç yayı, sarmaşık sargılı.
static func _moss() -> Node3D:
	var bow := _new_bow(0.62)
	_limbs(bow, CM._mat(WOOD), 0.66, 0.24)
	_grip(bow, -0.24)
	for y in [0.32, -0.3]:
		CM._add(bow, CM._box(0.07, 0.05, 0.07), CM._mat(Color("3f5a30")), Vector3(0, y, -0.18))
	for y in [0.2, -0.2]:
		CM._add(bow, CM._box(0.06, 0.06, 0.03), CM._glow(GREEN, 1.0), Vector3(0.0, y, -0.25), Vector3(0, 0, 45))
	_string_and_arrow(bow, 0.62, GREEN)
	return bow


## 2. Kuzgun Kanadı: kısa, koyu yay, uzuvlarında tüy sırası.
static func _raven() -> Node3D:
	var bow := _new_bow(0.5)
	_limbs(bow, CM._mat(DARK), 0.52, 0.2, 0.05, 8, 0.06)
	_grip(bow, -0.2, Color("6e5a7a"))
	for s in [-1.0, 1.0]:
		for i in 5:
			var y: float = s * (0.12 + i * 0.075)
			var u: float = y / 0.52
			var z: float = -0.2 * (1.0 - u * u) - 0.06
			var f := CM._add(bow, CM._box(0.02, 0.05, 0.16 - i * 0.018), CM._mat(Color("1b1722")), Vector3(0, y, z - 0.06), Vector3(s * -35.0, 0, 0))
			f.rotation_degrees.x = s * (25 + i * 6)
	CM._add(bow, CM._sphere(0.035), CM._glow(Color("b48bff"), 1.8), Vector3(0, 0, -0.26))
	_string_and_arrow(bow, 0.5, Color("c9a6ff"))
	return bow


## 3. Güneş Boynuzu: iki boynuzdan geri kıvrık yay, altın uçlar.
static func _horn() -> Node3D:
	var bow := _new_bow(0.6)
	_limbs(bow, CM._mat(HORN), 0.64, 0.2, 0.065, 10, 0.16)
	_grip(bow, -0.2, Color("7a4a2a"))
	CM._add(bow, CM._cyl(0.06, 0.03, 10), CM._glow(GOLD, 1.8), Vector3(0, 0, -0.26), Vector3(90, 0, 0))
	for s in [-1.0, 1.0]:
		CM._add(bow, CM._box(0.06, 0.08, 0.06), CM._glow(Color("ff9a3c"), 1.6), Vector3(0, s * 0.62, 0.1))
	_string_and_arrow(bow, 0.6, Color("ffcf6a"))
	return bow


## 4. Yıldız Kirişi: gümüş ince yay, kirişi ve uçları yıldız ışığı.
static func _starstring() -> Node3D:
	var bow := _new_bow(0.64)
	_limbs(bow, CM._mat(SILVER), 0.68, 0.26, 0.04)
	_grip(bow, -0.26, Color("3b4a7a"))
	for s in [-1.0, 1.0]:
		var star := Node3D.new()
		star.position = Vector3(0, s * 0.68, 0.0)
		bow.add_child(star)
		for i in 4:
			var pm := PrismMesh.new()
			pm.size = Vector3(0.05, 0.08, 0.03)
			CM._add(star, pm, CM._glow(GOLD, 2.0), Vector3(0, 0.04, 0).rotated(Vector3(1, 0, 0), i * PI / 2.0), Vector3(i * 90.0, 0, 0))
	for y in [0.15, 0.0, -0.15]:
		CM._add(bow, CM._sphere(0.022), CM._glow(Color("fff4c0"), 2.2), Vector3(0, y + 0.3, -0.18))
	_string_and_arrow(bow, 0.64, Color("fff1b0"))
	return bow


## 5. Fenn'in Arbaleti: uzak diyarlardan gelen tatar yayı. Gövde ileri (-Z) uzanır, yay yatay.
static func _crossbow() -> Node3D:
	var bow := _new_bow(0.36)
	# Kundak: okçu yayı dik tutar, bu yüzden arbalet gövdesi de Y boyunca ama ok ileri gider
	CM._add(bow, CM._box(0.08, 0.1, 0.75), CM._mat(Color("7a5634")), Vector3(0, 0, -0.05))
	CM._add(bow, CM._box(0.07, 0.22, 0.1), CM._mat(Color("5a3b22")), Vector3(0, -0.1, 0.25), Vector3(-20, 0, 0))
	CM._add(bow, CM._box(0.1, 0.04, 0.12), CM._mat(SILVER), Vector3(0, 0.06, -0.38))
	# Çelik yay kolları (Y boyunca, ön uçta)
	var steel := CM._mat(Color("8c929c"))
	for s in [-1.0, 1.0]:
		CM._add(bow, CM._box(0.045, 0.36, 0.045), steel, Vector3(0, s * 0.19, -0.4), Vector3(s * 18.0, 0, 0))
	CM._add(bow, CM._cyl(0.04, 0.05, 8), CM._glow(GOLD, 1.4), Vector3(0.05, 0, 0.1), Vector3(0, 0, 90))
	_string_and_arrow(bow, 0.36, Color("ffe08a"))
	for c in bow.get_children():
		if c.name in ["StrTop", "StrBot"]:
			c.position.z = -0.32
	var nock := bow.get_node("Nocked") as Node3D
	nock.visible = true
	nock.position = Vector3(0, 0.08, -0.15)
	return bow


## 6. Fısıltı Yayı: solgun ağaçtan, uzun ve ince; ucunda ruh fenerleri.
static func _whisper() -> Node3D:
	var bow := _new_bow(0.74)
	_limbs(bow, CM._mat(Color("d8d2c4")), 0.8, 0.22, 0.04, 10)
	_grip(bow, -0.22, Color("4a5a4a"))
	for s in [-1.0, 1.0]:
		CM._add(bow, CM._sphere(0.05), CM._glow(Color("a8f0e0"), 2.2), Vector3(0, s * 0.82, 0.02))
		CM._add(bow, CM._box(0.015, 0.2, 0.015), CM._glow(Color("a8f0e0"), 1.2), Vector3(0.0, s * 0.55, -0.16), Vector3(s * 30.0, 0, 0))
	_string_and_arrow(bow, 0.74, Color("bff8ec"))
	return bow


## 7. Aurel'in Kanatları: altın kanat biçiminde büyük yay, tüyler ışık.
static func _wings() -> Node3D:
	var bow := _new_bow(0.7)
	_limbs(bow, CM._mat(Color("f2e6c8")), 0.74, 0.26, 0.06, 10, 0.08)
	_grip(bow, -0.26, Color("b0801e"))
	CM._add(bow, CM._sphere(0.06), CM._glow(Color("fff6d8"), 2.6), Vector3(0, 0, -0.33))
	for s in [-1.0, 1.0]:
		for i in 6:
			var y: float = s * (0.1 + i * 0.1)
			var u: float = y / 0.74
			var z: float = -0.26 * (1.0 - u * u)
			var l := 0.34 - i * 0.04
			var f := CM._add(bow, CM._box(0.025, 0.06, l), CM._glow(GOLD, 1.2 if i % 2 == 0 else 0.6), Vector3(0, y, z - l / 2.0))
			f.rotation_degrees.x = s * (10 + i * 9)
	_string_and_arrow(bow, 0.7, Color("ffe9a0"))
	return bow

extends RefCounted
## Çürük Bataklık düşmanlarının low-poly modelleri. Hepsi boğulmuş ölüler: şişmiş, solgun yeşil-gri
## deri, yosun, pas ve sudan çıkmış eşyalar. "skin" ortak malzemedir (vurulunca yanıp söner,
## hazırlanırken parlar). enemy_model.gd ile aynı düzen: gövde birleşik, bacaklar ayrı eklem.
## Açılıp kapanan parçalar (fener, kalkan) root'ta meta olarak durur. Yüzü -Z'ye bakar.

const MK := preload("res://scripts/world/mesh_kit.gd")
const EM := preload("res://scripts/enemy_model.gd")

const MOSS := Color("3f4a2c")
const RUST := Color("7a4a2e")
const IRON := Color("3b3a36")
const ROT := Color("2c2a22")


static func build(kind: String, h: float, skin: StandardMaterial3D) -> Node3D:
	var root := Node3D.new()
	var s := h / 1.6
	var body := Node3D.new()
	body.scale = Vector3.ONE * s
	root.add_child(body)
	var eye_y := 1.42
	var eye_c := Color(0.75, 1.0, 0.55)
	match kind:
		"drowned":
			_drowned(body, skin)
		"bloater":
			_bloater(body, skin)
			eye_y = 1.25
		"harpooner":
			_harpooner(body, skin)
		"leech":
			_leech(body, skin)
			eye_y = -1.0
		"lantern":
			root.set_meta("lantern", _lantern(body, skin))
		"rust_knight":
			root.set_meta("shield", _rust_knight(body, skin))
			eye_c = Color(1.0, 0.55, 0.2)
		"spitter":
			_spitter(body, skin)
			eye_y = 1.12
		"sunken_king":
			_drowned(body, skin, true)
			eye_c = Color(0.5, 1.0, 0.85)
		"bell_warden":
			root.set_meta("bell", _bell_warden(body, skin))
			eye_y = 1.5
			eye_c = Color(1.0, 0.85, 0.45)
	MK.bake(body)
	var legs: Array = []
	for c in body.get_children():
		if c.has_meta("leg_phase"):
			MK.bake(c)
			legs.append(c)
	root.set_meta("legs", legs)
	root.set_meta("body", body)
	root.set_meta("base_y", body.position.y)
	root.set_meta("gait", "scurry" if kind == "leech" else ("glide" if kind == "bell_warden" else "walk"))
	if eye_y > 0.0:
		var eyes := Node3D.new()
		eyes.add_to_group("no_bake")
		body.add_child(eyes)
		var em := MK.glow(eye_c, 1.8)
		var z := -0.17 if kind != "bloater" else -0.3
		for x in [-0.06, 0.06]:
			MK.add(eyes, MK.sphere(0.04, 4), em, Vector3(x, eye_y, z))
	return root


static func _legs(b: Node3D, skin: Material, w := 0.12, thick := 0.08, hip := 0.64) -> void:
	for x in [-w, w]:
		var leg := EM._leg(b, Vector3(x, hip, 0), 0.0 if x < 0 else PI)
		MK.add(leg, MK.box(Vector3(thick, hip - 0.02, thick)), skin, Vector3(0, -hip / 2.0, 0))
		MK.add(leg, MK.box(Vector3(thick + 0.04, 0.06, 0.18)), skin, Vector3(0, -hip + 0.03, -0.04))


## Boğulmuş: kambur, şişmiş, yosunlu paçavralar; uzanmış kollar. king = Batık Kral (taç, çapa, pelerin).
static func _drowned(b: Node3D, skin: StandardMaterial3D, king := false) -> void:
	var moss := MK.mat(MOSS)
	var rag := MK.mat(Color("4a4a3c"))
	_legs(b, skin, 0.13, 0.1)
	MK.add(b, MK.box(Vector3(0.36, 0.12, 0.2)), rag, Vector3(0, 0.68, 0))
	MK.add(b, MK.box(Vector3(0.44, 0.5, 0.3)), skin, Vector3(0, 0.98, 0.02), Vector3(12, 0, 0))
	MK.add(b, MK.box(Vector3(0.48, 0.3, 0.34)), rag, Vector3(0, 0.85, 0.02), Vector3(12, 0, 0))
	MK.add(b, MK.sphere(0.17, 6), skin, Vector3(0, 1.38, -0.06), Vector3.ZERO, Vector3(1, 1.1, 1))
	MK.add(b, MK.box(Vector3(0.18, 0.05, 0.05)), MK.mat(ROT), Vector3(0, 1.3, -0.2))
	for x in [-0.27, 0.27]:
		MK.add(b, MK.box(Vector3(0.09, 0.55, 0.09)), skin, Vector3(x, 1.08, -0.24), Vector3(65, 0, 0))
		MK.add(b, MK.box(Vector3(0.12, 0.05, 0.14)), skin, Vector3(x, 1.0, -0.5))
	# Yosun ve sarkan yosun saçları
	MK.add(b, MK.box(Vector3(0.5, 0.08, 0.36)), moss, Vector3(0, 1.22, 0.04))
	for x in [-0.12, 0.0, 0.12]:
		MK.add(b, MK.box(Vector3(0.04, 0.3, 0.03)), moss, Vector3(x, 1.38, 0.1))
	if king:
		var gold := MK.mat(Color("8a7a3a"), 0.5)
		var barn := MK.mat(Color("8a8a78"))
		for k in 6:
			var a := TAU * k / 6.0
			MK.add(b, MK.cone(0.04, 0.18, 4), gold, Vector3(cos(a) * 0.15, 1.58, -0.06 + sin(a) * 0.15))
		MK.add(b, MK.cyl(0.17, 0.17, 0.06, 8), gold, Vector3(0, 1.5, -0.06))
		for p in [Vector3(-0.2, 1.12, 0.12), Vector3(0.18, 0.95, 0.16), Vector3(0.05, 1.25, 0.18)]:
			MK.add(b, MK.sphere(0.05, 4), barn, p)
		MK.add(b, MK.box(Vector3(0.6, 1.0, 0.05)), MK.mat(Color("2e3a34")), Vector3(0, 0.82, 0.22), Vector3(8, 0, 0))
		# Çapa: sağ elde, ucu yerde
		var iron := MK.mat(IRON, 0.6)
		var ax := 0.46
		MK.add(b, MK.box(Vector3(0.08, 1.15, 0.08)), iron, Vector3(ax, 0.75, -0.42))
		MK.add(b, MK.box(Vector3(0.32, 0.07, 0.07)), iron, Vector3(ax, 1.15, -0.42))
		MK.add(b, MK.box(Vector3(0.55, 0.08, 0.08)), iron, Vector3(ax, 0.2, -0.42))
		for sx in [-1.0, 1.0]:
			MK.add(b, MK.box(Vector3(0.08, 0.28, 0.08)), iron, Vector3(ax + sx * 0.3, 0.3, -0.42), Vector3(0, 0, sx * 25))
			MK.add(b, MK.cone(0.06, 0.14, 4), iron, Vector3(ax + sx * 0.33, 0.46, -0.42))
		MK.add(b, MK.cyl(0.09, 0.09, 0.04, 8), iron, Vector3(ax, 1.38, -0.42), Vector3(0, 0, 90))


## Şişkin: dev, şişmiş göbek; ince bacaklar, içinden yeşil ışık sızan çatlaklar.
static func _bloater(b: Node3D, skin: StandardMaterial3D) -> void:
	_legs(b, skin, 0.16, 0.1, 0.5)
	MK.add(b, MK.sphere(0.48, 8), skin, Vector3(0, 0.95, 0), Vector3.ZERO, Vector3(1.0, 0.95, 1.0))
	MK.add(b, MK.sphere(0.15, 6), skin, Vector3(0, 1.45, -0.18))
	for x in [-0.42, 0.42]:
		MK.add(b, MK.box(Vector3(0.08, 0.4, 0.08)), skin, Vector3(x, 0.9, -0.05), Vector3(0, 0, x * 40))
	var vein := MK.glow(Color(0.6, 1.0, 0.3), 1.2)
	for p in [Vector3(-0.2, 1.05, -0.43), Vector3(0.18, 0.8, -0.44), Vector3(0.32, 1.1, -0.3), Vector3(-0.35, 0.8, -0.28)]:
		MK.add(b, MK.box(Vector3(0.05, 0.2, 0.02)), vein, p, Vector3(0, 0, randf_range(-40, 40)))
	MK.add(b, MK.box(Vector3(0.6, 0.1, 0.4)), MK.mat(MOSS), Vector3(0, 1.35, 0.1))


## Zıpkıncı: yosunlu balıkçı, kancalı zıpkın ve belinde zincir sargısı.
static func _harpooner(b: Node3D, skin: StandardMaterial3D) -> void:
	var coat := MK.mat(Color("3e4238"))
	var wood := MK.mat(Color("4a3825"))
	_legs(b, skin)
	MK.add(b, MK.box(Vector3(0.4, 0.62, 0.26)), coat, Vector3(0, 0.98, 0))
	MK.add(b, MK.sphere(0.16, 6), skin, Vector3(0, 1.42, 0))
	# Geniş kenarlı şapka
	MK.add(b, MK.cyl(0.34, 0.34, 0.04, 8), MK.mat(Color("2c2e28")), Vector3(0, 1.56, 0))
	MK.add(b, MK.cyl(0.16, 0.18, 0.18, 8), MK.mat(Color("2c2e28")), Vector3(0, 1.66, 0))
	MK.add(b, MK.cyl(0.2, 0.2, 0.12, 8), MK.mat(IRON, 0.6), Vector3(0, 0.82, 0))
	for x in [-0.25, 0.25]:
		MK.add(b, MK.box(Vector3(0.08, 0.5, 0.08)), coat, Vector3(x, 1.05, -0.12), Vector3(30, 0, 0))
	MK.add(b, MK.box(Vector3(0.05, 0.05, 1.6)), wood, Vector3(0.28, 1.1, -0.5), Vector3(-10, 0, 0))
	MK.add(b, MK.cone(0.07, 0.25, 4), MK.mat(Color("9a9a8a"), 0.5), Vector3(0.28, 1.22, -1.35), Vector3(-100, 0, 0))


## Sülük: kısa, kalın, halkalı solucan; ön ucunda dişli ağız.
static func _leech(b: Node3D, skin: StandardMaterial3D) -> void:
	for i in 4:
		var r := 0.16 - absf(i - 1.5) * 0.025
		MK.add(b, MK.sphere(r, 6), skin, Vector3(0, 0.14, -0.3 + i * 0.18), Vector3.ZERO, Vector3(1.0, 0.75, 1.3))
	MK.add(b, MK.cyl(0.07, 0.11, 0.08, 6), MK.mat(Color("6a2a2a")), Vector3(0, 0.15, -0.46), Vector3(90, 0, 0))


## Fenerci: kapüşonlu cüppe, sol elde uzun sırıkta yanan fener (ayrı parça: kırılabilir).
static func _lantern(b: Node3D, skin: StandardMaterial3D) -> Node3D:
	var robe := MK.mat(Color("3a3a2e"))
	_legs(b, skin)
	MK.add(b, MK.cyl(0.18, 0.32, 0.9, 7), robe, Vector3(0, 0.75, 0))
	MK.add(b, MK.box(Vector3(0.4, 0.4, 0.26)), robe, Vector3(0, 1.18, 0))
	MK.add(b, MK.sphere(0.15, 6), skin, Vector3(0, 1.42, 0))
	MK.add(b, MK.cone(0.21, 0.4, 6), robe, Vector3(0, 1.55, 0.03))
	MK.add(b, MK.box(Vector3(0.08, 0.5, 0.08)), robe, Vector3(-0.25, 1.1, -0.1), Vector3(25, 0, 0))
	var pole := MK.mat(Color("4a3825"))
	MK.add(b, MK.box(Vector3(0.05, 1.9, 0.05)), pole, Vector3(-0.3, 1.0, -0.3))
	MK.add(b, MK.box(Vector3(0.4, 0.04, 0.04)), pole, Vector3(-0.45, 1.95, -0.3))
	var lamp := Node3D.new()
	lamp.add_to_group("no_bake")
	b.add_child(lamp)
	MK.add(lamp, MK.box(Vector3(0.24, 0.05, 0.24)), MK.mat(IRON, 0.6), Vector3(-0.6, 1.9, -0.3))
	MK.add(lamp, MK.box(Vector3(0.24, 0.04, 0.24)), MK.mat(IRON, 0.6), Vector3(-0.6, 1.6, -0.3))
	MK.add(lamp, MK.sphere(0.15, 6), MK.glow(Color(1.0, 0.85, 0.4), 2.6), Vector3(-0.6, 1.75, -0.3))
	return lamp


## Paslı Şövalye: boğulmuş şövalye; paslı zırh, miğferden sarkan yosun, önde büyük kalkan (ayrı parça).
static func _rust_knight(b: Node3D, skin: StandardMaterial3D) -> Node3D:
	var rust := MK.mat(RUST, 0.7)
	var iron := MK.mat(IRON, 0.6)
	var moss := MK.mat(MOSS)
	for x in [-0.14, 0.14]:
		var leg := EM._leg(b, Vector3(x, 0.64, 0), 0.0 if x < 0 else PI)
		MK.add(leg, MK.box(Vector3(0.14, 0.62, 0.14)), rust, Vector3(0, -0.32, 0))
		MK.add(leg, MK.box(Vector3(0.16, 0.08, 0.22)), iron, Vector3(0, -0.6, -0.04))
	MK.add(b, MK.box(Vector3(0.5, 0.62, 0.32)), rust, Vector3(0, 1.0, 0))
	for x in [-0.32, 0.32]:
		MK.add(b, MK.sphere(0.15, 6), iron, Vector3(x, 1.28, 0))
	MK.add(b, MK.cyl(0.17, 0.19, 0.34, 8), iron, Vector3(0, 1.45, 0))
	MK.add(b, MK.box(Vector3(0.22, 0.04, 0.03)), MK.mat(Color("101010")), Vector3(0, 1.46, -0.19))
	for x in [-0.1, 0.05, 0.14]:
		MK.add(b, MK.box(Vector3(0.04, 0.35, 0.03)), moss, Vector3(x, 1.35, 0.18))
	# Kılıç (sağ el)
	MK.add(b, MK.box(Vector3(0.06, 0.8, 0.03)), iron, Vector3(0.35, 0.95, -0.35), Vector3(-50, 0, 0))
	var sh := Node3D.new()
	sh.add_to_group("no_bake")
	b.add_child(sh)
	MK.add(sh, MK.box(Vector3(0.62, 0.9, 0.08)), MK.mat(Color("5a4a36")), Vector3(-0.12, 0.95, -0.38))
	MK.add(sh, MK.box(Vector3(0.66, 0.08, 0.1)), rust, Vector3(-0.12, 1.38, -0.38))
	MK.add(sh, MK.box(Vector3(0.66, 0.08, 0.1)), rust, Vector3(-0.12, 0.52, -0.38))
	MK.add(sh, MK.sphere(0.08, 5), iron, Vector3(-0.12, 0.95, -0.44))
	MK.add(sh, MK.box(Vector3(0.3, 0.2, 0.02)), moss, Vector3(0.0, 0.7, -0.43))
	return sh


## Balçık Kusan: kurbağa gibi çömelmiş ceset, şişkin gırtlak, sırtında balçık keseleri.
static func _spitter(b: Node3D, skin: StandardMaterial3D) -> void:
	var sludge := MK.mat(Color("4a5a22"))
	_legs(b, skin, 0.2, 0.1, 0.45)
	MK.add(b, MK.box(Vector3(0.55, 0.45, 0.55)), skin, Vector3(0, 0.8, 0.05), Vector3(-15, 0, 0))
	MK.add(b, MK.sphere(0.2, 6), skin, Vector3(0, 1.1, -0.2), Vector3.ZERO, Vector3(1.2, 0.9, 1))
	MK.add(b, MK.sphere(0.16, 6), MK.glow(Color(0.55, 0.85, 0.25), 0.8), Vector3(0, 0.92, -0.32), Vector3.ZERO, Vector3(1.2, 1, 1))
	for p in [Vector3(-0.2, 1.05, 0.25), Vector3(0.18, 1.1, 0.2), Vector3(0.0, 1.15, 0.35)]:
		MK.add(b, MK.sphere(0.13, 6), sludge, p)
	for x in [-0.32, 0.32]:
		MK.add(b, MK.box(Vector3(0.09, 0.5, 0.09)), skin, Vector3(x, 0.55, -0.2), Vector3(-20, 0, 0))


## Çan Bekçisi: dev, cüppeli ölü zangoç; sırtında batık kulenin çanı, elinde çan tokmağı.
static func _bell_warden(b: Node3D, skin: StandardMaterial3D) -> Node3D:
	var robe := MK.mat(Color("2f3a36"))
	var bronze := MK.mat(Color("7a6a3a"), 0.45)
	MK.add(b, MK.cyl(0.26, 0.45, 1.1, 8), robe, Vector3(0, 0.55, 0))
	MK.add(b, MK.box(Vector3(0.6, 0.5, 0.36)), robe, Vector3(0, 1.2, 0))
	MK.add(b, MK.sphere(0.17, 6), skin, Vector3(0, 1.5, -0.04))
	MK.add(b, MK.cone(0.24, 0.45, 6), robe, Vector3(0, 1.64, 0.0))
	for x in [-0.33, 0.33]:
		MK.add(b, MK.box(Vector3(0.1, 0.6, 0.1)), robe, Vector3(x, 1.1, -0.12), Vector3(30, 0, 0))
	# Tokmak
	MK.add(b, MK.box(Vector3(0.06, 0.9, 0.06)), MK.mat(Color("4a3825")), Vector3(0.38, 0.95, -0.42), Vector3(-30, 0, 0))
	MK.add(b, MK.sphere(0.14, 6), bronze, Vector3(0.38, 1.35, -0.65))
	var bell := Node3D.new()
	bell.add_to_group("no_bake")
	b.add_child(bell)
	MK.add(bell, MK.cyl(0.18, 0.42, 0.62, 10), bronze, Vector3(0, 1.75, 0.38))
	MK.add(bell, MK.sphere(0.18, 6), bronze, Vector3(0, 2.06, 0.38), Vector3.ZERO, Vector3(1, 0.6, 1))
	MK.add(bell, MK.cyl(0.43, 0.43, 0.05, 10), MK.mat(Color("5a6a4a")), Vector3(0, 1.45, 0.38))
	return bell

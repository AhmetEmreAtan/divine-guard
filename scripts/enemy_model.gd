extends RefCounted
## Kül Ovası düşmanlarının low-poly modelleri: iskelet savaşçı, iskelet okçu, kül devi, leş faresi,
## Kül Tazısı, Solgun Rahip, Mezar Bekçisi. Solgunluk yalnızca ölüleri kaldırır: hepsi kemik ya da çürük.
## Kemik parçaları ortak "bone" malzemesini kullanır (vurulunca beyaz yanıp söner, hazırlanırken parlar).
## Durağan parçalar MK.bake ile tek modele toplanır (WebGL için az sayıda nesne). Yüzü -Z'ye bakar.

const MK := preload("res://scripts/world/mesh_kit.gd")

const RUST := Color("8a5a3a")
const DARK := Color("3a3230")
const WOOD := Color("5a3b22")


static func build(kind: String, h: float, bone: StandardMaterial3D) -> Node3D:
	var root := Node3D.new()
	var s := h / 1.6  # modeller 1,6 m boya göre çizildi
	var body := Node3D.new()
	body.scale = Vector3.ONE * s
	root.add_child(body)
	match kind:
		"rat":
			_rat(body, bone)
		"hound":
			_hound(body, bone)
		"priest":
			_priest(body, bone)
		"archpriest":
			_priest(body, bone)
			# Başrahip: kemik taç ve omuzlarda kafatasları
			for k in 6:
				var a := TAU * k / 6.0
				MK.add(body, MK.cone(0.035, 0.2, 4), bone, Vector3(cos(a) * 0.13, 1.92, 0.05 + sin(a) * 0.13))
			for x in [-0.27, 0.27]:
				MK.add(body, MK.sphere(0.09, 5), bone, Vector3(x, 1.3, 0))
		_:
			_skeleton(body, bone, kind)
	MK.bake(body)
	# Bacak eklemleri ayrı ayrı birleştirilir (her biri tek model): yürürken salınabilsinler
	var legs: Array = []
	for c in body.get_children():
		if c.has_meta("leg_phase"):
			MK.bake(c)
			legs.append(c)
	root.set_meta("legs", legs)
	root.set_meta("body", body)
	root.set_meta("base_y", body.position.y)
	root.set_meta("gait", "glide" if kind in ["priest", "archpriest"] else ("scurry" if kind == "rat" else "walk"))
	# Gözler: parlayan köz (bake dışında kalsın diye ayrı)
	var eyes := Node3D.new()
	eyes.add_to_group("no_bake")
	body.add_child(eyes)
	var em := MK.glow(Color(1.0, 0.45, 0.15), 2.5)
	if kind == "rat":
		for x in [-0.07, 0.07]:
			MK.add(eyes, MK.sphere(0.035, 4), em, Vector3(x, 0.32, -0.62))
	elif kind == "hound":
		for x in [-0.07, 0.07]:
			MK.add(eyes, MK.sphere(0.04, 4), em, Vector3(x, 0.88, -0.78))
	elif kind == "priest" or kind == "archpriest":
		var pale := MK.glow(Color(0.45, 0.95, 0.7), 1.2)
		for x in [-0.06, 0.06]:
			MK.add(eyes, MK.sphere(0.04, 4), pale, Vector3(x, 1.5, -0.15))
		# Asanın ucundaki solgun fener
		MK.add(eyes, MK.sphere(0.11, 6), pale, Vector3(0.38, 1.88, -0.22))
	else:
		for x in [-0.07, 0.07]:
			MK.add(eyes, MK.sphere(0.045, 4), em, Vector3(x, 1.45, -0.16))
	return root


## Kalçadan dönen bacak eklemi. phase = adım evresindeki kayma (radyan).
static func _leg(b: Node3D, hip: Vector3, phase: float) -> Node3D:
	var leg := Node3D.new()
	leg.position = hip
	leg.add_to_group("no_bake")
	leg.set_meta("leg_phase", phase)
	b.add_child(leg)
	return leg


## Yürüme döngüsü (her kare enemy.gd çağırır). t = adım evresi, amount = 0 duruyor .. 1 tam hız.
## İskeletler ve tazı bacak salar; fare koşturur (hızlı titrek zıplama), rahipler süzülür (sallanma).
static func animate(model: Node3D, t: float, amount: float) -> void:
	var body: Node3D = model.get_meta("body")
	var base_y: float = model.get_meta("base_y")
	var gait: String = model.get_meta("gait")
	var s := sin(t)
	for leg in model.get_meta("legs"):
		(leg as Node3D).rotation.x = sin(t + float(leg.get_meta("leg_phase"))) * 0.55 * amount
	match gait:
		"walk":
			body.position.y = base_y + absf(s) * 0.06 * body.scale.y * amount
			body.rotation.z = s * 0.05 * amount
		"scurry":
			body.position.y = base_y + absf(sin(t * 2.0)) * 0.05 * amount
			body.rotation.y = s * 0.12 * amount
		"glide":
			body.position.y = base_y + (sin(t * 0.5) * 0.5 + 0.5) * 0.06 * amount
			body.rotation.z = sin(t * 0.5) * 0.06 * amount
			body.rotation.x = -0.08 * amount


static func _skeleton(b: Node3D, bone: StandardMaterial3D, kind: String) -> void:
	var dark := MK.mat(DARK)
	var big := kind == "brute" or kind == "boss"
	# Bacaklar (kalçadan dönen eklemler) ve leğen
	for x in [-0.12, 0.12]:
		var leg := _leg(b, Vector3(x, 0.64, 0), 0.0 if x < 0 else PI)
		MK.add(leg, MK.box(Vector3(0.08, 0.62, 0.08)), bone, Vector3(0, -0.32, 0))
		MK.add(leg, MK.box(Vector3(0.12, 0.06, 0.18)), bone, Vector3(0, -0.61, -0.04))
	MK.add(b, MK.box(Vector3(0.34, 0.1, 0.16)), bone, Vector3(0, 0.66, 0))
	# Omurga ve göğüs kafesi
	MK.add(b, MK.box(Vector3(0.07, 0.3, 0.07)), bone, Vector3(0, 0.82, 0.02))
	for i in 3:
		var w := 0.42 - i * 0.06
		MK.add(b, MK.box(Vector3(w, 0.05, 0.24)), bone, Vector3(0, 0.98 + i * 0.1, 0))
	# Omuzlar ve kollar
	MK.add(b, MK.box(Vector3(0.56, 0.07, 0.12)), bone, Vector3(0, 1.26, 0))
	for x in [-0.28, 0.28]:
		MK.add(b, MK.box(Vector3(0.07, 0.5, 0.07)), bone, Vector3(x, 1.0, -0.06), Vector3(15, 0, x * 25))
	# Kafatası ve çene
	MK.add(b, MK.sphere(0.17, 7), bone, Vector3(0, 1.46, 0))
	MK.add(b, MK.box(Vector3(0.2, 0.07, 0.16)), bone, Vector3(0, 1.32, -0.05))
	MK.add(b, MK.box(Vector3(0.2, 0.05, 0.04)), dark, Vector3(0, 1.36, -0.15))
	match kind:
		"archer":
			# Yay (sol el) ve sırtta sadak
			for i in 5:
				var t := (float(i) + 0.5) / 5.0 - 0.5
				MK.add(b, MK.box(Vector3(0.04, 0.2, 0.04)), MK.mat(WOOD), Vector3(-0.36, 1.0 + t * 0.9, -0.3 - 0.12 * (1.0 - pow(t * 2.0, 2))), Vector3(t * 60, 0, 0))
			MK.add(b, MK.box(Vector3(0.01, 0.9, 0.01)), MK.mat(Color("c9c0a8")), Vector3(-0.36, 1.0, -0.3))
			MK.add(b, MK.cyl(0.07, 0.07, 0.45, 6), MK.mat(Color("6b4a2f")), Vector3(0.1, 1.1, 0.2), Vector3(-15, 0, -20))
			# Kapüşon
			MK.add(b, MK.cone(0.22, 0.32, 6), MK.mat(Color("4a4238")), Vector3(0, 1.62, 0.03))
		"brute":
			# Paslı zırh plakaları ve kocaman tokmak
			MK.add(b, MK.box(Vector3(0.5, 0.34, 0.3)), MK.mat(RUST), Vector3(0, 1.06, 0))
			for x in [-0.32, 0.32]:
				MK.add(b, MK.sphere(0.13, 6), MK.mat(RUST), Vector3(x, 1.3, 0))
			MK.add(b, MK.box(Vector3(0.07, 0.8, 0.07)), MK.mat(WOOD), Vector3(0.36, 0.9, -0.3), Vector3(-30, 0, 0))
			MK.add(b, MK.box(Vector3(0.24, 0.3, 0.24)), dark, Vector3(0.36, 1.3, -0.55), Vector3(-30, 0, 0))
		"boss":
			# Mezar Bekçisi: taç, omuz dikenleri, mezar taşı kalkan ve kürek
			for k in 5:
				var a := TAU * k / 5.0
				MK.add(b, MK.cone(0.04, 0.16, 4), MK.mat(Color("b89a5a")), Vector3(cos(a) * 0.14, 1.64, sin(a) * 0.14))
			for x in [-0.3, 0.3]:
				MK.add(b, MK.cone(0.1, 0.32, 5), dark, Vector3(x, 1.38, 0), Vector3(0, 0, -x * 100))
			MK.add(b, MK.box(Vector3(0.45, 0.65, 0.1)), MK.mat(Color("6e6a66")), Vector3(-0.42, 0.95, -0.2))
			MK.add(b, MK.box(Vector3(0.06, 1.1, 0.06)), MK.mat(WOOD), Vector3(0.38, 0.95, -0.25), Vector3(-20, 0, 0))
			MK.add(b, MK.box(Vector3(0.22, 0.28, 0.04)), MK.mat(Color("5f5a52")), Vector3(0.38, 0.4, -0.05), Vector3(-20, 0, 0))
			# Pelerin
			MK.add(b, MK.box(Vector3(0.5, 0.9, 0.04)), MK.mat(Color("3a2c3f")), Vector3(0, 0.85, 0.18), Vector3(8, 0, 0))
		_:
			# İskelet savaşçı: paslı kılıç ve kırık kalkan
			MK.add(b, MK.box(Vector3(0.06, 0.6, 0.03)), MK.mat(RUST), Vector3(0.3, 0.92, -0.35), Vector3(-60, 0, 0))
			MK.add(b, MK.cyl(0.18, 0.18, 0.04, 8), MK.mat(Color("5a4a3a")), Vector3(-0.32, 0.95, -0.1), Vector3(90, 0, 15))


static func _rat(b: Node3D, bone: StandardMaterial3D) -> void:
	# Solgunluk'un şişirdiği kül faresi: alçak gövde, uzun kuyruk
	MK.add(b, MK.box(Vector3(0.36, 0.3, 0.7)), bone, Vector3(0, 0.25, 0))
	MK.add(b, MK.box(Vector3(0.24, 0.2, 0.26)), bone, Vector3(0, 0.3, -0.48))
	MK.add(b, MK.cone(0.06, 0.12, 4), MK.mat(Color("d89a9a")), Vector3(0, 0.27, -0.66), Vector3(-90, 0, 0))
	for x in [-0.1, 0.1]:
		MK.add(b, MK.sphere(0.06, 4), bone, Vector3(x, 0.44, -0.42))
	for p in [Vector3(-0.15, 0.08, -0.22), Vector3(0.15, 0.08, -0.22), Vector3(-0.15, 0.08, 0.22), Vector3(0.15, 0.08, 0.22)]:
		MK.add(b, MK.box(Vector3(0.07, 0.16, 0.07)), MK.mat(DARK), p)
	MK.add(b, MK.box(Vector3(0.04, 0.04, 0.6)), MK.mat(Color("8a7a6a")), Vector3(0, 0.22, 0.62), Vector3(15, 0, 0))
	# Leş faresi: böğründen çürümüş deri açılmış, kaburgalar görünüyor
	var rib := MK.mat(Color("ddd6c4"))
	for i in 3:
		for x in [-0.19, 0.19]:
			MK.add(b, MK.box(Vector3(0.03, 0.22, 0.04)), rib, Vector3(x, 0.26, -0.12 + i * 0.12))
	MK.add(b, MK.box(Vector3(0.1, 0.05, 0.3)), MK.mat(DARK), Vector3(0, 0.41, 0.1))


static func _hound(b: Node3D, bone: StandardMaterial3D) -> void:
	# Kül Tazısı: çıplak kemikli kurt, sırtında kül rengi yele parçaları, uzun kafatası
	var dark := MK.mat(DARK)
	var ash := MK.mat(Color("4a4440"))
	# Omurga ve leğen
	MK.add(b, MK.box(Vector3(0.08, 0.08, 1.0)), bone, Vector3(0, 0.72, 0.05), Vector3(-4, 0, 0))
	MK.add(b, MK.box(Vector3(0.3, 0.1, 0.18)), bone, Vector3(0, 0.66, 0.48))
	# Kaburgalar
	for i in 4:
		var z := -0.32 + i * 0.12
		var w := 0.38 - absf(i - 1.5) * 0.04
		for x in [-w / 2.0, w / 2.0]:
			MK.add(b, MK.box(Vector3(0.04, 0.3, 0.05)), bone, Vector3(x, 0.58, z), Vector3(0, 0, -signf(x) * 12))
	MK.add(b, MK.box(Vector3(0.14, 0.04, 0.4)), bone, Vector3(0, 0.44, -0.14))
	# Bacaklar (iki parçalı, arkalar kırık açılı)
	# Dört bacak ayrı eklem: çapraz çiftler birlikte adım atar (tırıs)
	for x in [-0.15, 0.15]:
		var fl := _leg(b, Vector3(x, 0.68, -0.3), 0.0 if x < 0 else PI)
		MK.add(fl, MK.box(Vector3(0.06, 0.34, 0.06)), bone, Vector3(0, -0.18, 0), Vector3(10, 0, 0))
		MK.add(fl, MK.box(Vector3(0.05, 0.34, 0.05)), bone, Vector3(0, -0.5, -0.04), Vector3(-6, 0, 0))
		MK.add(fl, MK.box(Vector3(0.08, 0.04, 0.12)), dark, Vector3(0, -0.66, -0.08))
		var bl := _leg(b, Vector3(x, 0.68, 0.46), PI if x < 0 else 0.0)
		MK.add(bl, MK.box(Vector3(0.06, 0.32, 0.06)), bone, Vector3(0, -0.16, 0), Vector3(-30, 0, 0))
		MK.add(bl, MK.box(Vector3(0.05, 0.32, 0.05)), bone, Vector3(0, -0.48, 0.04), Vector3(25, 0, 0))
		MK.add(bl, MK.box(Vector3(0.08, 0.04, 0.12)), dark, Vector3(0, -0.66, 0.1))
	# Boyun ve kafatası
	MK.add(b, MK.box(Vector3(0.08, 0.08, 0.3)), bone, Vector3(0, 0.8, -0.52), Vector3(30, 0, 0))
	MK.add(b, MK.box(Vector3(0.22, 0.18, 0.22)), bone, Vector3(0, 0.88, -0.7))
	MK.add(b, MK.box(Vector3(0.12, 0.09, 0.24)), bone, Vector3(0, 0.84, -0.88))
	MK.add(b, MK.box(Vector3(0.1, 0.05, 0.22)), bone, Vector3(0, 0.76, -0.85), Vector3(-12, 0, 0))
	MK.add(b, MK.box(Vector3(0.11, 0.03, 0.03)), dark, Vector3(0, 0.81, -0.98))
	for x in [-0.08, 0.08]:
		MK.add(b, MK.cone(0.05, 0.14, 4), bone, Vector3(x, 1.02, -0.66), Vector3(-15, 0, x * 120))
	# Sırtta kül yelesi ve kuyruk
	for i in 4:
		MK.add(b, MK.cone(0.06, 0.16, 4), ash, Vector3(0, 0.8, -0.35 + i * 0.16), Vector3(-30, 0, 0))
	for i in 3:
		MK.add(b, MK.box(Vector3(0.04, 0.04, 0.16)), bone, Vector3(0, 0.66 - i * 0.07, 0.62 + i * 0.13), Vector3(25 + i * 10, 0, 0))


static func _priest(b: Node3D, bone: StandardMaterial3D) -> void:
	# Solgun Rahip: yırtık koyu cüppe, kemik yaka, kapüşonlu kafatası, ucunda solgun fener olan asa
	var robe := MK.mat(Color("2f2a36"))
	var trim := MK.mat(Color("6c6878"))
	MK.add(b, MK.cone(0.42, 1.05, 7), robe, Vector3(0, 0.52, 0))
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		MK.add(b, MK.box(Vector3(0.14, 0.2, 0.04)), robe, Vector3(cos(a) * 0.38, 0.08, sin(a) * 0.38), Vector3(0, -rad_to_deg(a), 8))
	MK.add(b, MK.box(Vector3(0.4, 0.38, 0.26)), robe, Vector3(0, 1.08, 0))
	# Kemik yaka ve göğüste açık kaburgalar
	MK.add(b, MK.cyl(0.24, 0.26, 0.06, 7), bone, Vector3(0, 1.27, 0))
	for i in 2:
		MK.add(b, MK.box(Vector3(0.22 - i * 0.04, 0.04, 0.02)), bone, Vector3(0, 1.12 - i * 0.08, -0.14))
	MK.add(b, MK.box(Vector3(0.36, 0.04, 0.27)), trim, Vector3(0, 0.88, 0))
	# Kollar: sağ asayı tutar, sol öne uzanmış (büyü)
	MK.add(b, MK.box(Vector3(0.1, 0.42, 0.1)), robe, Vector3(0.28, 1.02, -0.1), Vector3(20, 0, 10))
	MK.add(b, MK.box(Vector3(0.1, 0.4, 0.1)), robe, Vector3(-0.28, 1.06, -0.2), Vector3(55, 0, -10))
	MK.add(b, MK.box(Vector3(0.06, 0.16, 0.06)), bone, Vector3(-0.3, 1.16, -0.42), Vector3(80, 0, 0))
	# Kafatası ve sivri kapüşon
	MK.add(b, MK.sphere(0.15, 7), bone, Vector3(0, 1.48, 0))
	MK.add(b, MK.box(Vector3(0.18, 0.05, 0.04)), MK.mat(DARK), Vector3(0, 1.4, -0.14))
	MK.add(b, MK.cone(0.24, 0.5, 6), robe, Vector3(0, 1.64, 0.05), Vector3(-10, 0, 0))
	# Asa: kemik sap, tepede kafes
	MK.add(b, MK.box(Vector3(0.05, 1.9, 0.05)), MK.mat(Color("9a927e")), Vector3(0.38, 0.95, -0.22))
	for k in 4:
		var a := TAU * k / 4.0
		MK.add(b, MK.box(Vector3(0.02, 0.24, 0.02)), dark_cage(), Vector3(0.38 + cos(a) * 0.12, 1.88, -0.22 + sin(a) * 0.12))


static func dark_cage() -> StandardMaterial3D:
	return MK.mat(DARK)

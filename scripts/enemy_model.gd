extends RefCounted
## Kül Ovası düşmanlarının low-poly modelleri: iskelet savaşçı, iskelet okçu, kül devi, fare, Mezar Bekçisi.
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
		_:
			_skeleton(body, bone, kind)
	MK.bake(body)
	# Gözler: parlayan köz (bake dışında kalsın diye ayrı)
	var eyes := Node3D.new()
	eyes.add_to_group("no_bake")
	body.add_child(eyes)
	var em := MK.glow(Color(1.0, 0.45, 0.15), 2.5)
	if kind == "rat":
		for x in [-0.07, 0.07]:
			MK.add(eyes, MK.sphere(0.035, 4), em, Vector3(x, 0.32, -0.62))
	else:
		for x in [-0.07, 0.07]:
			MK.add(eyes, MK.sphere(0.045, 4), em, Vector3(x, 1.45, -0.16))
	return root


static func _skeleton(b: Node3D, bone: StandardMaterial3D, kind: String) -> void:
	var dark := MK.mat(DARK)
	var big := kind == "brute" or kind == "boss"
	# Bacaklar ve leğen
	for x in [-0.12, 0.12]:
		MK.add(b, MK.box(Vector3(0.08, 0.62, 0.08)), bone, Vector3(x, 0.32, 0))
		MK.add(b, MK.box(Vector3(0.12, 0.06, 0.18)), bone, Vector3(x, 0.03, -0.04))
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
	MK.add(b, MK.box(Vector3(0.04, 0.04, 0.6)), MK.mat(Color("b07a7a")), Vector3(0, 0.22, 0.62), Vector3(15, 0, 0))

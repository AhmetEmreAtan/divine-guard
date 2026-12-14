extends RefCounted
## Alden'in low-poly 3D modeli: koddan, basit şekillerden kurulur.
## Aynı gövde dört ilahi yolda da kullanılır; sınıfa göre kıyafet rengi, başlık ve silah değişir.
## Kullanım: var model := CharacterModel.build("kutsal_savasci")  -> Node3D (yüzü -Z yönüne bakar)
## Tasarım kaynağı: karakter konsept sayfası (Alden + 4 ilahi yol).

const SKIN := Color("e8b08a")
const HAIR := Color("8a3b22")
const BOOT := Color("3a2a1f")
const RUST := Color("a0623a")
const WOOD := Color("6b4a2f")
const STEEL := Color("c9ccd3")
const HIP_Y := 0.54

## Sınıf görünümleri. "alden" = yol seçilmeden önceki köylü hâli.
const LOOKS := {
	"alden": {
		"main": Color("8a6a4f"), "cloth": Color("c9a27e"), "pants": Color("5b4636"),
		"cape": Color("7d4e35"), "accent": Color("f2c14e"), "weapon": "rust", "head": "band",
		"band": Color("c9a27e"),
	},
	"kutsal_savasci": {
		"main": Color("b8b2a6"), "cloth": Color("f3e3c0"), "pants": Color("5b4636"),
		"cape": Color("c9452e"), "accent": Color("ffc93c"), "weapon": "sword_shield", "head": "band",
		"band": Color("c9452e"), "pads": true,
	},
	"isik_buyucusu": {
		"main": Color("2f4a7a"), "cloth": Color("e8eef8"), "pants": Color("2f3e5c"),
		"cape": Color("2f4a7a"), "accent": Color("7fb8ff"), "weapon": "staff", "head": "hood",
		"robe": true,
	},
	"isik_okcusu": {
		"main": Color("4f6b3a"), "cloth": Color("d9c9a0"), "pants": Color("4a3a2a"),
		"cape": Color("3f5a30"), "accent": Color("7fe08a"), "weapon": "bow", "head": "hood_down",
	},
	"ilahi_yargic": {
		"main": Color("3a2c3f"), "cloth": Color("5a4762"), "pants": Color("2b2230"),
		"cape": Color("e9e1d6"), "accent": Color("d49bff"), "weapon": "daggers", "head": "mask",
		"ribbons": true,
	},
}


static func build(class_id: String) -> Node3D:
	var look: Dictionary = LOOKS.get(class_id, LOOKS["alden"])
	var root := Node3D.new()
	root.name = "AldenModel"
	var acc: Color = look["accent"]
	var robe: bool = look.get("robe", false)

	# Yerdeki sınıf halkası: kuş bakışında karakteri kalabalıkta bulmayı kolaylaştırır
	var ring := TorusMesh.new()
	ring.inner_radius = 0.5
	ring.outer_radius = 0.58
	ring.rings = 24
	ring.ring_segments = 4
	_add(root, ring, _glow(acc, 0.8), Vector3(0, 0.02, 0))

	# Bacaklar ve çizmeler (cüppede gizli)
	# Kalçadan dönen eklemler (LegL / LegR): yürüme animasyonu bunları salındırır (animate_walk).
	if not robe:
		for side in [["LegL", -0.11], ["LegR", 0.11]]:
			var leg := Node3D.new()
			leg.name = side[0]
			leg.position = Vector3(side[1], HIP_Y, 0)
			root.add_child(leg)
			_add(leg, _box(0.15, 0.42, 0.17), _mat(look["pants"]), Vector3(0, 0.33 - HIP_Y, 0))
			_add(leg, _box(0.19, 0.16, 0.26), _mat(BOOT), Vector3(0, 0.08 - HIP_Y, -0.03))

	# Gövde
	if robe:
		var r := CylinderMesh.new()
		r.top_radius = 0.25
		r.bottom_radius = 0.42
		r.height = 1.0
		r.radial_segments = 8
		_add(root, r, _mat(look["main"]), Vector3(0, 0.52, 0))
		_add(root, _box(0.18, 0.9, 0.04), _mat(look["cloth"]), Vector3(0, 0.5, -0.31), Vector3(-12, 0, 0))
	else:
		var t := CylinderMesh.new()
		t.top_radius = 0.28
		t.bottom_radius = 0.22
		t.height = 0.52
		t.radial_segments = 7
		_add(root, t, _mat(look["main"]), Vector3(0, 0.8, 0))
		# Ön panel: köylü gömleği / tabar
		_add(root, _box(0.2, 0.5 if class_id == "kutsal_savasci" else 0.42, 0.03), _mat(look["cloth"]), Vector3(0, 0.76, -0.25))
	var belt := CylinderMesh.new()
	belt.top_radius = 0.25
	belt.bottom_radius = 0.25
	belt.height = 0.07
	belt.radial_segments = 7
	_add(root, belt, _mat(Color("4a3424")), Vector3(0, 0.58, 0))

	# Pelerin (sırtta) ve Aurel'in güneş mührü: sırtta büyük, göğüste küçük
	if not robe:
		_add(root, _box(0.52, 0.78, 0.04), _mat(look["cape"]), Vector3(0, 0.68, 0.27), Vector3(10, 0, 0))
	_add_sigil(root, acc, Vector3(0, 0.85, 0.32 if not robe else 0.3), 0.1)
	_add_sigil(root, acc, Vector3(0, 0.88, -0.27), 0.055)

	if look.get("ribbons", false):
		for x in [-0.15, 0.15]:
			_add(root, _box(0.06, 0.6, 0.02), _mat(look["cape"]), Vector3(x, 0.4, 0.35), Vector3(35, 0, x * 60))

	# Omuzluklar
	if look.get("pads", false):
		for x in [-0.33, 0.33]:
			var p := SphereMesh.new()
			p.radius = 0.16
			p.height = 0.2
			p.radial_segments = 8
			p.rings = 3
			_add(root, p, _mat(Color("9a958c")), Vector3(x, 1.04, 0))

	# Kollar ve eller: omuzdan dönen eklemler (ArmR / ArmL), vuruş animasyonları bunları döndürür.
	# Kol aşağı sarkar; eklemin X dönüşü +90° iken kol tam öne uzanır.
	for side in [["ArmL", -0.34], ["ArmR", 0.34]]:
		var arm := Node3D.new()
		arm.name = side[0]
		arm.position = Vector3(side[1], 1.03, 0)
		root.add_child(arm)
		_add(arm, _box(0.13, 0.46, 0.14), _mat(look["main"]), Vector3(0, -0.21, 0))
		_add(arm, _sphere(0.075), _mat(SKIN), Vector3(0, -0.48, -0.02))

	_add_head(root, look)
	_add_weapon(root, look, class_id)
	return root


## Yürüme döngüsü: bacaklar karşılıklı salınır, kollar ters yönde sallanır, gövde adım başına zıplar.
## phase = adım evresi (radyan, hıza göre artar), amount = 0 (duruyor) .. 1 (tam koşu).
## swing_arms = false iken kollara dokunulmaz (vuruş/yetenek animasyonu sürüyor).
static func animate_walk(model: Node3D, phase: float, amount: float, swing_arms := true) -> void:
	var s := sin(phase)
	for leg_name in ["LegL", "LegR"]:
		var leg := model.get_node_or_null(leg_name) as Node3D
		if leg:
			leg.rotation.x = s * 0.6 * amount * (1.0 if leg_name == "LegL" else -1.0)
	if swing_arms:
		for arm_name in ["ArmL", "ArmR"]:
			var arm := model.get_node_or_null(arm_name) as Node3D
			if arm:
				arm.rotation.x = -s * 0.42 * amount * (1.0 if arm_name == "ArmL" else -1.0)
				arm.rotation.z = 0.0
	var head := model.get_node_or_null("Head") as Node3D
	if head:
		head.rotation.z = sin(phase * 0.5) * 0.03 * amount


## Okçunun yay kirişini çeker: amount 0 (gevşek) .. 1 (tam gerili). Çentikteki ok yalnızca çekerken görünür.
static func set_bow_draw(model: Node3D, amount: float) -> void:
	var bow := model.get_node_or_null("ArmL/Bow") as Node3D
	if bow:
		set_bow_node_draw(bow, amount)


## Yay düğümünün kirişini çeker (0..1). meta "half": kirişin yarı boyu (yaya göre değişir),
## meta "crossbow": arbalette kiriş oynamaz, cıvata hep yuvasında görünür.
static func set_bow_node_draw(bow: Node3D, amount: float) -> void:
	if bow.get_meta("crossbow", false):
		return
	var half: float = bow.get_meta("half", 0.345)
	var z := 0.38 * amount  # kiriş okçuya doğru (+Z) gelir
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

static func _add_head(root: Node3D, look: Dictionary) -> void:
	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 1.3
	root.add_child(head)
	_add(head, _sphere(0.27), _mat(SKIN), Vector3.ZERO)
	for x in [-0.09, 0.09]:
		_add(head, _box(0.05, 0.08, 0.03), _mat(Color("2b1d17")), Vector3(x, 0.02, -0.255))
	var kind: String = look["head"]
	if kind == "hood":
		var h := SphereMesh.new()
		h.radius = 0.33
		h.height = 0.66
		h.radial_segments = 8
		h.rings = 5
		var hm := _add(head, h, _mat(look["main"]), Vector3(0, 0.04, 0.1))
		hm.scale = Vector3(1.0, 1.05, 0.95)
		var peak := PrismMesh.new()
		peak.size = Vector3(0.22, 0.22, 0.22)
		_add(head, peak, _mat(look["main"]), Vector3(0, 0.38, 0.12), Vector3(-25, 0, 0))
		return
	# Saç: dağınık kızıl kahve, üstte birkaç diken
	var hair := SphereMesh.new()
	hair.radius = 0.29
	hair.height = 0.4
	hair.radial_segments = 9
	hair.rings = 4
	_add(head, hair, _mat(HAIR), Vector3(0, 0.12, 0.03))
	for i in 5:
		var spike := PrismMesh.new()
		spike.size = Vector3(0.14, 0.16, 0.14)
		var a := deg_to_rad(-60 + i * 30)
		_add(head, spike, _mat(HAIR), Vector3(sin(a) * 0.17, 0.3, cos(a) * 0.1 + 0.04), Vector3(0, 0, -rad_to_deg(a) * 0.5))
	if kind == "band":
		var b := CylinderMesh.new()
		b.top_radius = 0.285
		b.bottom_radius = 0.285
		b.height = 0.05
		b.radial_segments = 10
		_add(head, b, _mat(look["band"]), Vector3(0, 0.1, 0))
	elif kind == "mask":
		_add(head, _box(0.52, 0.16, 0.32), _mat(look["cloth"]), Vector3(0, -0.11, -0.13))
	elif kind == "hood_down":
		var c := TorusMesh.new()
		c.inner_radius = 0.18
		c.outer_radius = 0.3
		c.rings = 8
		c.ring_segments = 5
		_add(head, c, _mat(look["cape"]), Vector3(0, -0.26, 0.05))


static func _add_weapon(root: Node3D, look: Dictionary, class_id: String) -> void:
	var acc: Color = look["accent"]
	var w: String = look["weapon"]
	var arm_r: Node3D = root.get_node("ArmR")
	var arm_l: Node3D = root.get_node("ArmL")
	var hand := Vector3(0, -0.48, -0.02)  # el, kol ekleminin yerel uzayında
	if w == "rust" or w == "sword_shield":
		# Kılıç ele bağlı: kol aşağıdayken namlu öne ve hafif aşağı bakar
		var s := _dawn_tooth(acc)
		s.position = hand
		s.rotation_degrees = Vector3(-100, 0, 0)
		arm_r.add_child(s)
	else:
		# Şafak Dişi her yolda sırtta, kınında taşınır
		var back := _dawn_tooth(acc)
		back.position = Vector3(0.05, 0.85, 0.33)
		back.rotation_degrees = Vector3(0, 0, 145)
		back.scale = Vector3.ONE * 0.8
		root.add_child(back)
	match w:
		"sword_shield":
			var shield := Node3D.new()
			shield.name = "Shield"
			shield.position = Vector3(-0.47, 0.75, -0.05)
			shield.rotation_degrees = Vector3(0, 0, 90)
			root.add_child(shield)
			_add(shield, _cyl(0.33, 0.05, 10), _mat(Color("5f5a52")), Vector3.ZERO)
			_add(shield, _cyl(0.29, 0.07, 10), _mat(Color("8b5a2b")), Vector3.ZERO)
			_add(shield, _cyl(0.08, 0.1, 8), _glow(acc, 1.2), Vector3(0, -0.03, 0))
		"staff":
			# Oyunda player.equip_weapon bunu kaldırıp seçilen asayı sağ ele verir (scripts/mage_weapons.gd)
			var staff := Node3D.new()
			staff.name = "Staff"
			staff.position = Vector3(0.42, 0, -0.05)
			root.add_child(staff)
			_add(staff, _cyl(0.03, 1.9, 6), _mat(WOOD), Vector3(0, 0.95, 0))
			var crystal := SphereMesh.new()
			crystal.radius = 0.11
			crystal.height = 0.3
			crystal.radial_segments = 4
			crystal.rings = 2
			_add(staff, crystal, _glow(acc, 2.0), Vector3(0, 1.98, 0))
			var cage := TorusMesh.new()
			cage.inner_radius = 0.12
			cage.outer_radius = 0.15
			cage.rings = 10
			cage.ring_segments = 4
			_add(staff, cage, _mat(Color("c8d0dc")), Vector3(0, 1.98, 0), Vector3(90, 0, 0))
		"bow":
			# Yay sol elde: kol aşağıdayken yay kolun yanında dik durur; atışta kol öne kalkar,
			# yay -90° döner ve dik olur. Kiriş iki parça + çentikteki ok (set_bow_draw ile çekilir).
			var bow := Node3D.new()
			bow.name = "Bow"
			bow.position = hand + Vector3(-0.07, 0, 0)
			arm_l.add_child(bow)
			var n := 8
			for i in n:
				var t := (float(i) + 0.5) / n - 0.5
				var y := t * 1.4
				var z := -0.25 * (1.0 - pow(t * 2.0, 2))
				var seg := _add(bow, _box(0.05, 0.2, 0.05), _mat(Color("5a3b22")), Vector3(0, y, z))
				seg.rotation_degrees.x = t * 2.0 * 35.0
			_add(bow, _box(0.06, 0.16, 0.07), _mat(Color("c9b08a")), Vector3(0, 0, -0.24))  # tutamak
			var string_mat := _glow(acc, 1.5)
			for nm in ["StrTop", "StrBot"]:
				var sm := _add(bow, _box(0.012, 0.69, 0.012), string_mat, Vector3.ZERO)
				sm.name = nm
			var arrow := Node3D.new()
			arrow.name = "Nocked"
			arrow.visible = false
			bow.add_child(arrow)
			_add(arrow, _box(0.025, 0.025, 0.8), _mat(Color("8a6a3e")), Vector3.ZERO)
			var head := PrismMesh.new()
			head.size = Vector3(0.07, 0.12, 0.02)
			_add(arrow, head, _glow(acc, 1.6), Vector3(0, 0, -0.44), Vector3(-90, 0, 0))
			set_bow_draw(root, 0.0)
			# Ok kılıfı
			_add(root, _cyl(0.08, 0.5, 6), _mat(Color("7a5634")), Vector3(0.15, 0.95, 0.32), Vector3(-15, 0, -20))
			for i in 3:
				_add(root, _box(0.03, 0.1, 0.03), _glow(acc, 1.2), Vector3(0.22 + i * 0.03, 1.22, 0.38))
		"daggers":
			for arm in [arm_r, arm_l]:
				var d := Node3D.new()
				d.name = "Weapon"  # player.equip_weapon seçilen hançerlerle değiştirir
				d.position = hand
				d.rotation_degrees = Vector3(-100, 0, 0)
				arm.add_child(d)
				_add(d, _box(0.05, 0.08, 0.06), _mat(WOOD), Vector3(0, 0, 0))
				var blade := PrismMesh.new()
				blade.size = Vector3(0.07, 0.36, 0.02)
				_add(d, blade, _mat(STEEL), Vector3(0, 0.22, 0))
				_add(d, _box(0.01, 0.3, 0.025), _glow(acc, 1.5), Vector3(0.03, 0.2, 0))


## Şafak Dişi: Seren'in paslı kılıcı. Namlusunun çatlaklarından altın ışık sızar.
static func _dawn_tooth(acc: Color) -> Node3D:
	var s := Node3D.new()
	s.name = "DawnTooth"
	_add(s, _box(0.04, 0.16, 0.04), _mat(Color("d9c9a0")), Vector3(0, 0.0, 0))
	_add(s, _box(0.26, 0.05, 0.06), _mat(Color("5a3b22")), Vector3(0, 0.1, 0))
	_add(s, _box(0.11, 0.85, 0.03), _mat(RUST), Vector3(0, 0.55, 0))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.11, 0.12, 0.03)
	_add(s, tip, _mat(RUST), Vector3(0, 1.03, 0))
	_add(s, _box(0.015, 0.6, 0.03), _glow(Color("ffc93c"), 1.6), Vector3(0.01, 0.5, 0))
	return s


static func _add_sigil(root: Node3D, acc: Color, pos: Vector3, r: float) -> void:
	var m := _add(root, _cyl(r, 0.02, 8), _glow(acc, 2.0), pos)
	m.rotation_degrees.x = 90


# --- Yardımcılar ---

static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	return s


static func _cyl(r: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	return c


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


static func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy * 0.5
	return m

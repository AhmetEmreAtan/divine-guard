extends RefCounted
## Kutsal Savaşçı silahları: veriler, nasıl elde edildikleri ve 3D modelleri.
## build(id) -> Node3D: kabza orijinde, silah +Y yönüne uzanır (Şafak Dişi ile aynı düzen).
## Oyuncu mantığı player.gd (equip_weapon, owned_weapons), satın alma/kuşanma ui/weapon_panel.gd.

const CM := preload("res://scripts/character_model.gd")

const GOLD := Color("ffc93c")
const IRON := Color("7d7f86")
const STEEL := Color("c9ccd3")
const WOOD := Color("6b4a2f")
const LEATHER := Color("d9c9a0")

## Silah tablosu (T: sayılar taslak, denge için yalnızca burayı değiştir).
## dmg: hasar çarpanı, speed: vuruş hızı çarpanı (süreler buna bölünür), reach: menzil (m),
## arc: kombo/sert vuruş açısı (boşsa sınıfın değeri), shield: kalkan taşınır mı,
## style: vuruş animasyonu, special: özel etki (player.gd _weapon_special),
## source: start / shop (Mira, cost Kül özü) / dungeon (zindan sandığı) / story (köylü verir, Ocak seviyesinde)
const WEAPONS := {
	"safak_disi": {"name": "Şafak Dişi", "kind": "Kılıç", "dmg": 1.0, "speed": 1.0, "reach": 2.6, "shield": true,
		"style": "sword", "special": "", "source": "start",
		"desc": "Seren'in paslı kılıcı. Dengeli, kalkanla."},
	"safak_disi_arinmis": {"name": "Arınmış Şafak Dişi", "kind": "Kılıç", "dmg": 1.35, "speed": 1.05, "reach": 2.8, "shield": true,
		"style": "sword", "special": "wave", "source": "shop", "cost": 120,
		"desc": "Pası Ocak ateşinde dökülmüş hâli. 3. kombo vuruşu ışık dalgası fırlatır."},
	"muhafiz_gurzu": {"name": "Muhafız Gürzü", "kind": "Gürz", "dmg": 1.3, "speed": 0.8, "reach": 2.3, "shield": true,
		"style": "mace", "special": "stun", "source": "shop", "cost": 70,
		"desc": "Ağır ve yavaş. Sert vuruş düşmanı 1 sn sersemletir."},
	"kul_baltasi": {"name": "Kül Baltası", "kind": "Balta", "dmg": 1.2, "speed": 0.9, "reach": 2.5, "shield": true,
		"style": "axe", "special": "burn", "source": "shop", "cost": 80,
		"desc": "Kül Ovası demircisinin işi. Vuruşlar 3 sn yanma bırakır."},
	"gunes_mizragi": {"name": "Güneş Mızrağı", "kind": "Mızrak", "dmg": 1.1, "speed": 1.0, "reach": 3.6, "shield": true,
		"arc": [55.0, 70.0], "style": "spear", "special": "", "source": "shop", "cost": 95,
		"desc": "Uzun menzil, dar açı. Kombo öne doğru delici dürtüşler."},
	"seren_cekici": {"name": "Seren'in Savaş Çekici", "kind": "İki elli çekiç", "dmg": 1.8, "speed": 0.65, "reach": 2.8, "shield": false,
		"style": "hammer", "special": "shock", "source": "dungeon", "dungeon": "unutulmus_mahzen",
		"desc": "Kalkansız, iki elle. Sert vuruş yerde şok halkası açar."},
	"aurel_isini": {"name": "Aurel'in Işını", "kind": "Efsanevi kılıç", "dmg": 1.6, "speed": 1.15, "reach": 3.0, "shield": true,
		"style": "light", "special": "spirit", "source": "dungeon", "dungeon": "kovuk_agaci",
		"desc": "Saf ışıktan namlu. Ruh düşmanlarına +%50 hasar, 3. kombo ışık dalgası."},
	"elara_yemini": {"name": "Elara'nın Yemini", "kind": "Zincirli topuz", "dmg": 1.25, "speed": 0.9, "reach": 2.9, "shield": true,
		"arc": [150.0, 200.0], "style": "flail", "special": "heal", "source": "story", "giver": "elara", "hearth": 3,
		"desc": "Elara'nın muhafız yemini ettiği gün taşıdığı topuz. 3. kombo isabet başına 3 can verir."},
	"bram_tirpani": {"name": "Bram'ın Hasat Tırpanı", "kind": "İki elli tırpan", "dmg": 1.4, "speed": 0.8, "reach": 3.2, "shield": false,
		"arc": [200.0, 300.0], "style": "scythe", "special": "reap", "source": "story", "giver": "bram", "hearth": 4,
		"desc": "Bram'ın tarlasından, Aurel'in ışığıyla kutsanmış. Çok geniş biçer, sert vuruş düşmanları çeker."},
}
const ORDER := ["safak_disi", "safak_disi_arinmis", "muhafiz_gurzu", "kul_baltasi", "gunes_mizragi",
	"elara_yemini", "bram_tirpani", "seren_cekici", "aurel_isini"]

## Köylünün silahı verirken söylediği söz.
const GIFT_LINES := {
	"elara_yemini": "Bunu Seren'in yanında muhafız olduğum gün taşırdım. Artık benim değil, Ocak'ın. Al, Alden.",
	"bram_tirpani": "Tarlada ot biçerdim, sis geldi, tarla kalmadı. Elara kutsadı bunu. Sen daha iyi biçersin.",
}


static func info(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS["safak_disi"])


## Elde etme yolunu anlatan kısa metin.
static func source_text(id: String) -> String:
	var w := info(id)
	match w["source"]:
		"shop":
			return "Demirci Mira'dan %d Kül özü" % w["cost"]
		"dungeon":
			return "Zindan ödülü: %s" % ("Unutulmuş Mahzen" if w["dungeon"] == "unutulmus_mahzen" else "Kovuk Ağacı")
		"story":
			return "%s verir (Ocak Sv %d)" % ["Rahibe Elara" if w["giver"] == "elara" else "Bram", w["hearth"]]
	return "Başlangıç silahı"




static func build(id: String) -> Node3D:
	var n := _build(id)
	n.name = "Weapon"
	return n


static func _build(id: String) -> Node3D:
	match id:
		"safak_disi":
			return CM._dawn_tooth(GOLD)
		"safak_disi_arinmis":
			return _purified()
		"muhafiz_gurzu":
			return _mace()
		"kul_baltasi":
			return _axe()
		"gunes_mizragi":
			return _spear()
		"seren_cekici":
			return _hammer()
		"aurel_isini":
			return _light_blade()
		"elara_yemini":
			return _flail()
		"bram_tirpani":
			return _scythe()
	return CM._dawn_tooth(GOLD)


static func _grip(n: Node3D, length := 0.18, col := LEATHER) -> void:
	CM._add(n, CM._box(0.045, length, 0.045), CM._mat(col), Vector3(0, 0, 0))
	CM._add(n, CM._sphere(0.04), CM._mat(GOLD.darkened(0.3)), Vector3(0, -length / 2 - 0.03, 0))


static func _purified() -> Node3D:
	var n := Node3D.new()
	_grip(n)
	# Güneş kulplu balçak
	CM._add(n, CM._box(0.32, 0.05, 0.06), CM._mat(GOLD.darkened(0.15)), Vector3(0, 0.11, 0))
	var disc := CM._add(n, CM._cyl(0.07, 0.03, 10), CM._glow(GOLD, 1.5), Vector3(0, 0.11, 0))
	disc.rotation_degrees.x = 90
	CM._add(n, CM._box(0.11, 0.95, 0.025), CM._mat(STEEL), Vector3(0, 0.62, 0))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.11, 0.14, 0.025)
	CM._add(n, tip, CM._mat(STEEL), Vector3(0, 1.16, 0))
	# Namlu ortasında altın oluk
	CM._add(n, CM._box(0.025, 0.85, 0.03), CM._glow(GOLD, 1.8), Vector3(0, 0.6, 0))
	return n


static func _mace() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.2)
	CM._add(n, CM._cyl(0.035, 0.6, 6), CM._mat(WOOD), Vector3(0, 0.38, 0))
	CM._add(n, CM._cyl(0.05, 0.05, 8), CM._mat(GOLD.darkened(0.2)), Vector3(0, 0.66, 0))
	CM._add(n, CM._sphere(0.11), CM._mat(IRON), Vector3(0, 0.8, 0))
	# Altı kanatlı demir baş
	for k in 6:
		var f := CM._add(n, CM._box(0.03, 0.22, 0.1), CM._mat(IRON.lightened(0.15)), Vector3(0, 0.8, 0))
		f.rotation_degrees.y = k * 60
		f.position += Vector3(sin(deg_to_rad(k * 60)), 0, cos(deg_to_rad(k * 60))) * 0.1
	CM._add(n, CM._sphere(0.035), CM._glow(GOLD, 1.5), Vector3(0, 0.95, 0))
	return n


static func _axe() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.2, Color("4a3424"))
	CM._add(n, CM._cyl(0.032, 0.75, 6), CM._mat(Color("3a2a1f")), Vector3(0, 0.45, 0))
	# Hilal biçimli ağız: üst üste kutular, kenarında kor ışığı
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.72, 0)
	n.add_child(head)
	CM._add(head, CM._box(0.1, 0.16, 0.05), CM._mat(Color("4b4b50")), Vector3(0.05, 0, 0))
	CM._add(head, CM._box(0.16, 0.3, 0.035), CM._mat(Color("5c5c62")), Vector3(0.17, 0, 0))
	CM._add(head, CM._box(0.06, 0.38, 0.03), CM._mat(Color("6c6c72")), Vector3(0.27, 0, 0))
	CM._add(head, CM._box(0.02, 0.36, 0.035), CM._glow(Color("ff7a2e"), 2.0), Vector3(0.305, 0, 0))
	CM._add(head, CM._box(0.06, 0.06, 0.04), CM._mat(Color("4b4b50")), Vector3(-0.06, 0, 0))
	return n


static func _spear() -> Node3D:
	var n := Node3D.new()
	CM._add(n, CM._cyl(0.03, 1.7, 6), CM._mat(WOOD.lightened(0.1)), Vector3(0, 0.45, 0))
	CM._add(n, CM._box(0.05, 0.22, 0.05), CM._mat(LEATHER), Vector3(0, 0.0, 0))
	# Güneş halkası ve yaprak uç
	var ring := TorusMesh.new()
	ring.inner_radius = 0.07
	ring.outer_radius = 0.1
	ring.rings = 12
	ring.ring_segments = 4
	var r := CM._add(n, ring, CM._glow(GOLD, 1.4), Vector3(0, 1.32, 0))
	r.rotation_degrees.x = 90
	var blade := SphereMesh.new()
	blade.radius = 0.07
	blade.height = 0.42
	blade.radial_segments = 4
	blade.rings = 3
	var b := CM._add(n, blade, CM._mat(STEEL), Vector3(0, 1.52, 0))
	b.scale = Vector3(1, 1, 0.35)
	CM._add(n, CM._box(0.015, 0.34, 0.03), CM._glow(GOLD, 1.6), Vector3(0, 1.52, 0))
	# Kırmızı kurdele
	CM._add(n, CM._box(0.05, 0.25, 0.01), CM._mat(Color("c9452e")), Vector3(0.05, 1.2, 0), Vector3(0, 0, -20))
	return n


static func _hammer() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.35)
	CM._add(n, CM._cyl(0.035, 0.95, 6), CM._mat(WOOD), Vector3(0, 0.55, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 1.08, 0)
	n.add_child(head)
	CM._add(head, CM._box(0.42, 0.22, 0.22), CM._mat(IRON), Vector3(0.05, 0, 0))
	CM._add(head, CM._box(0.08, 0.26, 0.26), CM._mat(GOLD.darkened(0.25)), Vector3(0.05, 0, 0))
	var sun := CM._add(head, CM._cyl(0.075, 0.02, 10), CM._glow(GOLD, 1.8), Vector3(0.05, 0, 0.12))
	sun.rotation_degrees.x = 90
	var spike := PrismMesh.new()
	spike.size = Vector3(0.12, 0.2, 0.08)
	CM._add(head, spike, CM._mat(IRON.lightened(0.2)), Vector3(-0.25, 0, 0), Vector3(0, 0, 90))
	CM._add(head, CM._box(0.2, 0.05, 0.05), CM._mat(IRON.lightened(0.1)), Vector3(0.05, 0.14, 0))
	return n


static func _light_blade() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.18, Color("f3e3c0"))
	# Kanat biçimli balçak
	for side in [-1, 1]:
		CM._add(n, CM._box(0.18, 0.05, 0.05), CM._mat(GOLD), Vector3(side * 0.1, 0.12, 0), Vector3(0, 0, side * 20))
	var core := CM._add(n, CM._box(0.06, 1.05, 0.03), CM._glow(Color("fff4c8"), 3.0), Vector3(0, 0.68, 0))
	var halo_m := CM._glow(Color(1.0, 0.85, 0.4, 1.0), 1.2)
	halo_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_m.albedo_color.a = 0.35
	CM._add(n, CM._box(0.14, 1.12, 0.05), halo_m, Vector3(0, 0.68, 0))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.14, 0.18, 0.04)
	CM._add(n, tip, CM._glow(Color("fff4c8"), 3.0), Vector3(0, 1.32, 0))
	# Namlunun etrafında süzülen üç rün halkası
	for i in 3:
		var t := TorusMesh.new()
		t.inner_radius = 0.1
		t.outer_radius = 0.12
		t.rings = 14
		t.ring_segments = 3
		CM._add(n, t, CM._glow(GOLD, 1.5), Vector3(0, 0.4 + i * 0.32, 0))
	return core.get_parent() as Node3D


static func _flail() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.22, Color("e8e0cc"))
	CM._add(n, CM._cyl(0.04, 0.3, 6), CM._mat(Color("d9a63c")), Vector3(0, 0.25, 0))
	CM._add(n, CM._sphere(0.05), CM._mat(GOLD), Vector3(0, 0.42, 0))
	# Zincir halkaları ve güneş topu
	for i in 5:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.025
		ring.outer_radius = 0.045
		ring.rings = 8
		ring.ring_segments = 4
		var r := CM._add(n, ring, CM._mat(IRON.lightened(0.2)), Vector3(0, 0.5 + i * 0.07, 0))
		r.rotation_degrees = Vector3(90 if i % 2 == 0 else 0, 0, 0)
	CM._add(n, CM._sphere(0.14), CM._mat(Color("e8e0cc")), Vector3(0, 0.98, 0))
	for k in 8:
		var a := TAU * k / 8.0
		var sp := PrismMesh.new()
		sp.size = Vector3(0.06, 0.1, 0.06)
		var m := CM._add(n, sp, CM._mat(GOLD), Vector3(0, 0.98, 0) + Vector3(cos(a), sin(a), 0) * 0.15)
		m.rotation.z = a - PI / 2
	CM._add(n, CM._sphere(0.06), CM._glow(GOLD, 2.0), Vector3(0, 0.98, -0.12))
	return n


static func _scythe() -> Node3D:
	var n := Node3D.new()
	_grip(n, 0.3)
	CM._add(n, CM._cyl(0.032, 1.3, 6), CM._mat(WOOD.lightened(0.15)), Vector3(0, 0.6, 0))
	# Orta tutamak
	CM._add(n, CM._box(0.16, 0.04, 0.04), CM._mat(WOOD), Vector3(0.06, 0.55, 0), Vector3(0, 0, 10))
	# Kavisli ağız: uçtan yana doğru incelen kutular
	var head := Node3D.new()
	head.position = Vector3(0, 1.22, 0)
	n.add_child(head)
	for i in 6:
		var t := float(i) / 5.0
		var seg := CM._add(head, CM._box(0.14, 0.05 - t * 0.025, 0.02), CM._mat(STEEL), Vector3(-0.07 - i * 0.12, -t * t * 0.22, 0))
		seg.rotation_degrees.z = -t * 35.0
	CM._add(head, CM._box(0.7, 0.012, 0.025), CM._glow(GOLD, 1.6), Vector3(-0.36, -0.06, 0), Vector3(0, 0, -14))
	CM._add(head, CM._box(0.08, 0.1, 0.05), CM._mat(IRON), Vector3(0, 0, 0))
	return n

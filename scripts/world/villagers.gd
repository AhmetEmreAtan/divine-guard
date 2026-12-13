extends Node3D
## Ocak Köyü'nün insanları: Rahibe Elara, demirci Mira, ahır ustası Bram, tüccar Fenn ve yetim Tobi.
## Her biri koddan kurulan basit bir figür (bake ile tek model) ve başının üstünde adı.
## Konuşma metinleri Ocak seviyesine göre değişir. Metinler taslak (T).
## main.gd: nearest(pos) ile yakındaki köylüyü bulur, next_line(id) ile sıradaki repliği alır.

const MK := preload("res://scripts/world/mesh_kit.gd")

const TALK_RANGE := 2.6

## from: köylünün göründüğü en düşük Ocak seviyesi. pos: dünya konumu (köy merkezi = Ocak).
const PEOPLE := {
	"elara": {"name": "Rahibe Elara", "pos": Vector3(3.6, 0, -3.6), "from": 1,
		"robe": Color("e8e0cc"), "trim": Color("d9a63c"), "hair": Color("c9c3b8"), "skirt": true},
	"mira": {"name": "Demirci Mira", "pos": Vector3(-7.2, 0, 5.6), "from": 1,
		"robe": Color("6b4a36"), "trim": Color("3a2a1f"), "hair": Color("2e1f17"), "apron": Color("4a4038")},
	"bram": {"name": "Bram", "pos": Vector3(11.5, 0, 10.0), "from": 2,
		"robe": Color("5f6e4a"), "trim": Color("7a5634"), "hair": Color("8a8a86"), "hat": Color("6b4a2f")},
	"fenn": {"name": "Fenn", "pos": Vector3(8.4, 0, -7.2), "from": 4,
		"robe": Color("8a3b5a"), "trim": Color("d9b45a"), "hair": Color("5a3b22"), "hat": Color("3a5a7a")},
	"tobi": {"name": "Tobi", "pos": Vector3(3.0, 0, 8.4), "from": 1,
		"robe": Color("b8875a"), "trim": Color("6b4a2f"), "hair": Color("c9763a"), "small": true},
}

## Ocak seviyesine göre repliklar: anahtar = o seviyeden itibaren geçerli.
const LINES := {
	"elara": {
		1: ["Ocak hâlâ yanıyor, Alden. Aurel'in kıvılcımı artık sende.",
			"Kül Ovası'nın komutanı Mezar Bekçisi, Şafak Kristali'nin ilk parçasını taşıyor. Dalgalar uzadıkça ortaya çıkar.",
			"Düşersen Ocak seni geri çağırır. Ama taşıdığın külün bir kısmı sisin içinde kalır."],
		2: ["Parça Ocak'a döndü, ışık genişledi. Sis bir adım geri çekildi.",
			"Seren de bu ateşin başında dururdu. Onun kılıcını taşıyorsun; ağırlığını da."],
		4: ["Tapınağın taşları yeniden ısınıyor. Muhafızların duaları burada yankılanırdı.",
			"Varkas'ı ben tanırdım, Alden. Bir gün sana anlatacağım."],
	},
	"mira": {
		1: ["Paslı kılıcı hâlâ taşıyor musun? Getir şunu, biraz Kül özüyle ağzını açarım.",
			"Kül özü sisin içinden geliyor ama ateşte demiri sertleştiriyor. Garip, değil mi?",
			"Çocukken o kılıçla tahta ejderhalara saldırırdın. Şimdi gerçekleri var."],
	},
	"bram": {
		2: ["Ahır daha yarım ama kısrağa yetiyor. Kül Ovası'nın tozunu yalnızca o yener.",
			"Bir binek savaşmaz, Alden. Seni oraya götürür, kavgayı sana bırakır."],
	},
	"fenn": {
		4: ["Haritama bak: Fısıltılı Orman'ın yolu doğuda. Ötesini sen çizeceksin.",
			"Pazar açıldı ama tezgâhım boş. Sisten getirdiğin her şeyi alırım, ileride."],
	},
	"tobi": {
		1: ["Alden! Ocak'ın kenarına çiçek koydum, gördün mü?",
			"Sis gelince çadırın içine saklanıyorum. Sen korkmuyor musun?"],
		3: ["Bak, ağaçlar yeşeriyor! Dün bir kuş bile gördüm.",
			"Büyüyünce ben de muhafız olacağım. Bana kılıç tutmayı öğretir misin?"],
		6: ["Işık her yerde! Artık geceleri de dışarıda oynayabiliyorum!"],
	},
}

var hearth_level := 1
var _nodes := {}  # id -> Node3D
var _line_idx := {}
var _t := 0.0


func _ready() -> void:
	for id in PEOPLE:
		var n := _build(id, PEOPLE[id])
		add_child(n)
		_nodes[id] = n
		_line_idx[id] = 0
	set_hearth_level(hearth_level)


func set_hearth_level(l: int) -> void:
	hearth_level = l
	for id in _nodes:
		_nodes[id].visible = hearth_level >= PEOPLE[id]["from"]


## pos'a TALK_RANGE içindeki en yakın görünür köylü (yoksa "").
func nearest(pos: Vector3) -> String:
	var best := ""
	var bd := TALK_RANGE
	for id in _nodes:
		var n: Node3D = _nodes[id]
		if not n.visible:
			continue
		var d := Vector2(n.global_position.x - pos.x, n.global_position.z - pos.z).length()
		if d < bd:
			bd = d
			best = id
	return best


func display_name(id: String) -> String:
	return PEOPLE[id]["name"]


func lines_for(id: String) -> Array:
	var table: Dictionary = LINES[id]
	var best := -1
	for lvl in table:
		if lvl <= hearth_level and lvl > best:
			best = lvl
	return table[best] if best >= 0 else []


func next_line(id: String) -> String:
	var ls := lines_for(id)
	if ls.is_empty():
		return ""
	var i: int = _line_idx[id] % ls.size()
	_line_idx[id] = i + 1
	return ls[i]


func face(id: String, pos: Vector3) -> void:
	var n: Node3D = _nodes[id]
	var to := pos - n.global_position
	n.rotation.y = atan2(-to.x, -to.z)


func _process(delta: float) -> void:
	_t += delta
	# Tobi kuyunun çevresinde dolaşır
	var tobi: Node3D = _nodes.get("tobi")
	if tobi and tobi.visible:
		var a := _t * 0.35
		var c := Vector3(4.5, 0, 10.5)
		var p := c + Vector3(cos(a), 0, sin(a)) * 2.6
		var dir := p - tobi.position
		tobi.position = p
		if dir.length() > 0.001:
			tobi.rotation.y = atan2(-dir.x, -dir.z)
		tobi.get_child(0).position.y = abs(sin(_t * 7.0)) * 0.06


func _build(id: String, d: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = id
	root.position = d["pos"]
	root.rotation.y = atan2(d["pos"].x, d["pos"].z)  # Ocak'a dönük
	var body := Node3D.new()
	root.add_child(body)
	var s: float = 0.72 if d.get("small", false) else 1.0
	body.scale = Vector3.ONE * s
	var robe: Color = d["robe"]
	var skin := Color("e0a882")
	if d.get("skirt", false):
		MK.add(body, MK.cyl(0.22, 0.4, 1.0, 8), MK.mat(robe), Vector3(0, 0.5, 0))
	else:
		for x in [-0.11, 0.11]:
			MK.add(body, MK.box(Vector3(0.15, 0.45, 0.17)), MK.mat(d["trim"]), Vector3(x, 0.24, 0))
		MK.add(body, MK.cyl(0.26, 0.22, 0.55, 7), MK.mat(robe), Vector3(0, 0.75, 0))
	if d.has("apron"):
		MK.add(body, MK.box(Vector3(0.36, 0.6, 0.03)), MK.mat(d["apron"]), Vector3(0, 0.7, -0.24))
	MK.add(body, MK.box(Vector3(0.5, 0.06, 0.32)), MK.mat(d["trim"]), Vector3(0, 0.98 if not d.get("skirt", false) else 1.0, 0))
	for x in [-0.31, 0.31]:
		MK.add(body, MK.box(Vector3(0.12, 0.44, 0.13)), MK.mat(robe), Vector3(x, 0.82, 0), Vector3(0, 0, -x * 20))
	MK.add(body, MK.sphere(0.21, 8), MK.mat(skin), Vector3(0, 1.25, 0))
	MK.add(body, MK.sphere(0.22, 8), MK.mat(d["hair"]), Vector3(0, 1.31, 0.05), Vector3.ZERO, Vector3(1, 0.8, 1))
	if d.has("hat"):
		MK.add(body, MK.cyl(0.34, 0.34, 0.04, 10), MK.mat(d["hat"]), Vector3(0, 1.42, 0))
		MK.add(body, MK.cyl(0.16, 0.2, 0.2, 8), MK.mat(d["hat"]), Vector3(0, 1.53, 0))
	if id == "elara":
		MK.add(body, MK.box(Vector3(0.05, 1.7, 0.05)), MK.mat(Color("6b4a2f")), Vector3(0.42, 0.85, -0.05))
		MK.add(body, MK.sphere(0.09, 6), MK.glow(Color("ffd27a"), 2.0), Vector3(0.42, 1.75, -0.05))
	if id == "mira":
		MK.add(body, MK.box(Vector3(0.06, 0.32, 0.06)), MK.mat(Color("6b4a2f")), Vector3(0.36, 0.62, -0.1))
		MK.add(body, MK.box(Vector3(0.2, 0.12, 0.12)), MK.mat(Color("5a5a5e")), Vector3(0.36, 0.82, -0.1))
	MK.bake(body)

	var label := Label3D.new()
	label.text = d["name"]
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.0013
	label.font_size = 32
	label.outline_size = 8
	label.modulate = Color(1.0, 0.92, 0.7)
	label.position.y = 1.9 * s
	root.add_child(label)
	return root

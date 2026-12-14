extends CanvasLayer
## Silah paneli [I]: oyuncunun sınıfının silahları (Kutsal Savaşçı, Işık Büyücüsü). Sahip olunanı kuşan, Mira'nın yanındaysan Kül özüyle satın al.
## Diğerleri zindan sandığından ya da köylülerden (hikâye) gelir. Açıkken oyun durur.

const WeaponData := preload("res://scripts/weapon_data.gd")

const W := 980.0
const H := 580.0
const BG := Color(0.07, 0.08, 0.105, 0.97)
const CARD := Color(0.12, 0.13, 0.17, 1.0)
const SEL := Color(0.2, 0.18, 0.12, 1.0)
const LINE := Color(1, 1, 1, 0.08)
const MUTED := Color(0.62, 0.65, 0.72)
const TEXT := Color(0.94, 0.95, 0.97)
const GOLD := Color(1.0, 0.82, 0.4)
const GREEN := Color(0.5, 0.95, 0.6)

var player: Node
var near_smith := false

var _root: Control
var _rows: Array = []
var _sel := 0
var _name: Label
var _kind: Label
var _source: Label
var _desc: Label
var _bars := {}
var _btn: Button
var _ash: Label
var _vp: SubViewport
var _pivot: Node3D
var _shown := ""
var _order: Array = []
var _mage := false
var _ranged_max := 18.0


func _ready() -> void:
	_order = WeaponData.order_for(player.class_id) if player else WeaponData.ORDER
	_mage = player != null and player.class_id in ["isik_buyucusu", "isik_okcusu"]  # menzilli: kalkan yok, menzil metre
	_ranged_max = 28.0 if player != null and player.class_id == "isik_okcusu" else 18.0
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_CENTER)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(holder)
	var vps := get_viewport().get_visible_rect().size
	var sc := minf(1.0, minf((vps.x - 40) / W, (vps.y - 40) / H))
	holder.scale = Vector2(sc, sc)

	var frame := Panel.new()
	var fs := _flat(BG, 20, Color(1, 1, 1, 0.1), 1)
	fs.shadow_color = Color(0, 0, 0, 0.55)
	fs.shadow_size = 28
	frame.add_theme_stylebox_override("panel", fs)
	frame.size = Vector2(W, H)
	frame.position = -frame.size / 2
	holder.add_child(frame)

	_add(frame, _txt("Silahlar", 26, TEXT), Vector2(28, 20), Vector2(300, 34))
	_ash = _txt("", 15, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_add(frame, _ash, Vector2(W - 430, 26), Vector2(400, 24))
	_add(frame, _txt("W/S seç · E kuşan / satın al · I veya Esc kapat", 13, MUTED), Vector2(28, H - 34), Vector2(500, 20))

	# Sol: silah listesi
	for i in _order.size():
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_select.bind(i))
		_add(frame, b, Vector2(20, 70 + i * 52), Vector2(400, 46))
		var tag := _txt("", 12, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_add(b, tag, Vector2(170, 0), Vector2(220, 46))
		_rows.append({"btn": b, "tag": tag})

	# Sağ: 3D önizleme ve ayrıntılar
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _flat(CARD, 16))
	_add(frame, card, Vector2(440, 70), Vector2(W - 460, H - 120))
	var svc := SubViewportContainer.new()
	svc.stretch = true
	_add(card, svc, Vector2(10, 10), Vector2(220, 300))
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.process_mode = Node.PROCESS_MODE_ALWAYS
	svc.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.9, 0.85)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, -40, 0)
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10, 150, 0)
	rim.light_color = Color(1.0, 0.8, 0.5)
	rim.light_energy = 0.7
	_vp.add_child(rim)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.1
	cam.position = Vector3(0, 0.85, 4)
	_vp.add_child(cam)

	_name = _txt("", 24, GOLD)
	_add(card, _name, Vector2(245, 18), Vector2(270, 32))
	_kind = _txt("", 14, MUTED)
	_add(card, _kind, Vector2(245, 52), Vector2(270, 20))
	_source = _txt("", 14, TEXT)
	_source.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add(card, _source, Vector2(245, 76), Vector2(260, 40))
	var y := 128.0
	for st in [["dmg", "Hasar", 2.0], ["speed", "Hız", 1.5 if _mage else 1.3], ["reach", "Menzil", _ranged_max if _mage else 4.0]]:
		_add(card, _txt(st[1], 14, TEXT), Vector2(245, y), Vector2(70, 20))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = st[2]
		bar.add_theme_stylebox_override("background", _flat(Color(1, 1, 1, 0.08), 4))
		bar.add_theme_stylebox_override("fill", _flat(GOLD.darkened(0.1), 4))
		_add(card, bar, Vector2(315, y + 5), Vector2(130, 10))
		var v := _txt("", 13, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		_add(card, v, Vector2(445, y), Vector2(60, 20))
		_bars[st[0]] = {"bar": bar, "val": v}
		y += 30.0
	_desc = _txt("", 15, TEXT)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add(card, _desc, Vector2(20, 322), Vector2(W - 500, 60))
	_btn = Button.new()
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.add_theme_font_size_override("font_size", 16)
	_btn.pressed.connect(_act)
	_add(card, _btn, Vector2(20, H - 120 - 62), Vector2(W - 500, 46))


func _process(delta: float) -> void:
	if _root.visible:
		_pivot.rotation.y += delta * 0.9
		return
	if Input.is_action_just_pressed("weapons") and not get_tree().paused and player:
		if _order.is_empty():
			var m := player.get_parent()
			if m and m.get("hud"):
				m.hud.toast("Bu yolun silahları yakında")
			return
		_open()


func _open() -> void:
	_sel = maxi(_order.find(player.weapon_id), 0)
	_root.visible = true
	get_tree().paused = true
	_refresh()


func _close() -> void:
	_root.visible = false
	get_tree().create_timer(0.05, true).timeout.connect(func(): get_tree().paused = false)


func _unhandled_input(event: InputEvent) -> void:
	if not _root.visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k: int = event.physical_keycode
	if k in [KEY_I, KEY_ESCAPE]:
		_close()
	elif k in [KEY_W, KEY_UP]:
		_select((_sel - 1 + _rows.size()) % _rows.size())
	elif k in [KEY_S, KEY_DOWN]:
		_select((_sel + 1) % _rows.size())
	elif k in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
		_act()
	get_viewport().set_input_as_handled()


func _select(i: int) -> void:
	_sel = i
	_refresh()


func _state(id: String) -> String:
	if player.weapon_id == id:
		return "equipped"
	if player.owns_weapon(id):
		return "owned"
	if WeaponData.info(id)["source"] == "shop":
		return "shop"
	return "locked"


func _refresh() -> void:
	_ash.text = "Kül özü: %d%s" % [player.ash, "   ·   Mira'nın tezgâhındasın" if near_smith else ""]
	for i in _rows.size():
		var id: String = _order[i]
		var w := WeaponData.info(id)
		var r: Dictionary = _rows[i]
		var st := _state(id)
		r["btn"].text = "  " + w["name"]
		r["btn"].add_theme_stylebox_override("normal", _flat(SEL if i == _sel else Color(0, 0, 0, 0), 10))
		r["btn"].add_theme_stylebox_override("hover", _flat(SEL.lightened(0.05), 10))
		r["btn"].add_theme_stylebox_override("pressed", _flat(SEL, 10))
		r["btn"].add_theme_stylebox_override("focus", _flat(Color(0, 0, 0, 0), 10))
		r["btn"].add_theme_color_override("font_color", TEXT if st in ["equipped", "owned"] else MUTED)
		var tag: String = {"equipped": "Kuşanıldı", "owned": "Sende", "shop": "%d Kül özü" % w.get("cost", 0)}.get(st, "Kilitli")
		r["tag"].text = tag
		r["tag"].add_theme_color_override("font_color", GREEN if st == "equipped" else (GOLD if st == "shop" else MUTED))
	var id: String = _order[_sel]
	var w := WeaponData.info(id)
	_name.text = w["name"]
	_kind.text = w["kind"] + ("  ·  kalkansız" if not w["shield"] else "  ·  kalkanla") if player.class_id == "kutsal_savasci" else w["kind"]
	_source.text = WeaponData.source_text(id)
	_desc.text = w["desc"]
	for k in _bars:
		_bars[k]["bar"].value = w[k]
		_bars[k]["val"].text = ("%.1f m" % w[k]) if k == "reach" else ("x%.2f" % w[k])
	var st := _state(id)
	match st:
		"equipped":
			_btn.text = "Kuşanıldı"
			_btn.disabled = true
		"owned":
			_btn.text = "Kuşan"
			_btn.disabled = false
		"shop":
			if near_smith:
				_btn.text = "Satın al · %d Kül özü" % w["cost"]
				_btn.disabled = player.ash < w["cost"]
			else:
				_btn.text = "Demirci Mira'nın yanında satın alınır"
				_btn.disabled = true
		_:
			_btn.text = WeaponData.source_text(id)
			_btn.disabled = true
	if _shown != id:
		_shown = id
		for c in _pivot.get_children():
			c.queue_free()
		var m := WeaponData.build(id)
		m.rotation_degrees.z = -20
		var lens := {"gunes_mizragi": 1.75, "bram_tirpani": 1.5, "seren_cekici": 1.3, "aurel_isini": 1.45, "safak_disi_arinmis": 1.3, "elara_yemini": 1.15,
			"kehanet_kuresi": 0.55, "yildiz_degnegi": 0.6, "aurel_gozu": 2.25,
			"kuzgun_kanadi": 1.2, "fenn_arbaleti": 1.1, "fisilti_yayi": 1.75, "aurel_kanatlari": 1.6}
		var L: float = lens.get(id, 2.05 if _mage else 1.05)
		m.scale = Vector3.ONE * (1.35 / L)
		if _mage:
			# Asanın ortası önizlemenin ortasına gelsin (asa tutamağın altına da uzanır)
			var mid := 0.25 if id in ["kehanet_kuresi", "yildiz_degnegi"] else 0.2
			if WeaponData.class_of(id) == "isik_okcusu":
				mid = 0.0
				m.rotation_degrees = Vector3(0, 90, 0)  # yayı yandan göster
			m.position.y = 0.85 - mid * m.scale.y
		elif player.class_id == "ilahi_yargic":
			m.scale = Vector3.ONE * 2.1
			m.position.y = 0.85 - 0.28 * 2.1
		else:
			m.position.y = 0.85 - 0.8
		_pivot.add_child(m)


func _act() -> void:
	var id: String = _order[_sel]
	match _state(id):
		"owned":
			player.equip_weapon(id)
		"shop":
			var cost: int = WeaponData.info(id)["cost"]
			if near_smith and player.ash >= cost:
				player.ash -= cost
				player.grant_weapon(id)
				player.equip_weapon(id)
				var m := player.get_parent()
				if m and m.has_method("save_now"):
					m.save_now()
	_refresh()


func _flat(bg: Color, radius := 12, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = 10
	return sb


func _txt(text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _add(parent: Control, c: Control, pos: Vector2, sz: Vector2) -> void:
	parent.add_child(c)
	c.position = pos
	c.size = sz

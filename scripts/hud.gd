extends CanvasLayer
## Oyun içi arayüz: bronz çerçeveli portre, can çubuğu, ikonlu eylem çubuğu, iksir/binek yuvaları.
## Her şey koddan çizilir (doku dosyası yok). Dış arayüz: set_health, set_wave, set_score, show_game_over.

const SkillData := preload("res://scripts/skill_data.gd")
const ClassData := preload("res://scripts/class_data.gd")
const GameState := preload("res://scripts/game_state.gd")
const OrnateFrame := preload("res://scripts/ui/ornate_frame.gd")
const SkillIcon := preload("res://scripts/ui/skill_icon.gd")
const ModelPreview := preload("res://scripts/ui/model_preview.gd")

const GOLD := Color(1.0, 0.84, 0.45)
const TEXT := Color(0.96, 0.92, 0.84)
const SLOT := 56.0

var player: Node

var _hp := 100.0
var _hp_max := 100.0
var _hp_trail := 100.0  # hasar alınınca geriden gelen açık kırmızı iz
var _hp_draw: Control
var _wave := 0
var _score := 0
var _stats_label: Label
var _buff_row: HBoxContainer
var _buffs := {}
var _slots := []  # her biri: {def, icon, shade, cd_label, sub_label, frame}
var _center: Label
var _help: Label
var _accent := GOLD


func _ready() -> void:
	var cls: Dictionary = ClassData.CLASSES.get(GameState.selected_class, {})
	_accent = cls.get("color", GOLD)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_portrait(root)
	_build_action_bar(root)
	_build_item_bar(root)

	_help = _label("WASD hareket · Fare nişan · Sol tık kombo · Sağ tık sert vuruş · Boşluk atılma · Shift C X Z yetenekler · L yetenek seviyesi (test) · Esc menü", 13, TEXT)
	_help.position = Vector2(16, 10)
	_help.modulate.a = 0.8
	root.add_child(_help)
	var tw := create_tween()
	tw.tween_interval(10.0)
	tw.tween_property(_help, "modulate:a", 0.35, 1.0)

	_center = _label("", 40, GOLD)
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center.add_theme_constant_override("outline_size", 8)
	_center.visible = false
	root.add_child(_center)


# ---------------------------------------------------------------- Portre ve can

func _build_portrait(root: Control) -> void:
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.position = Vector2(14, -160)
	box.size = Vector2(470, 150)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)

	# Bilgi paneli (portrenin arkasından sağa uzanır)
	var info := Control.new()
	info.set_script(OrnateFrame)
	info.position = Vector2(110, 52)
	info.size = Vector2(350, 86)
	info.gem_color = _accent
	box.add_child(info)

	_hp_draw = Control.new()
	_hp_draw.position = Vector2(150, 66)
	_hp_draw.size = Vector2(290, 24)
	_hp_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_draw.draw.connect(_draw_hp)
	box.add_child(_hp_draw)

	_stats_label = _label("", 15, TEXT)
	_stats_label.position = Vector2(150, 96)
	_stats_label.size = Vector2(290, 30)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_stats_label)

	# Etkin güçlendirmeler (portrenin sağ üstü)
	_buff_row = HBoxContainer.new()
	_buff_row.position = Vector2(150, 14)
	_buff_row.add_theme_constant_override("separation", 6)
	_buff_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_buff_row)
	for b in [["speed", "divine_speed"], ["aura", "guardian_aura"]]:
		var ic := Control.new()
		ic.set_script(SkillIcon)
		ic.kind = b[0]
		ic.accent = _accent
		ic.custom_minimum_size = Vector2(30, 30)
		ic.visible = false
		var t := _label("", 12, TEXT)
		t.set_anchors_preset(Control.PRESET_FULL_RECT)
		t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		ic.add_child(t)
		_buff_row.add_child(ic)
		_buffs[b[1]] = {"icon": ic, "label": t}

	# Yuvarlak portre: canlı 3D model, bronz halka ve dört taş
	var ring := Control.new()
	ring.position = Vector2(0, 6)
	ring.size = Vector2(140, 140)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(_draw_portrait_ring.bind(ring, false))
	box.add_child(ring)

	var pic := SubViewportContainer.new()
	pic.set_script(ModelPreview)
	pic.portrait = true
	pic.position = Vector2(14, 20)
	pic.size = Vector2(112, 112)
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV); vec2 d = UV - vec2(0.5); float m = smoothstep(0.5, 0.48, length(d)); vec3 bg = mix(vec3(0.32,0.22,0.12), vec3(0.12,0.08,0.05), length(d)*1.6); COLOR = vec4(mix(bg, c.rgb, c.a), m); }"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	pic.material = mat
	box.add_child(pic)
	pic.set_class(GameState.selected_class)

	var ring_top := Control.new()
	ring_top.position = ring.position
	ring_top.size = ring.size
	ring_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring_top.draw.connect(_draw_portrait_ring.bind(ring_top, true))
	box.add_child(ring_top)


func _draw_portrait_ring(ci: Control, front: bool) -> void:
	var c := ci.size / 2.0
	if not front:
		ci.draw_circle(c, 70, OrnateFrame.BRONZE_DARK)
		ci.draw_circle(c, 66, OrnateFrame.BRONZE)
		return
	ci.draw_arc(c, 61, 0, TAU, 64, OrnateFrame.BRONZE_LIGHT, 5)
	ci.draw_arc(c, 65, 0, TAU, 64, OrnateFrame.BRONZE, 4)
	ci.draw_arc(c, 58, 0, TAU, 64, OrnateFrame.BRONZE_DARK, 2)
	# Halkadaki çentikler
	for k in 24:
		var a := TAU * k / 24.0
		ci.draw_line(c + Vector2(cos(a), sin(a)) * 63, c + Vector2(cos(a), sin(a)) * 67, OrnateFrame.BRONZE_DARK, 1.5)
	for k in 4:
		var a := TAU * k / 4.0 - PI / 2
		OrnateFrame.draw_gem(ci, c + Vector2(cos(a), sin(a)) * 64, 8.0 if k == 0 else 6.0, _accent if k % 2 == 0 else Color("3fa86a"))


func _draw_hp() -> void:
	var s := _hp_draw.size
	var r := Rect2(Vector2.ZERO, s)
	_hp_draw.draw_rect(r.grow(2), OrnateFrame.BRONZE_DARK)
	_hp_draw.draw_rect(r, Color(0.16, 0.05, 0.05))
	var f := clampf(_hp / _hp_max, 0.0, 1.0)
	var ft := clampf(_hp_trail / _hp_max, 0.0, 1.0)
	_hp_draw.draw_rect(Rect2(0, 0, s.x * ft, s.y), Color(1.0, 0.75, 0.6, 0.55))
	_hp_draw.draw_rect(Rect2(0, 0, s.x * f, s.y), Color("b3202e"))
	_hp_draw.draw_rect(Rect2(0, 0, s.x * f, s.y * 0.45), Color("e8434f"))
	_hp_draw.draw_rect(Rect2(0, 2, s.x * f, 2), Color(1, 1, 1, 0.25))
	for i in range(1, 10):
		_hp_draw.draw_line(Vector2(s.x * i / 10.0, 0), Vector2(s.x * i / 10.0, s.y), Color(0, 0, 0, 0.25), 1)
	_hp_draw.draw_rect(r, OrnateFrame.BRONZE_LIGHT, false, 1.5)
	var t := "CAN  %d / %d" % [int(_hp), int(_hp_max)]
	var font := ThemeDB.fallback_font
	_hp_draw.draw_string_outline(font, Vector2(10, 17), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.85))
	_hp_draw.draw_string(font, Vector2(10, 17), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


# ---------------------------------------------------------------- Eylem çubuğu

func _slot_defs() -> Array:
	var defs := [
		{"kind": "combo", "key": "Sol tık", "name": "Kombo", "id": "combo"},
		{"kind": "heavy", "key": "Sağ tık", "name": "Sert vuruş", "id": "heavy"},
	]
	var kinds := {"divine_speed": "speed", "divine_heal": "heal", "light_burst": "burst", "guardian_aura": "aura"}
	for id in SkillData.ORDER:
		var d: Dictionary = SkillData.SKILLS[id]
		defs.append({"kind": kinds[id], "key": d["key"], "name": d["name"], "id": id})
	defs.append({"kind": "dash", "key": "Boşluk", "name": "Atılma", "id": "dash"})
	return defs


func _build_action_bar(root: Control) -> void:
	var defs := _slot_defs()
	var gap := 14.0
	var w := defs.size() * SLOT + (defs.size() - 1) * gap + 40
	var frame := Control.new()
	frame.set_script(OrnateFrame)
	frame.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	frame.position = Vector2(-w / 2 + 110, -128)
	frame.size = Vector2(w, 116)
	frame.gem_color = _accent
	root.add_child(frame)
	for i in defs.size():
		_slots.append(_make_slot(frame, defs[i], Vector2(20 + i * (SLOT + gap), 28)))


func _make_slot(parent: Control, def: Dictionary, pos: Vector2, locked := false, accent := Color.WHITE) -> Dictionary:
	var holder := Control.new()
	holder.position = pos
	holder.size = Vector2(SLOT, SLOT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	var icon := Control.new()
	icon.set_script(SkillIcon)
	icon.kind = def["kind"]
	icon.accent = _accent if accent == Color.WHITE else accent
	icon.locked = locked
	icon.size = holder.size
	holder.add_child(icon)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.04, 0.72)
	shade.size = Vector2(SLOT, 0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shade)
	var cd := _label("", 18, Color.WHITE)
	cd.size = holder.size
	cd.add_theme_constant_override("outline_size", 6)
	holder.add_child(cd)
	var border := Control.new()
	border.size = holder.size
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := {"glow": 0.0}
	border.draw.connect(func():
		var r := Rect2(Vector2.ZERO, border.size)
		border.draw_rect(r.grow(3), OrnateFrame.BRONZE_DARK, false, 3.0)
		border.draw_rect(r.grow(1), OrnateFrame.BRONZE_LIGHT if st["glow"] <= 0.0 else GOLD.lightened(0.3), false, 2.0)
		if st["glow"] > 0.0:
			border.draw_rect(r.grow(5), Color(GOLD, 0.35 * st["glow"]), false, 4.0))
	holder.add_child(border)
	var key := _label(def["key"], 12, GOLD)
	key.position = Vector2(-10, -22)
	key.size = Vector2(SLOT + 20, 18)
	holder.add_child(key)
	var name := _label(def["name"], 10, TEXT)
	name.position = Vector2(-6, SLOT + 3)
	name.size = Vector2(SLOT + 12, 14)
	name.clip_text = true
	holder.add_child(name)
	var sub := _label("", 11, GOLD)
	sub.position = Vector2(SLOT - 30, SLOT - 16)
	sub.size = Vector2(28, 14)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	holder.add_child(sub)
	return {"def": def, "shade": shade, "cd": cd, "sub": sub, "border": border, "st": st, "icon": icon}


func _build_item_bar(root: Control) -> void:
	var frame := Control.new()
	frame.set_script(OrnateFrame)
	frame.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	frame.position = Vector2(-246, -128)
	frame.size = Vector2(232, 116)
	frame.gem_color = Color("3fa86a")
	root.add_child(frame)
	var items := [
		[{"kind": "potion", "key": "1", "name": "Can iksiri"}, Color("d8343f")],
		[{"kind": "potion", "key": "2", "name": "Işık iksiri"}, Color("e0a030")],
		[{"kind": "mount", "key": "", "name": "Binek"}, Color("c9a27e")],
	]
	for i in items.size():
		var s := _make_slot(frame, items[i][0], Vector2(20 + i * (SLOT + 14), 28), true, items[i][1])
		s["sub"].text = ""


# ---------------------------------------------------------------- Güncelleme

func _process(delta: float) -> void:
	_hp_trail = move_toward(_hp_trail, _hp, max(_hp_trail - _hp, 5.0) * delta * 2.0) if _hp_trail > _hp else _hp
	_hp_draw.queue_redraw()
	if player == null or not is_instance_valid(player):
		return
	for s in _slots:
		_update_slot(s)
	for id in _buffs:
		var t: float = player.speed_timer if id == "divine_speed" else player.aura_timer
		_buffs[id]["icon"].visible = t > 0.0
		_buffs[id]["label"].text = "%d" % ceil(t)


func _update_slot(s: Dictionary) -> void:
	var id: String = s["def"]["id"]
	var cd := 0.0
	var total := 1.0
	var active := false
	var sub := ""
	match id:
		"combo":
			var attacking: bool = not player._attack.is_empty() and player._attack["kind"] == "light"
			var step: int = player._attack["step"] if attacking else (player._combo_step if player._combo_timer > 0.0 else 0)
			sub = str(step + 1)
			active = attacking
		"heavy":
			cd = player._heavy_cd
			total = player.HEAVY_COOLDOWN
			active = not player._attack.is_empty() and player._attack["kind"] == "heavy"
		"dash":
			cd = player._dash_cd
			total = player.DASH_COOLDOWN
			active = player._dash_timer > 0.0
		_:
			cd = player.skill_cooldowns[id]
			total = player.skill_stats(id)["cooldown"]
			sub = "Sv%d" % player.skill_levels[id]
			active = (id == "divine_speed" and player.speed_timer > 0.0) or (id == "guardian_aura" and player.aura_timer > 0.0)
	var f := clampf(cd / max(total, 0.01), 0.0, 1.0)
	s["shade"].size.y = SLOT * f
	s["shade"].position.y = SLOT * (1.0 - f)
	s["cd"].text = ("%.1f" % cd if cd < 10.0 else "%d" % ceil(cd)) if cd > 0.0 else ""
	s["sub"].text = sub
	var g: float = 1.0 if active else 0.0
	if s["st"]["glow"] != g:
		s["st"]["glow"] = g
		s["border"].queue_redraw()


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------- Dış arayüz (main.gd çağırır)

func set_health(current: float, maximum: float) -> void:
	_hp = current
	_hp_max = maximum


func set_wave(w: int) -> void:
	_wave = w
	_update_stats()
	_center.text = "Dalga %d" % w
	_center.visible = true
	_center.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(_center, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): _center.visible = false)


func set_score(s: int) -> void:
	_score = s
	_update_stats()


func _update_stats() -> void:
	var cls: Dictionary = ClassData.CLASSES.get(GameState.selected_class, {})
	var wave_txt := "Dalga %d" % _wave if _wave > 0 else "Köy"
	_stats_label.text = "%s   ·   %s   ·   Skor %d" % [cls.get("name", "Alden"), wave_txt, _score]


func show_game_over(score: int, wave: int) -> void:
	_center.text = "Yenildin!\nSkor: %d   Dalga: %d\n\nR: yeniden başla   Esc: ana menü" % [score, wave]
	_center.modulate.a = 1.0
	_center.visible = true

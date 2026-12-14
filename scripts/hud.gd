extends CanvasLayer
## Oyun içi arayüz: bronz çerçeveli portre, can çubuğu, ikonlu eylem çubuğu, iksir/binek yuvaları.
## Her şey koddan çizilir (doku dosyası yok). Dış arayüz: set_health, set_wave, set_score, show_game_over.

const SkillData := preload("res://scripts/skill_data.gd")
const AttackData := preload("res://scripts/attack_data.gd")
const ClassData := preload("res://scripts/class_data.gd")
const TreeData := preload("res://scripts/tree_data.gd")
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
var _tip: PanelContainer
var _tip_title: Label
var _tip_key: Label
var _tip_body: Label
var _tip_stats: Label
var _tip_for: Control
var _slots := []  # her biri: {def, icon, shade, cd_label, sub_label, frame}
var _center: Label
var _help: Label
var _accent := GOLD
var _xp := 0
var _xp_need := 40
var _level := 1
var _xp_draw: Control
var _poison_draw: Control
var _poison := 0.0
var _poisoned := false
var _panel: Control
var _panel_rows := []
var _tab := 0
var _tab_pages: Array = []
var _tab_btns: Array = []
var _attr_rows := []
var _virtue_cols := []
var _reset_btn: Button
var _reset_info: Label
const TAB_NAMES := ["Nitelikler", "Yetenekler", "Erdemler"]
const PANEL_W := 1060.0
const PANEL_H := 640.0
const SIDE_W := 270.0
# Karakter ağacı paleti (modern, koyu cam)
const UI_BG := Color(0.07, 0.08, 0.105, 0.97)
const UI_SIDE := Color(0.095, 0.105, 0.14, 1.0)
const UI_CARD := Color(0.12, 0.13, 0.17, 1.0)
const UI_LINE := Color(1, 1, 1, 0.08)
const UI_MUTED := Color(0.62, 0.65, 0.72)
const UI_TEXT := Color(0.94, 0.95, 0.97)
var _side_stats := {}
var _side_points := []
var _side_level: Label
var _side_xp: ProgressBar
var _tab_marks: Array = []
var _toast_tw: Tween
var _potion_slot: Dictionary = {}
var _mount_slot: Dictionary = {}
var _res_label: Label
var _prompt: Label
var _toast_label: Label
var _toast_t := 0.0
var _boss: Node
var _boss_box: Control
var _boss_label: Label
var _boss_draw: Control
var _dialog: Control
var _dialog_name: Label
var _dialog_text: Label
var _dialog_t := 0.0

const COMBO_ICON := {"kutsal_savasci": "combo", "isik_buyucusu": "orb", "isik_okcusu": "arrow", "ilahi_yargic": "daggers"}
const HEAVY_ICON := {"kutsal_savasci": "heavy", "isik_buyucusu": "fireball", "isik_okcusu": "arrow", "ilahi_yargic": "step"}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # yetenek paneli oyun duraklatılmışken de çalışsın
	var cls: Dictionary = ClassData.CLASSES.get(GameState.selected_class, {})
	_accent = cls.get("color", GOLD)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_portrait(root)
	_build_action_bar(root)
	_build_item_bar(root)
	_build_tooltip(root)

	_help = _label("WASD hareket · Fare nişan · Sol tık kombo · Sağ tık ağır saldırı · Boşluk zıplama · Ctrl/Q atılma · Shift C X Z yetenekler · 1 iksir · E Ocak · V binek · T karakter ağacı · I silahlar · P müzik (-/+ ses) · L +1 seviye (test) · Esc menü", 13, TEXT)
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

	_build_skill_panel(root)

	# Ocak yakınında etkileşim yazısı (eylem çubuğunun üstünde)
	_prompt = _label("", 17, GOLD)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.position = Vector2(-400, -205)
	_prompt.size = Vector2(800, 60)
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_prompt.add_theme_constant_override("outline_size", 6)
	root.add_child(_prompt)

	_toast_label = _label("", 20, TEXT)
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.position = Vector2(-400, 112)
	_toast_label.size = Vector2(800, 30)
	_toast_label.add_theme_constant_override("outline_size", 6)
	_toast_label.modulate.a = 0.0
	root.add_child(_toast_label)

	# Konuşma kutusu
	_dialog = Control.new()
	_dialog.set_script(OrnateFrame)
	_dialog.gem_color = _accent
	_dialog.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialog.position = Vector2(-330, -330)
	_dialog.size = Vector2(660, 110)
	_dialog.visible = false
	root.add_child(_dialog)
	_dialog_name = _label("", 18, GOLD)
	_dialog_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dialog_name.position = Vector2(26, 14)
	_dialog_name.size = Vector2(600, 24)
	_dialog.add_child(_dialog_name)
	_dialog_text = _label("", 16, TEXT)
	_dialog_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dialog_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_dialog_text.position = Vector2(26, 42)
	_dialog_text.size = Vector2(608, 60)
	_dialog.add_child(_dialog_text)

	# Komutan can barı (ekranın üstü)
	_boss_box = Control.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.position = Vector2(-260, 40)
	_boss_box.size = Vector2(520, 50)
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	root.add_child(_boss_box)
	var bn := _label("Mezar Bekçisi · Kül Ovası'nın komutanı", 17, Color(1.0, 0.75, 0.6))
	bn.size = Vector2(520, 22)
	_boss_label = bn
	_boss_box.add_child(bn)
	_boss_draw = Control.new()
	_boss_draw.position = Vector2(0, 26)
	_boss_draw.size = Vector2(520, 16)
	_boss_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_draw.draw.connect(_draw_boss)
	_boss_box.add_child(_boss_draw)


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

	# Zehir sayacı (can çubuğunun üstünde; yalnızca zehir birikince görünür)
	_poison_draw = Control.new()
	_poison_draw.position = Vector2(150, 57)
	_poison_draw.size = Vector2(290, 6)
	_poison_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poison_draw.draw.connect(_draw_poison)
	_poison_draw.visible = false
	box.add_child(_poison_draw)

	# Deneyim çubuğu (can çubuğunun altında)
	_xp_draw = Control.new()
	_xp_draw.position = Vector2(150, 95)
	_xp_draw.size = Vector2(290, 7)
	_xp_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_draw.draw.connect(_draw_xp)
	box.add_child(_xp_draw)

	_stats_label = _label("", 15, TEXT)
	_stats_label.position = Vector2(150, 103)
	_stats_label.size = Vector2(290, 26)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_stats_label)

	# Etkin güçlendirmeler (portrenin sağ üstü)
	_buff_row = HBoxContainer.new()
	_buff_row.position = Vector2(150, 14)
	_buff_row.add_theme_constant_override("separation", 6)
	_buff_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_buff_row)
	for b in ["speed", "aura", "shield", "eye", "step"]:
		var ic := Control.new()
		ic.set_script(SkillIcon)
		ic.kind = b
		ic.accent = _accent
		ic.custom_minimum_size = Vector2(30, 30)
		ic.visible = false
		var t := _label("", 12, TEXT)
		t.set_anchors_preset(Control.PRESET_FULL_RECT)
		t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		ic.add_child(t)
		_buff_row.add_child(ic)
		_buffs[b] = {"icon": ic, "label": t}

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
	var cid: String = GameState.selected_class
	var atk: Dictionary = AttackData.ATTACKS.get(cid, AttackData.ATTACKS["kutsal_savasci"])
	var defs := [
		{"kind": COMBO_ICON.get(cid, "combo"), "key": "Sol tık", "name": "Kombo", "id": "combo"},
		{"kind": HEAVY_ICON.get(cid, "heavy"), "key": "Sağ tık", "name": atk["heavy"]["name"], "id": "heavy"},
	]
	var order := SkillData.order_for(cid)
	for i in order.size():
		var d: Dictionary = SkillData.SKILLS[order[i]]
		defs.append({"kind": d["icon"], "key": SkillData.KEYS[i], "name": d["name"], "id": order[i], "unlock": SkillData.UNLOCK[i]})
	defs.append({"kind": "dash", "key": "Ctrl", "name": "Atılma", "id": "dash"})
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
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.mouse_entered.connect(func(): _show_tip(def, holder))
	holder.mouse_exited.connect(func(): if _tip_for == holder: _hide_tip())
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
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
		[{"kind": "potion", "key": "1", "name": "Can iksiri", "id": "potion"}, Color("d8343f")],
		[{"kind": "potion", "key": "2", "name": "Işık iksiri", "id": "potion2"}, Color("e0a030")],
		[{"kind": "mount", "key": "V", "name": "Kül Kısrak", "id": "mount"}, Color("c9a27e")],
	]
	for i in items.size():
		var s := _make_slot(frame, items[i][0], Vector2(20 + i * (SLOT + 14), 28), i != 0, items[i][1])
		s["sub"].text = ""
		if i == 0:
			_potion_slot = s
		elif i == 2:
			_mount_slot = s
	_res_label = _label("", 14, TEXT)
	_res_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_res_label.position = Vector2(-246, -156)
	_res_label.size = Vector2(232, 22)
	_res_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_res_label)


# ---------------------------------------------------------------- Güncelleme

func _process(delta: float) -> void:
	_hp_trail = move_toward(_hp_trail, _hp, max(_hp_trail - _hp, 5.0) * delta * 2.0) if _hp_trail > _hp else _hp
	_hp_draw.queue_redraw()
	if player == null or not is_instance_valid(player):
		return
	for s in _slots:
		_update_slot(s)
	var active := {}
	for b in player.active_buffs():
		active[b["icon"]] = b["time"]
	for k in _buffs:
		var t: float = active.get(k, 0.0)
		_buffs[k]["icon"].visible = t > 0.0
		_buffs[k]["label"].text = "%d" % ceil(t)
	if _dialog_t > 0.0:
		_dialog_t -= delta
		if _dialog_t <= 0.0:
			_dialog.visible = false
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast_label.modulate.a = clampf(_toast_t * 2.0, 0.0, 1.0)
	if _boss_box.visible:
		if _boss == null or not is_instance_valid(_boss):
			_boss_box.visible = false
		else:
			_boss_draw.queue_redraw()
	if Input.is_action_just_pressed("skill_panel") and not get_tree().paused:
		_open_panel()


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
			total = player.heavy_cooldown
			active = not player._attack.is_empty() and player._attack["kind"] == "heavy"
		"dash":
			cd = player._dash_cd
			total = player.DASH_COOLDOWN
			active = player._dash_timer > 0.0
		_:
			var lv: int = player.skill_levels[id]
			var locked := lv <= 0
			if s["icon"].locked != locked:
				s["icon"].locked = locked
				s["icon"].queue_redraw()
			if locked:
				s["cd"].text = ""
				s["shade"].size.y = 0
				s["sub"].text = "Sv%d" % s["def"]["unlock"]
				return
			cd = player.skill_cooldowns[id]
			total = player.skill_stats(id)["cooldown"]
			sub = "Sv%d" % lv
			active = (id == "divine_speed" and player.speed_timer > 0.0) or (id == "guardian_aura" and player.aura_timer > 0.0) \
				or (id == "light_shield" and player.shield_timer > 0.0) or (id == "hawk_eye" and player.crit_timer > 0.0)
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


func set_wave(w: int, boss := false) -> void:
	_wave = w
	_update_stats()
	_center.text = ("Dalga %d\nKomutan geliyor!" % w) if boss else ("Dalga %d" % w)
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
	_stats_label.text = "Sv %d %s  ·  %s  ·  Skor %d" % [_level, cls.get("name", "Alden"), wave_txt, _score]


func show_death() -> void:
	if _toast_tw:
		_toast_tw.kill()
	_center.text = "Yenildin...\nOcak'ın ışığı seni geri çağırıyor."
	_center.modulate.a = 1.0
	_center.visible = true


func hide_center() -> void:
	_center.visible = false


func flash(text: String, hold := 2.0) -> void:
	_flash_center(text, hold)


func toast(text: String) -> void:
	_toast_label.text = text
	_toast_t = 2.5


func show_dialog(who: String, text: String, hold := 7.0) -> void:
	if text == "":
		return
	_dialog_name.text = who
	_dialog_text.text = text
	_dialog.visible = true
	_dialog_t = hold


func hide_dialog() -> void:
	_dialog.visible = false


func set_prompt(text: String) -> void:
	if _prompt.text != text:
		_prompt.text = text


func set_inventory(p: Node) -> void:
	_res_label.text = "Kül özü %d   ·   Kristal parçası %d" % [p.ash, p.shards]
	if not _potion_slot.is_empty():
		_potion_slot["sub"].text = "%d/%d" % [p.potions, p.potion_max]
		_potion_slot["icon"].modulate.a = 1.0 if p.potions > 0 else 0.4
	if not _mount_slot.is_empty() and _mount_slot["icon"].locked == p.has_mount:
		_mount_slot["icon"].locked = not p.has_mount
		_mount_slot["icon"].queue_redraw()


func set_boss(b: Node) -> void:
	_boss = b
	_boss_box.visible = b != null
	if b != null:
		_boss_label.text = "%s · %s" % [b.boss_name, b.boss_title]


func _draw_boss() -> void:
	if _boss == null or not is_instance_valid(_boss):
		return
	var s := _boss_draw.size
	var r := Rect2(Vector2.ZERO, s)
	_boss_draw.draw_rect(r.grow(2), OrnateFrame.BRONZE_DARK)
	_boss_draw.draw_rect(r, Color(0.12, 0.04, 0.04))
	var f: float = _boss.hp_ratio()
	_boss_draw.draw_rect(Rect2(0, 0, s.x * f, s.y), Color("9c2a1e"))
	_boss_draw.draw_rect(Rect2(0, 0, s.x * f, s.y * 0.4), Color("d8503a"))
	for t in [0.5, 0.25]:
		_boss_draw.draw_line(Vector2(s.x * t, 0), Vector2(s.x * t, s.y), Color(1, 1, 1, 0.5), 2)
	_boss_draw.draw_rect(r, OrnateFrame.BRONZE_LIGHT, false, 1.5)


func set_xp(x: int, need: int, lvl: int) -> void:
	_xp = x
	_xp_need = max(need, 1)
	_level = lvl
	_update_stats()
	_xp_draw.queue_redraw()
	if _panel and _panel.visible:
		_refresh_panel()


func _draw_xp() -> void:
	var s := _xp_draw.size
	var r := Rect2(Vector2.ZERO, s)
	_xp_draw.draw_rect(r.grow(1.5), OrnateFrame.BRONZE_DARK)
	_xp_draw.draw_rect(r, Color(0.08, 0.07, 0.12))
	var f := clampf(float(_xp) / _xp_need, 0.0, 1.0)
	_xp_draw.draw_rect(Rect2(0, 0, s.x * f, s.y), Color(0.55, 0.75, 1.0))
	_xp_draw.draw_rect(Rect2(0, 0, s.x * f, 2), Color(1, 1, 1, 0.35))


## Zehir birikimi: a = 0..1 sayaç, poisoned = zehirli (can kaybı sürüyor).
func set_poison(a: float, poisoned: bool) -> void:
	_poison = a
	_poisoned = poisoned
	_poison_draw.visible = poisoned or a > 0.01
	_poison_draw.queue_redraw()


func _draw_poison() -> void:
	var s := _poison_draw.size
	var r := Rect2(Vector2.ZERO, s)
	_poison_draw.draw_rect(r.grow(1.5), OrnateFrame.BRONZE_DARK)
	_poison_draw.draw_rect(r, Color(0.06, 0.08, 0.04))
	var f := 1.0 if _poisoned else clampf(_poison, 0.0, 1.0)
	var c := Color(0.55, 1.0, 0.3) if _poisoned else Color(0.45, 0.75, 0.25)
	_poison_draw.draw_rect(Rect2(0, 0, s.x * f, s.y), c)


func show_level_up(lvl: int, unlocked: String) -> void:
	var t := "Seviye %d!" % lvl
	if unlocked != "":
		t += "\nYeni yetenek: %s" % unlocked
	if player:
		var pts := []
		if player.attr_points() > 0:
			pts.append("%d nitelik" % player.attr_points())
		if player.skill_points > 0:
			pts.append("%d yetenek" % player.skill_points)
		if player.virtue_points() > 0:
			pts.append("%d erdem" % player.virtue_points())
		if not pts.is_empty():
			t += "\n[T] Karakter ağacı: " + ", ".join(pts) + " puanı"
	_flash_center(t, 2.2)


func _flash_center(text: String, hold: float) -> void:
	_center.text = text
	_center.visible = true
	_center.modulate.a = 1.0
	if _toast_tw:
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_interval(hold)
	_toast_tw.tween_property(_center, "modulate:a", 0.0, 0.5)
	_toast_tw.tween_callback(func(): _center.visible = false)


# ---------------------------------------------------------------- Karakter ağacı (T)
# Üç sekme: Nitelikler (her seviye 3 puan), Yetenekler (her seviye 1 puan), Erdemler (her 2 seviyede 1 puan).
# Görünüm: koyu cam kart, solda karakter özeti, sağda sekmeler.

func _flat(bg: Color, radius := 12, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	return sb


func _style_btn(b: Button, bg: Color, fg: Color, radius := 10, size := 15) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _flat(bg, radius))
	b.add_theme_stylebox_override("hover", _flat(bg.lightened(0.15), radius))
	b.add_theme_stylebox_override("pressed", _flat(bg.darkened(0.15), radius))
	b.add_theme_stylebox_override("disabled", _flat(Color(1, 1, 1, 0.05), radius))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_color_override("font_disabled_color", Color(UI_MUTED, 0.5))
	b.add_theme_font_size_override("font_size", size)


func _txt(text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _place(parent: Control, c: Control, pos: Vector2, sz: Vector2) -> Control:
	if c is Label and c.autowrap_mode == TextServer.AUTOWRAP_OFF and sz.y > 30:
		c.autowrap_mode = TextServer.AUTOWRAP_WORD
	c.position = pos
	c.size = sz
	parent.add_child(c)
	return c


func _bar(value: float, maxv: float, col: Color, h := 6) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = maxv
	b.value = value
	b.add_theme_stylebox_override("background", _flat(Color(1, 1, 1, 0.07), h / 2))
	b.add_theme_stylebox_override("fill", _flat(col, h / 2))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _card(parent: Control, pos: Vector2, sz: Vector2, bg := UI_CARD, radius := 14) -> Panel:
	var c := Panel.new()
	c.add_theme_stylebox_override("panel", _flat(bg, radius, UI_LINE, 1))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent, c, pos, sz)
	return c


func _build_skill_panel(_root: Control) -> void:
	# Kendi katmanında: köy adı, uyarılar ve diğer arayüz yazıları panelin üstüne binmesin
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(dim)

	# Ekrana sığması için ölçeklenen kök
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_CENTER)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(holder)
	var vp := get_viewport().get_visible_rect().size if get_viewport() else Vector2(1280, 720)
	var sc := minf(1.0, minf((vp.x - 40) / PANEL_W, (vp.y - 40) / PANEL_H))
	holder.scale = Vector2(sc, sc)

	var frame := Panel.new()
	var fs := _flat(UI_BG, 20, Color(1, 1, 1, 0.1), 1)
	fs.shadow_color = Color(0, 0, 0, 0.55)
	fs.shadow_size = 28
	frame.add_theme_stylebox_override("panel", fs)
	frame.size = Vector2(PANEL_W, PANEL_H)
	frame.position = -frame.size / 2
	holder.add_child(frame)

	_build_sidebar(frame)

	# Sekmeler (alt çizgili)
	var x0 := SIDE_W + 28
	for i in TAB_NAMES.size():
		var b := Button.new()
		b.text = TAB_NAMES[i]
		b.flat = true
		_style_btn(b, Color(0, 0, 0, 0), UI_TEXT, 8, 17)
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", _flat(Color(1, 1, 1, 0.04), 8))
		b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_place(frame, b, Vector2(x0 + i * 170, 22), Vector2(160, 40))
		b.pressed.connect(_set_tab.bind(i))
		_tab_btns.append(b)
		var mark := ColorRect.new()
		mark.color = _accent
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(frame, mark, Vector2(x0 + i * 170 + 8, 62), Vector2(60, 3))
		_tab_marks.append(mark)
		var page := Control.new()
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(frame, page, Vector2(x0, 84), Vector2(PANEL_W - x0 - 28, PANEL_H - 84 - 52))
		_tab_pages.append(page)
	var sep := ColorRect.new()
	sep.color = UI_LINE
	_place(frame, sep, Vector2(x0, 65), Vector2(PANEL_W - x0 - 28, 1))
	var close := _txt("T / Esc  kapat", 13, UI_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(frame, close, Vector2(PANEL_W - 228, 30), Vector2(200, 24))

	_build_attr_page(_tab_pages[0])
	_build_skills_page(_tab_pages[1])
	_build_virtue_page(_tab_pages[2])

	var hint := _txt("Tab  sekme      1-4  puan harca      Oyunda alttaki simgelerin üzerine gelince de açıklama çıkar", 13, UI_MUTED)
	_place(frame, hint, Vector2(x0, PANEL_H - 42), Vector2(600, 24))
	_set_tab(0)


func _build_sidebar(frame: Control) -> void:
	var side := Panel.new()
	var ss := _flat(UI_SIDE, 20)
	ss.corner_radius_top_right = 0
	ss.corner_radius_bottom_right = 0
	side.add_theme_stylebox_override("panel", ss)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(frame, side, Vector2.ZERO, Vector2(SIDE_W, PANEL_H))
	var cls: Dictionary = ClassData.CLASSES.get(GameState.selected_class, {})
	_place(side, _txt("KARAKTER", 12, UI_MUTED), Vector2(26, 24), Vector2(200, 18))
	_place(side, _txt("Alden", 30, UI_TEXT), Vector2(26, 44), Vector2(220, 40))
	_place(side, _txt(cls.get("name", ""), 16, _accent), Vector2(26, 84), Vector2(220, 24))
	_side_level = _txt("", 14, UI_TEXT)
	_place(side, _side_level, Vector2(26, 118), Vector2(220, 20))
	_side_xp = _bar(0, 1, _accent, 6)
	_place(side, _side_xp, Vector2(26, 142), Vector2(SIDE_W - 52, 6))

	_place(side, _txt("DEĞERLER", 12, UI_MUTED), Vector2(26, 172), Vector2(200, 18))
	var rows := [["hp", "Can"], ["dmg", "Hasar"], ["crit", "Kritik şansı"], ["speed", "Koşu hızı"], ["cd", "Yetenek bekleme"]]
	for i in rows.size():
		var y := 198 + i * 30
		_place(side, _txt(rows[i][1], 14, UI_MUTED), Vector2(26, y), Vector2(140, 24))
		var v := _txt("", 15, UI_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		_place(side, v, Vector2(140, y), Vector2(SIDE_W - 166, 24))
		_side_stats[rows[i][0]] = v

	_place(side, _txt("PUANLAR", 12, UI_MUTED), Vector2(26, 364), Vector2(200, 18))
	var names := ["Nitelik", "Yetenek", "Erdem"]
	for i in 3:
		var chip := _card(side, Vector2(26, 390 + i * 46), Vector2(SIDE_W - 52, 38), Color(1, 1, 1, 0.04), 10)
		_place(chip, _txt(names[i], 14, UI_TEXT), Vector2(14, 7), Vector2(120, 24))
		var n := _txt("0", 17, _accent, HORIZONTAL_ALIGNMENT_RIGHT)
		_place(chip, n, Vector2(SIDE_W - 52 - 74, 7), Vector2(60, 24))
		_side_points.append({"chip": chip, "n": n})

	_reset_btn = Button.new()
	_reset_btn.text = "Puanları sıfırla"
	_style_btn(_reset_btn, Color(1, 1, 1, 0.07), UI_TEXT, 10, 14)
	_place(side, _reset_btn, Vector2(26, PANEL_H - 92), Vector2(SIDE_W - 52, 38))
	_reset_btn.pressed.connect(_reset_tree)
	_reset_info = _txt("", 12, UI_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_place(side, _reset_info, Vector2(16, PANEL_H - 48), Vector2(SIDE_W - 32, 34))


func _plus_btn(parent: Control, pos: Vector2, key: int, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = "+"
	_style_btn(b, _accent, Color(0.08, 0.08, 0.1), 22, 24)
	_place(parent, b, pos, Vector2(44, 44))
	b.pressed.connect(on_press)
	var k := _txt(str(key), 11, UI_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_place(parent, k, pos + Vector2(0, 46), Vector2(44, 16))
	return b


func _icon(parent: Control, kind: String, pos: Vector2, sz: float) -> Control:
	var ic := Control.new()
	ic.set_script(SkillIcon)
	ic.kind = kind
	ic.accent = _accent
	_place(parent, ic, pos, Vector2(sz, sz))
	return ic


func _build_attr_page(page: Control) -> void:
	var gap := 18.0
	var cw := (page.size.x - gap) / 2
	var ch := (page.size.y - gap) / 2
	for i in TreeData.ATTR_ORDER.size():
		var id: String = TreeData.ATTR_ORDER[i]
		var d: Dictionary = TreeData.ATTRS[id]
		var card := _card(page, Vector2((i % 2) * (cw + gap), (i / 2) * (ch + gap)), Vector2(cw, ch))
		var ic := _icon(card, d["icon"], Vector2(20, 20), 52)
		_place(card, _txt(d["name"], 19, UI_TEXT), Vector2(86, 20), Vector2(200, 28))
		_place(card, _txt(d["desc"], 13, UI_MUTED), Vector2(86, 58), Vector2(cw - 106, 40))
		var val := _txt("0", 34, _accent, HORIZONTAL_ALIGNMENT_RIGHT)
		_place(card, val, Vector2(cw - 120, 14), Vector2(100, 44))
		var bar := _bar(0, TreeData.ATTR_MAX, _accent, 6)
		_place(card, bar, Vector2(20, ch - 96), Vector2(cw - 40, 6))
		var eff := _txt("", 14, UI_TEXT)
		_place(card, eff, Vector2(20, ch - 74), Vector2(cw - 100, 22))
		var nxt := _txt("", 13, UI_MUTED)
		_place(card, nxt, Vector2(20, ch - 50), Vector2(cw - 100, 22))
		var btn := _plus_btn(card, Vector2(cw - 64, ch - 78), i + 1, _spend_attr.bind(id))
		_attr_rows.append({"id": id, "val": val, "bar": bar, "eff": eff, "next": nxt, "btn": btn, "icon": ic})


func _build_skills_page(page: Control) -> void:
	var order := SkillData.order_for(GameState.selected_class)
	var gap := 12.0
	var ch := (page.size.y - gap * 3) / 4
	for i in order.size():
		var id: String = order[i]
		var d: Dictionary = SkillData.SKILLS[id]
		var card := _card(page, Vector2(0, i * (ch + gap)), Vector2(page.size.x, ch))
		var ic := _icon(card, d["icon"], Vector2(16, (ch - 56) / 2), 56)
		_place(card, _txt(d["name"], 18, UI_TEXT), Vector2(88, 12), Vector2(260, 26))
		var name_w: float = ThemeDB.fallback_font.get_string_size(d["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var key := _card(card, Vector2(88 + 12 + name_w, 15), Vector2(46, 22), Color(1, 1, 1, 0.07), 6)
		_place(key, _txt(SkillData.KEYS[i], 12, UI_MUTED, HORIZONTAL_ALIGNMENT_CENTER), Vector2.ZERO, Vector2(46, 22))
		var pips := []
		for k in SkillData.MAX_LEVEL:
			var pip := Panel.new()
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_place(card, pip, Vector2(page.size.x - 250 + k * 26, 20), Vector2(20, 8))
			pips.append(pip)
		var guide := _txt(SkillData.GUIDE.get(id, d["desc"]), 13, UI_TEXT)
		guide.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_place(card, guide, Vector2(88, 38), Vector2(page.size.x - 190, 36))
		var cur := _txt("", 12, Color(_accent.lightened(0.3), 0.95))
		_place(card, cur, Vector2(88, ch - 42), Vector2(page.size.x - 190, 18))
		var nxt := _txt("", 12, UI_MUTED)
		_place(card, nxt, Vector2(88, ch - 23), Vector2(page.size.x - 190, 18))
		var btn := _plus_btn(card, Vector2(page.size.x - 64, (ch - 60) / 2), i + 1, _spend.bind(id))
		_panel_rows.append({"id": id, "icon": ic, "pips": pips, "cur": cur, "next": nxt, "btn": btn, "unlock": SkillData.UNLOCK[i]})


func _build_virtue_page(page: Control) -> void:
	var gap := 14.0
	var cw := (page.size.x - gap * 3) / 4
	for i in TreeData.VIRTUE_ORDER.size():
		var b: String = TreeData.VIRTUE_ORDER[i]
		var v: Dictionary = TreeData.VIRTUES[b]
		var col: Color = v["color"]
		var x := i * (cw + gap)
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", _flat(col, 6))
		_place(page, dot, Vector2(x + 2, 10), Vector2(12, 12))
		_place(page, _txt(v["name"], 18, UI_TEXT), Vector2(x + 22, 2), Vector2(cw - 70, 28))
		var cnt := _txt("0/3", 14, UI_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		_place(page, cnt, Vector2(x + cw - 60, 4), Vector2(58, 24))
		var nodes := []
		var nh := 104.0
		for r in 3:
			var y := 42 + r * (nh + 22)
			if r > 0:
				var line := ColorRect.new()
				line.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_place(page, line, Vector2(x + cw / 2 - 1, y - 22), Vector2(2, 22))
				nodes[r - 1]["line_after"] = line
			var box := Panel.new()
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_place(page, box, Vector2(x, y), Vector2(cw, nh))
			var n: Dictionary = v["nodes"][r]
			var nl := _txt(n["name"], 15, UI_TEXT)
			_place(box, nl, Vector2(14, 8), Vector2(cw - 70, 24))
			var tag := _card(box, Vector2(cw - 54, 10), Vector2(42, 20), Color(1, 1, 1, 0.07), 10)
			_place(tag, _txt("Sv %d" % TreeData.TIER_LEVEL[r], 11, UI_MUTED, HORIZONTAL_ALIGNMENT_CENTER), Vector2.ZERO, Vector2(42, 20))
			var dl := _txt(n["desc"], 12, UI_MUTED)
			dl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			_place(box, dl, Vector2(14, 36), Vector2(cw - 26, nh - 42))
			nodes.append({"box": box, "name": nl, "desc": dl})
		var btn := Button.new()
		_place(page, btn, Vector2(x, page.size.y - 46), Vector2(cw, 42))
		btn.pressed.connect(_spend_virtue.bind(b))
		_virtue_cols.append({"id": b, "nodes": nodes, "btn": btn, "key": i + 1, "count": cnt})


func _set_tab(i: int) -> void:
	_tab = i
	for k in _tab_pages.size():
		_tab_pages[k].visible = k == i
		_tab_marks[k].visible = k == i
		var c := UI_TEXT if k == i else UI_MUTED
		for key in ["font_color", "font_hover_color", "font_pressed_color"]:
			_tab_btns[k].add_theme_color_override(key, c)
	_refresh_panel()


func _spend(id: String) -> void:
	if player and player.spend_point(id):
		_refresh_panel()


func _spend_attr(id: String) -> void:
	if player and player.spend_attr(id):
		_refresh_panel()


func _spend_virtue(b: String) -> void:
	if player and player.spend_virtue(b):
		_refresh_panel()


func _reset_tree() -> void:
	if player and player.reset_tree():
		_refresh_panel()


func _open_panel() -> void:
	_refresh_panel()
	_panel.visible = true
	get_tree().paused = true


func _close_panel() -> void:
	_panel.visible = false
	# Kapatan tuş (Esc) aynı karede oyunu menüye atmasın: duraklatmayı biraz sonra kaldır
	get_tree().create_timer(0.05, true).timeout.connect(func(): get_tree().paused = false)


func _unhandled_input(event: InputEvent) -> void:
	if not _panel or not _panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k == KEY_T or k == KEY_ESCAPE:
			_close_panel()
		elif k == KEY_TAB:
			_set_tab((_tab + (2 if event.shift_pressed else 1)) % 3)
		elif k >= KEY_1 and k <= KEY_4:
			var i := k - KEY_1
			if _tab == 0 and i < _attr_rows.size():
				_spend_attr(_attr_rows[i]["id"])
			elif _tab == 1 and i < _panel_rows.size():
				_spend(_panel_rows[i]["id"])
			elif _tab == 2 and i < _virtue_cols.size():
				_spend_virtue(_virtue_cols[i]["id"])
		else:
			return
		get_viewport().set_input_as_handled()


static func _fmt_stats(st: Dictionary) -> String:
	var names := {"bonus": "hız", "duration": "süre", "heal": "can", "damage": "hasar", "radius": "alan", "reduction": "azaltma",
		"distance": "mesafe", "absorb": "emilim", "dps": "hasar/sn", "speed": "hız", "pierce": "delme", "crit": "kritik",
		"range": "menzil", "amp": "ek hasar", "threshold": "eşik"}
	var parts := []
	for k in st:
		if k == "cooldown":
			continue
		var v = st[k]
		var txt := ""
		if k in ["bonus", "reduction", "crit", "amp", "threshold", "speed"]:
			txt = "%%%d" % int(round(v * 100))
		elif k in ["duration"]:
			txt = "%s sn" % str(v)
		elif k in ["radius", "distance", "range"]:
			txt = "%s m" % str(v)
		else:
			txt = str(v)
		parts.append("%s %s" % [names.get(k, k), txt])
	parts.append("bekleme %s sn" % str(st["cooldown"]))
	return ", ".join(parts)


static func _attr_effect(id: String, pts: int) -> String:
	var per: Dictionary = TreeData.ATTRS[id]["per"]
	match id:
		"guc":
			return "+%%%d hasar" % int(round(per["damage"] * pts * 100))
		"dayaniklilik":
			return "+%d can" % int(per["hp"] * pts)
		"ceviklik":
			return "+%%%d kritik, +%%%s hız" % [int(round(per["crit"] * pts * 100)), str(snappedf(per["speed"] * pts * 100, 0.1))]
		"irade":
			return "-%%%s yetenek bekleme" % str(snappedf(per["cooldown"] * pts * 100, 0.1))
	return ""


func _refresh_panel() -> void:
	if player == null:
		return
	var pts := [player.attr_points(), player.skill_points, player.virtue_points()]
	for i in _tab_btns.size():
		_tab_btns[i].text = TAB_NAMES[i] + ("  •%d" % pts[i] if pts[i] > 0 else "")
	# Kenar çubuğu
	_side_level.text = "Seviye %d" % player.level + ("   ·   %d / %d XP" % [_xp, _xp_need] if player.level < AttackData.MAX_CHAR_LEVEL else "   ·   en yüksek")
	_side_xp.max_value = maxf(_xp_need, 1)
	_side_xp.value = _xp
	_side_stats["hp"].text = "%d" % int(player.max_health)
	_side_stats["dmg"].text = "%%%d" % int(round(player.damage_mult() * 100))
	_side_stats["crit"].text = "%%%d" % int(round(player.base_crit * 100))
	_side_stats["speed"].text = "%.1f m/sn" % player.move_speed
	_side_stats["cd"].text = "%%%d" % int(round(player.cooldown_mult() * 100))
	for i in 3:
		var on: bool = pts[i] > 0
		_side_points[i]["n"].text = str(pts[i])
		_side_points[i]["n"].add_theme_color_override("font_color", _accent if on else UI_MUTED)
		_side_points[i]["chip"].add_theme_stylebox_override("panel", _flat(Color(_accent, 0.12) if on else Color(1, 1, 1, 0.04), 10, Color(_accent, 0.5) if on else UI_LINE, 1))

	for r in _attr_rows:
		var id: String = r["id"]
		var n: int = player.attrs[id]
		r["val"].text = str(n)
		r["bar"].value = n
		r["eff"].text = "Şu an: " + (_attr_effect(id, n) if n > 0 else "etkisi yok")
		r["next"].text = "Her puan: " + _attr_effect(id, 1)
		r["btn"].disabled = player.attr_points() <= 0 or n >= TreeData.ATTR_MAX

	for r in _panel_rows:
		var id: String = r["id"]
		var lv: int = player.skill_levels[id]
		var levels: Array = SkillData.SKILLS[id]["levels"]
		r["icon"].locked = lv <= 0
		r["icon"].queue_redraw()
		for k in r["pips"].size():
			r["pips"][k].add_theme_stylebox_override("panel", _flat(_accent if k < lv else Color(1, 1, 1, 0.1), 4))
		if lv <= 0:
			r["cur"].text = "Karakter seviyesi %d'de açılır" % r["unlock"]
			r["next"].text = "Sv 1:  %s" % _fmt_stats(levels[0])
			r["btn"].disabled = true
		else:
			r["cur"].text = "Şu an Sv %d:  %s" % [lv, _fmt_stats(levels[lv - 1])]
			r["next"].text = ("Sv %d olunca:  %s" % [lv + 1, _fmt_stats(levels[lv])]) if lv < SkillData.MAX_LEVEL else "En yüksek seviyede"
			r["btn"].disabled = player.skill_points <= 0 or lv >= SkillData.MAX_LEVEL

	for c in _virtue_cols:
		var b: String = c["id"]
		var col: Color = TreeData.VIRTUES[b]["color"]
		var taken: int = player.virtues[b]
		var block: String = player.virtue_block(b)
		c["count"].text = "%d/3" % taken
		for r in 3:
			var nd: Dictionary = c["nodes"][r]
			if r < taken:
				nd["box"].add_theme_stylebox_override("panel", _flat(Color(col, 0.16), 14, col, 2))
				nd["box"].modulate = Color.WHITE
				nd["desc"].add_theme_color_override("font_color", UI_TEXT)
			elif r == taken and block == "":
				nd["box"].add_theme_stylebox_override("panel", _flat(UI_CARD, 14, Color(1, 1, 1, 0.55), 1))
				nd["box"].modulate = Color.WHITE
				nd["desc"].add_theme_color_override("font_color", UI_MUTED)
			else:
				nd["box"].add_theme_stylebox_override("panel", _flat(UI_CARD, 14, UI_LINE, 1))
				nd["box"].modulate = Color(1, 1, 1, 0.45)
				nd["desc"].add_theme_color_override("font_color", UI_MUTED)
			if nd.has("line_after"):
				nd["line_after"].color = col if r < taken - 1 else Color(1, 1, 1, 0.12)
		var btn: Button = c["btn"]
		btn.disabled = block != ""
		_style_btn(btn, col, Color(0.08, 0.08, 0.1), 12, 15)
		if taken >= 3:
			btn.text = "Tamamlandı"
		elif block == "":
			btn.text = "Al   [%d]" % c["key"]
		elif block == "puan yok":
			btn.text = "Erdem puanı yok"
		else:
			btn.text = "%s'de açılır" % block

	var cost: int = player.reset_cost()
	_reset_btn.disabled = not player.near_hearth or player.ash < cost
	_reset_info.text = ("%d Kül özü" % cost) + ("" if player.near_hearth else "  ·  yalnızca Ocak'ta")


# ---------------------------------------------------------------- Yetenek açıklama kartı (simge üzerine gelince)

func _build_tooltip(root: Control) -> void:
	_tip = PanelContainer.new()
	var sb := _flat(Color(0.07, 0.08, 0.105, 0.97), 12, Color(1, 1, 1, 0.12), 1)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 12
	_tip.add_theme_stylebox_override("panel", sb)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_child(box)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	_tip_title = _txt("", 17, UI_TEXT)
	_tip_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_tip_title)
	_tip_key = _txt("", 13, _accent, HORIZONTAL_ALIGNMENT_RIGHT)
	head.add_child(_tip_key)
	_tip_body = _txt("", 14, UI_TEXT)
	_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	_tip_body.custom_minimum_size = Vector2(360, 0)
	box.add_child(_tip_body)
	_tip_stats = _txt("", 12, UI_MUTED)
	_tip_stats.autowrap_mode = TextServer.AUTOWRAP_WORD
	_tip_stats.custom_minimum_size = Vector2(360, 0)
	box.add_child(_tip_stats)
	# Kendi katmanında: Ocak yazıları ve uyarılar kartın üstüne binmesin
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	layer.add_child(_tip)


func _show_tip(def: Dictionary, holder: Control) -> void:
	if _tip == null or player == null or get_tree().paused:
		return
	var id: String = def.get("id", "")
	var cid: String = GameState.selected_class
	var key: String = def.get("key", "")
	var body := ""
	var stats := ""
	if id == "combo" or id == "heavy":
		body = SkillData.BASIC_GUIDE.get(cid, SkillData.BASIC_GUIDE["kutsal_savasci"])[id]
	elif id == "dash":
		body = SkillData.DASH_GUIDE
	elif id == "potion":
		body = "Canının bir kısmını hemen yeniler. Ocak'ta iksirlerin dolar; Kül özüyle kapasiteyi artırabilirsin."
	elif id == "potion2":
		body = "Henüz bulunmadı. Yolculukta açılacak (yakında)."
	elif id == "mount":
		body = "Kül Kısrak'a binip hızlı dolaşırsın. Binek savaşmaz: saldırınca ya da hasar alınca inersin."
	elif SkillData.SKILLS.has(id):
		body = SkillData.GUIDE.get(id, SkillData.SKILLS[id]["desc"])
		var lv: int = player.skill_levels.get(id, 0)
		var levels: Array = SkillData.SKILLS[id]["levels"]
		if lv <= 0:
			stats = "Karakter seviyesi %d'de açılır." % def.get("unlock", 1)
		else:
			stats = "Sv %d/%d:  %s" % [lv, SkillData.MAX_LEVEL, _fmt_stats(levels[lv - 1])]
			stats += "\nGüçlendirmek için T > Yetenekler"
	if body == "":
		return
	_tip_title.text = def.get("name", "")
	_tip_key.text = key
	_tip_body.text = body
	_tip_stats.text = stats
	_tip_stats.visible = stats != ""
	_tip_for = holder
	_tip.size = Vector2.ZERO
	_tip.visible = true
	_place_tip.call_deferred()


func _place_tip() -> void:
	if _tip_for == null or not is_instance_valid(_tip_for) or not _tip.visible:
		return
	var vp := get_viewport().get_visible_rect().size
	var r := _tip_for.get_global_rect()
	var pos := Vector2(r.position.x + r.size.x / 2 - _tip.size.x / 2, r.position.y - _tip.size.y - 34)
	pos.x = clampf(pos.x, 8, vp.x - _tip.size.x - 8)
	pos.y = maxf(pos.y, 8)
	_tip.position = pos


func _hide_tip() -> void:
	_tip_for = null
	if _tip:
		_tip.visible = false

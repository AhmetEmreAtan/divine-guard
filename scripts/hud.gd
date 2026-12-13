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
var _slots := []  # her biri: {def, icon, shade, cd_label, sub_label, frame}
var _center: Label
var _help: Label
var _accent := GOLD
var _xp := 0
var _xp_need := 40
var _level := 1
var _xp_draw: Control
var _panel: Control
var _panel_rows := []
var _panel_points: Label
var _tab := 0
var _tab_pages: Array = []
var _tab_btns: Array = []
var _attr_rows := []
var _virtue_cols := []
var _reset_btn: Button
var _reset_info: Label
const TAB_NAMES := ["Nitelikler", "Yetenekler", "Erdemler"]
const PANEL_W := 860.0
const PANEL_H := 560.0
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

	_help = _label("WASD hareket · Fare nişan · Sol tık kombo · Sağ tık ağır saldırı · Boşluk zıplama · Ctrl/Q atılma · Shift C X Z yetenekler · 1 iksir · E Ocak · V binek · T karakter ağacı · L +1 seviye (test) · Esc menü", 13, TEXT)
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
		[{"kind": "potion", "key": "1", "name": "Can iksiri"}, Color("d8343f")],
		[{"kind": "potion", "key": "2", "name": "Işık iksiri"}, Color("e0a030")],
		[{"kind": "mount", "key": "V", "name": "Kül Kısrak"}, Color("c9a27e")],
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


func show_dialog(who: String, text: String) -> void:
	if text == "":
		return
	_dialog_name.text = who
	_dialog_text.text = text
	_dialog.visible = true
	_dialog_t = 7.0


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
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(dim)

	var frame := Control.new()
	frame.set_script(OrnateFrame)
	frame.gem_color = _accent
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.size = Vector2(PANEL_W, PANEL_H)
	frame.position = -frame.size / 2
	_panel.add_child(frame)

	var cls: Dictionary = ClassData.CLASSES.get(GameState.selected_class, {})
	var title := _label("Alden · %s" % cls.get("name", ""), 24, GOLD)
	title.position = Vector2(0, 18)
	title.size = Vector2(PANEL_W, 30)
	frame.add_child(title)
	_panel_points = _label("", 15, TEXT)
	_panel_points.position = Vector2(0, 50)
	_panel_points.size = Vector2(PANEL_W, 22)
	frame.add_child(_panel_points)

	for i in TAB_NAMES.size():
		var b := Button.new()
		b.text = TAB_NAMES[i]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(190, 34)
		b.position = Vector2(PANEL_W / 2 - 300 + i * 205, 80)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(_set_tab.bind(i))
		frame.add_child(b)
		_tab_btns.append(b)
		var page := Control.new()
		page.position = Vector2(0, 124)
		page.size = Vector2(PANEL_W, 380)
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(page)
		_tab_pages.append(page)

	_build_attr_page(_tab_pages[0])
	_build_skills_page(_tab_pages[1])
	_build_virtue_page(_tab_pages[2])

	var hint := _label("Tab sekme değiştir · Tıkla veya 1-4 ile puan harca · T / Esc kapat", 13, Color(TEXT, 0.7))
	hint.position = Vector2(30, PANEL_H - 40)
	hint.size = Vector2(500, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	frame.add_child(hint)
	_reset_btn = Button.new()
	_reset_btn.text = "Sıfırla"
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_reset_btn.size = Vector2(100, 30)
	_reset_btn.position = Vector2(PANEL_W - 130, PANEL_H - 46)
	_reset_btn.pressed.connect(_reset_tree)
	frame.add_child(_reset_btn)
	_reset_info = _label("", 12, Color(TEXT, 0.75))
	_reset_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_reset_info.position = Vector2(PANEL_W - 540, PANEL_H - 42)
	_reset_info.size = Vector2(400, 20)
	frame.add_child(_reset_info)
	_set_tab(0)


func _row_widgets(page: Control, y: float, icon: String, key: int, title: String, on_press: Callable) -> Dictionary:
	var ic := Control.new()
	ic.set_script(SkillIcon)
	ic.kind = icon
	ic.accent = _accent
	ic.position = Vector2(40, y)
	ic.size = Vector2(60, 60)
	page.add_child(ic)
	var name := _label("[%d] %s" % [key, title], 18, GOLD)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.position = Vector2(118, y)
	name.size = Vector2(560, 24)
	page.add_child(name)
	var info := _label("", 13, TEXT)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.position = Vector2(118, y + 26)
	info.size = Vector2(580, 40)
	page.add_child(info)
	var btn := Button.new()
	btn.text = "+"
	btn.position = Vector2(PANEL_W - 130, y + 12)
	btn.size = Vector2(80, 36)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 20)
	btn.pressed.connect(on_press)
	page.add_child(btn)
	return {"icon": ic, "name": name, "info": info, "btn": btn}


func _build_attr_page(page: Control) -> void:
	for i in TreeData.ATTR_ORDER.size():
		var id: String = TreeData.ATTR_ORDER[i]
		var d: Dictionary = TreeData.ATTRS[id]
		var r := _row_widgets(page, 8 + i * 90, d["icon"], i + 1, d["name"], _spend_attr.bind(id))
		r["id"] = id
		_attr_rows.append(r)


func _build_skills_page(page: Control) -> void:
	var order := SkillData.order_for(GameState.selected_class)
	for i in order.size():
		var id: String = order[i]
		var d: Dictionary = SkillData.SKILLS[id]
		var r := _row_widgets(page, 8 + i * 90, d["icon"], i + 1, "%s  (%s)" % [d["name"], SkillData.KEYS[i]], _spend.bind(id))
		r["id"] = id
		r["unlock"] = SkillData.UNLOCK[i]
		_panel_rows.append(r)


func _build_virtue_page(page: Control) -> void:
	var col_w := 190.0
	var gap := 14.0
	var x0 := (PANEL_W - (col_w * 4 + gap * 3)) / 2
	for i in TreeData.VIRTUE_ORDER.size():
		var b: String = TreeData.VIRTUE_ORDER[i]
		var v: Dictionary = TreeData.VIRTUES[b]
		var x := x0 + i * (col_w + gap)
		var head := _label("%s" % v["name"], 19, v["color"])
		head.position = Vector2(x, 0)
		head.size = Vector2(col_w, 24)
		page.add_child(head)
		var boxes := []
		for r in 3:
			var y := 32 + r * 96
			if r > 0:
				var line := ColorRect.new()
				line.position = Vector2(x + col_w / 2 - 2, y - 14)
				line.size = Vector2(4, 14)
				line.color = Color(v["color"], 0.5)
				page.add_child(line)
			var box := Panel.new()
			box.position = Vector2(x, y)
			box.size = Vector2(col_w, 82)
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			page.add_child(box)
			var n: Dictionary = v["nodes"][r]
			var nl := _label(n["name"], 15, GOLD)
			nl.position = Vector2(6, 4)
			nl.size = Vector2(col_w - 12, 20)
			box.add_child(nl)
			var dl := _label(n["desc"], 12, TEXT)
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD
			dl.position = Vector2(8, 26)
			dl.size = Vector2(col_w - 16, 52)
			dl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			box.add_child(dl)
			var tier := _label("Sv %d" % TreeData.TIER_LEVEL[r], 11, Color(TEXT, 0.6))
			tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tier.position = Vector2(col_w - 56, 5)
			tier.size = Vector2(50, 16)
			box.add_child(tier)
			boxes.append({"box": box, "name": nl, "desc": dl})
		var btn := Button.new()
		btn.position = Vector2(x + 20, 326)
		btn.size = Vector2(col_w - 40, 34)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_spend_virtue.bind(b))
		page.add_child(btn)
		_virtue_cols.append({"id": b, "boxes": boxes, "btn": btn, "key": i + 1})


func _set_tab(i: int) -> void:
	_tab = i
	for k in _tab_pages.size():
		_tab_pages[k].visible = k == i
		_tab_btns[k].button_pressed = k == i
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


func _box_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(6)
	return sb


func _refresh_panel() -> void:
	if player == null:
		return
	_panel_points.text = "Seviye %d   ·   Nitelik puanı %d   ·   Yetenek puanı %d   ·   Erdem puanı %d" % [
		player.level, player.attr_points(), player.skill_points, player.virtue_points()]
	for i in _tab_btns.size():
		var n: int = [player.attr_points(), player.skill_points, player.virtue_points()][i]
		_tab_btns[i].text = TAB_NAMES[i] + (" (%d)" % n if n > 0 else "")

	for r in _attr_rows:
		var id: String = r["id"]
		var pts: int = player.attrs[id]
		r["name"].text = "[%d] %s   %d" % [TreeData.ATTR_ORDER.find(id) + 1, TreeData.ATTRS[id]["name"], pts]
		var t := "%s. Şu an: %s" % [TreeData.ATTRS[id]["desc"], _attr_effect(id, pts) if pts > 0 else "etkisi yok"]
		t += "\nSonraki puan: %s" % _attr_effect(id, 1)
		r["info"].text = t
		r["btn"].disabled = player.attr_points() <= 0 or pts >= TreeData.ATTR_MAX

	for r in _panel_rows:
		var id: String = r["id"]
		var lv: int = player.skill_levels[id]
		var levels: Array = SkillData.SKILLS[id]["levels"]
		var desc: String = SkillData.SKILLS[id]["desc"]
		r["icon"].locked = lv <= 0
		r["icon"].queue_redraw()
		if lv <= 0:
			r["info"].text = "%s\nKarakter seviyesi %d'de açılır." % [desc, r["unlock"]]
			r["btn"].disabled = true
		else:
			var t := "Sv %d/%d: %s" % [lv, SkillData.MAX_LEVEL, _fmt_stats(levels[lv - 1])]
			if lv < SkillData.MAX_LEVEL:
				t += "\nSv %d: %s" % [lv + 1, _fmt_stats(levels[lv])]
			r["info"].text = t
			r["btn"].disabled = player.skill_points <= 0 or lv >= SkillData.MAX_LEVEL

	for c in _virtue_cols:
		var b: String = c["id"]
		var col: Color = TreeData.VIRTUES[b]["color"]
		var taken: int = player.virtues[b]
		var block: String = player.virtue_block(b)
		for r in 3:
			var bx: Dictionary = c["boxes"][r]
			if r < taken:
				bx["box"].add_theme_stylebox_override("panel", _box_style(Color(col, 0.3), col, 2))
				bx["box"].modulate = Color.WHITE
			elif r == taken and block == "":
				bx["box"].add_theme_stylebox_override("panel", _box_style(Color(0.08, 0.07, 0.06, 0.9), Color(GOLD, 0.95), 2))
				bx["box"].modulate = Color.WHITE
			else:
				bx["box"].add_theme_stylebox_override("panel", _box_style(Color(0.05, 0.05, 0.05, 0.85), Color(col, 0.25), 1))
				bx["box"].modulate = Color(1, 1, 1, 0.55)
		var btn: Button = c["btn"]
		btn.disabled = block != ""
		if taken >= 3:
			btn.text = "Tamamlandı"
		elif block == "":
			btn.text = "[%d] Al" % c["key"]
		else:
			btn.text = block

	var cost: int = player.reset_cost()
	_reset_btn.disabled = not player.near_hearth or player.ash < cost
	_reset_info.text = ("Tüm puanları geri al: %d Kül özü" % cost) + ("" if player.near_hearth else " (yalnızca Ocak'ta)")

extends CanvasLayer
## Basit arayüz: can barı, dalga, skor, kontroller ve oyun sonu ekranı.

var _hp_bar: ProgressBar
var _hp_label: Label
var _wave_label: Label
var _score_label: Label
var _center: Label

const SkillData := preload("res://scripts/skill_data.gd")
var player: Node
var _skill_labels := {}


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var box := VBoxContainer.new()
	box.position = Vector2(20, 16)
	root.add_child(box)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(260, 22)
	_hp_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.2, 0.25)
	_hp_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_hp_bar)
	_hp_label = _make_label(16)
	box.add_child(_hp_label)
	_wave_label = _make_label(20)
	box.add_child(_wave_label)
	_score_label = _make_label(20)
	box.add_child(_score_label)

	var help := _make_label(14)
	help.text = "WASD: hareket   Fare: nişan   Sol tık: kombo 1-2-3   Sağ tık: sert vuruş   Boşluk: atılma   Shift C X Z: yetenekler   L: yetenek seviyesi (test)   Esc: ana menü"
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.position = Vector2(20, -36)
	help.modulate = Color(1, 1, 1, 0.75)
	root.add_child(help)

	# Yetenek çubuğu (alt orta)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.position = Vector2(-330, -120)
	root.add_child(bar)
	for id in SkillData.ORDER:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(155, 62)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.08, 0.12, 0.8)
		sb.border_color = Color(1.0, 0.85, 0.4)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 8
		sb.content_margin_top = 4
		panel.add_theme_stylebox_override("panel", sb)
		var l := _make_label(14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(l)
		bar.add_child(panel)
		_skill_labels[id] = l

	_center = _make_label(36)
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center.visible = false
	root.add_child(_center)


func _make_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	return l


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	for id in SkillData.ORDER:
		var data: Dictionary = SkillData.SKILLS[id]
		var cd: float = player.skill_cooldowns[id]
		var state := "Hazır" if cd <= 0.0 else "%.1f sn" % cd
		if id == "divine_speed" and player.speed_timer > 0.0:
			state = "Aktif %.1f" % player.speed_timer
		elif id == "guardian_aura" and player.aura_timer > 0.0:
			state = "Aktif %.1f" % player.aura_timer
		var l: Label = _skill_labels[id]
		l.text = "[%s] %s\nSv %d   %s" % [data["key"], data["name"], player.skill_levels[id], state]
		l.modulate = Color.WHITE if cd <= 0.0 else Color(0.6, 0.6, 0.65)


func set_health(current: float, maximum: float) -> void:
	_hp_bar.max_value = maximum
	_hp_bar.value = current
	_hp_label.text = "Can: %d / %d" % [int(current), int(maximum)]


func set_wave(w: int) -> void:
	_wave_label.text = "Dalga %d" % w
	_center.text = "Dalga %d" % w
	_center.visible = true
	var tw := create_tween()
	_center.modulate.a = 1.0
	tw.tween_interval(1.0)
	tw.tween_property(_center, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): _center.visible = false)


func set_score(s: int) -> void:
	_score_label.text = "Skor: %d" % s


func show_game_over(score: int, wave: int) -> void:
	_center.text = "Yenildin!\nSkor: %d   Dalga: %d\n\nR: yeniden başla   Esc: ana menü" % [score, wave]
	_center.modulate.a = 1.0
	_center.visible = true

extends Control
## Giriş ekranı ve sınıf (ilahi yol) seçme ekranı. Arayüz tamamen koddan kurulur.

const ClassData := preload("res://scripts/class_data.gd")
const GameState := preload("res://scripts/game_state.gd")

const GOLD := Color(1.0, 0.84, 0.4)

var _title_screen: Control
var _select_screen: Control
var _cards := {}
var _selected := ""
var _start_button: Button
var _info_label: Label


func _ready() -> void:
	theme = _make_theme()
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.06, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_add_light_rays()
	_build_title_screen()
	_build_select_screen()
	_show_title()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _title_screen.visible and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_show_select()
	elif _select_screen.visible:
		if event.keycode == KEY_ESCAPE:
			_show_title()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _start_button.disabled:
			_start_game()


# ---------------------------------------------------------------- Giriş ekranı

func _build_title_screen() -> void:
	_title_screen = VBoxContainer.new()
	_title_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_screen.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_screen.add_theme_constant_override("separation", 18)
	add_child(_title_screen)

	var title := _label("DIVINE GUARD", 84, GOLD)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.35, 0.2, 0.0))
	_title_screen.add_child(title)
	_title_screen.add_child(_label("Tanrının seçtiği muhafız, kasabayı koru.", 22, Color(0.85, 0.85, 0.9)))

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 40
	_title_screen.add_child(spacer)

	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	_title_screen.add_child(buttons)
	var start := _button("Yeni Oyun", _show_select)
	buttons.add_child(start)
	buttons.add_child(_button("Çıkış", func(): get_tree().quit()))
	for b in buttons.get_children():
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.call_deferred("grab_focus")

	var ver := _label("Prototip v0.2", 14, Color(1, 1, 1, 0.4))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-140, -34)
	add_child(ver)


# ---------------------------------------------------------------- Sınıf seçme ekranı

func _build_select_screen() -> void:
	_select_screen = VBoxContainer.new()
	_select_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_select_screen.alignment = BoxContainer.ALIGNMENT_CENTER
	_select_screen.add_theme_constant_override("separation", 22)
	add_child(_select_screen)

	_select_screen.add_child(_label("İlahi yolunu seç", 44, GOLD))
	_select_screen.add_child(_label("Tanrının Alden'e verdiği güç, seçtiğin yolla şekillenir.", 18, Color(0.8, 0.8, 0.85)))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_select_screen.add_child(row)
	for id in ClassData.ORDER:
		var card := _make_card(id)
		row.add_child(card)
		_cards[id] = card

	_info_label = _label("", 16, Color(0.85, 0.85, 0.9))
	_select_screen.add_child(_info_label)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	_select_screen.add_child(buttons)
	buttons.add_child(_button("Geri", _show_title))
	_start_button = _button("Başla", _start_game)
	buttons.add_child(_start_button)


func _make_card(id: String) -> PanelContainer:
	var data: Dictionary = ClassData.CLASSES[id]
	var playable: bool = data["playable"]
	var c: Color = data["color"]

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(265, 360)
	card.add_theme_stylebox_override("panel", _card_style(c, false, playable))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.double_click and playable:
				_select(id)
				_start_game()
			else:
				_select(id))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)

	# Sınıf simgesi: renkli daire + silah adı
	var icon := Panel.new()
	icon.custom_minimum_size = Vector2(72, 72)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var isb := StyleBoxFlat.new()
	isb.bg_color = c.darkened(0.55)
	isb.border_color = c
	isb.set_border_width_all(3)
	isb.set_corner_radius_all(36)
	icon.add_theme_stylebox_override("panel", isb)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)
	var initial := _label(String(data["name"]).substr(0, 1), 34, c)
	initial.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.add_child(initial)

	box.add_child(_label(data["name"], 24, c))
	box.add_child(_label("%s  ·  %s" % [data["role"], data["weapon"]], 14, Color(0.8, 0.8, 0.85)))

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sep)
	for s in data["skills"]:
		var l := _label(s, 14, Color(0.9, 0.9, 0.95))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(filler)
	box.add_child(_label("Oynanabilir" if playable else "Yakında", 18, Color(0.5, 1.0, 0.6) if playable else Color(1, 1, 1, 0.45)))

	if not playable:
		card.modulate = Color(0.7, 0.7, 0.75)
	return card


func _select(id: String) -> void:
	_selected = id
	for other in _cards:
		var d: Dictionary = ClassData.CLASSES[other]
		_cards[other].add_theme_stylebox_override("panel", _card_style(d["color"], other == id, d["playable"]))
	var data: Dictionary = ClassData.CLASSES[id]
	_start_button.disabled = not data["playable"]
	if data["playable"]:
		_info_label.text = "%s seçildi. Başlamak için Başla'ya bas." % data["name"]
	else:
		_info_label.text = "%s henüz hazır değil. Şimdilik Kutsal Savaşçı oynanabilir." % data["name"]


func _start_game() -> void:
	if _selected == "" or not ClassData.CLASSES[_selected]["playable"]:
		return
	GameState.selected_class = _selected
	get_tree().change_scene_to_file("res://main.tscn")


func _show_title() -> void:
	_title_screen.visible = true
	_select_screen.visible = false


func _show_select() -> void:
	_title_screen.visible = false
	_select_screen.visible = true
	_select(GameState.selected_class)


# ---------------------------------------------------------------- Yardımcılar

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 52)
	b.pressed.connect(callback)
	return b


func _card_style(c: Color, selected: bool, playable: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.15, 0.95) if not selected else c.darkened(0.78)
	sb.border_color = c if selected else (c.darkened(0.4) if playable else Color(0.3, 0.3, 0.35))
	sb.set_border_width_all(4 if selected else 2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	if selected:
		sb.shadow_color = Color(c, 0.45)
		sb.shadow_size = 14
	return sb


func _make_theme() -> Theme:
	var t := Theme.new()
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.14, 0.12, 0.08)
	normal.border_color = GOLD.darkened(0.3)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.25, 0.2, 0.1)
	hover.border_color = GOLD
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.1, 0.1, 0.12)
	disabled.border_color = Color(0.3, 0.3, 0.3)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", hover)
	t.set_stylebox("focus", "Button", hover)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_font_size("font_size", "Button", 22)
	t.set_color("font_color", "Button", GOLD)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.45))
	return t


## Arka plan için yukarıdan inen soluk ışık huzmeleri.
func _add_light_rays() -> void:
	for i in 5:
		var ray := ColorRect.new()
		ray.color = Color(1.0, 0.85, 0.5, 0.035)
		ray.size = Vector2(140 + i * 30, 1400)
		ray.position = Vector2(180 + i * 230, -300)
		ray.rotation = deg_to_rad(18)
		ray.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ray)

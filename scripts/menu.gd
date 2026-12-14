extends Control
## Giriş ekranı ve sınıf (ilahi yol) seçme ekranı. Arayüz tamamen koddan kurulur.
## Arka planda gün batımında Ocak Köyü ve onu tepeden izleyen Alden (scripts/ui/title_backdrop.gd).

const ClassData := preload("res://scripts/class_data.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const GameState := preload("res://scripts/game_state.gd")
const Settings := preload("res://scripts/settings.gd")
const ModelPreview := preload("res://scripts/ui/model_preview.gd")
const TitleBackdrop := preload("res://scripts/ui/title_backdrop.gd")
const TitleEmblem := preload("res://scripts/ui/title_emblem.gd")
const OrnateFrame := preload("res://scripts/ui/ornate_frame.gd")

const GOLD := Color(1.0, 0.84, 0.4)
const VERSION := "Prototip v0.4"

## Giriş ekranının altında sırayla beliren sözler (hikâyeden).
const QUOTES := [
	["Ocak yandıkça Solgunluk bu köye giremez.", "Elara"],
	["Şafak Dişi paslanmış olabilir, ama hâlâ keser.", "Mira"],
	["Aurel bizi unutmadı. Sadece bir muhafız bekliyor.", "Elara"],
	["Kül Ovası'nda ölüler bile uyumuyor artık.", "Bram"],
	["Kristalin beş parçası, beş karanlık yerde.", "Eski Muhafız sözü"],
	["Abi, Ocak'ın ateşi bu gece daha parlak mı?", "Tobi"],
]

## Kontroller penceresi: [tuş, iş]
const CONTROLS := [
	["WASD / Ok tuşları", "Hareket"],
	["Fare", "Nişan al"],
	["Sol tık / J", "Kombo saldırı"],
	["Sağ tık / U", "Ağır saldırı"],
	["Boşluk", "Zıpla"],
	["Q / Ctrl / K", "Atılma (hasar almazsın)"],
	["Shift · C · X · Z", "Sınıf yetenekleri"],
	["1", "Can iksiri"],
	["E", "Etkileşim (Ocak, köylüler)"],
	["G", "Ocak: iksir +1 · Mira: silah bileme"],
	["V", "Kül Kısrak'a bin / in"],
	["M", "Dünya haritası"],
	["T", "Karakter ağacı"],
	["P · - / +", "Müzik aç-kapat · ses"],
	["Esc", "Kaydet ve menüye dön"],
]

var _title_screen: Control
var _select_screen: Control
var _backdrop: SubViewportContainer
var _dim: ColorRect
var _panel_layer: Control
var _controls_panel: Control
var _settings_panel: Control
var _quote_label: Label
var _quote_i := 0
var _menu_buttons: Array[Button] = []
var _cards := {}
var _selected := ""
var _has_save := false
var _start_button: Button
var _info_label: Label
var _preview: SubViewportContainer
var _preview_name: Label
var _preview_role: Label


func _ready() -> void:
	Settings.load_and_apply()
	theme = _make_theme()
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.05, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var save: Dictionary = SaveGame.load_data()
	_backdrop = SubViewportContainer.new()
	_backdrop.set_script(TitleBackdrop)
	if not save.is_empty():
		_backdrop.hearth_level = clampi(int(save.get("hearth_level", 1)), 3, 6)
		_backdrop.hero_class = save.get("class_id", "alden")
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_add_vignette()

	# Sınıf seçiminde arka plan kararır
	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.025, 0.04, 0.72)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_build_title_screen(save)
	_build_select_screen()
	_show_title()
	_fade_in()
	Music.play("menu")
	# Hikâye girişinden dönüldü: Aurel'in sunduğu yollardan birini seç
	if GameState.intro_to_select:
		GameState.intro_to_select = false
		_show_select()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _title_screen.visible:
		if event.keycode == KEY_ESCAPE and _panel_layer.visible:
			_close_panels()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not _panel_layer.visible:
			if _has_save:
				_continue_game()
			else:
				_new_game()
	elif _select_screen.visible:
		if event.keycode == KEY_ESCAPE:
			_show_title()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _start_button.disabled:
			_start_game()
		elif event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
			# Ok tuşlarıyla sınıflar arasında gezin
			var order: Array = ClassData.ORDER
			var i := order.find(_selected)
			var step := -1 if event.keycode in [KEY_LEFT, KEY_A] else 1
			_select(order[(i + step + order.size()) % order.size()])
		elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
			_select(ClassData.ORDER[event.keycode - KEY_1])


# ---------------------------------------------------------------- Giriş ekranı

func _build_title_screen(save: Dictionary) -> void:
	_title_screen = Control.new()
	_title_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_screen)

	# Sol sütun: arma, logo, alt başlık, menü
	var col := VBoxContainer.new()
	col.position = Vector2(84, 30)
	col.custom_minimum_size = Vector2(430, 0)
	col.add_theme_constant_override("separation", 0)
	_title_screen.add_child(col)

	var emblem_row := CenterContainer.new()
	emblem_row.custom_minimum_size = Vector2(430, 136)
	col.add_child(emblem_row)
	var emblem := Control.new()
	emblem.set_script(TitleEmblem)
	emblem.custom_minimum_size = Vector2(136, 136)
	emblem_row.add_child(emblem)

	var logo_font := FontVariation.new()
	logo_font.base_font = ThemeDB.fallback_font
	logo_font.variation_embolden = 0.9
	logo_font.spacing_glyph = 7
	var t1 := _label("DIVINE", 70, GOLD)
	var t2 := _label("GUARD", 70, GOLD)
	for t in [t1, t2]:
		t.add_theme_font_override("font", logo_font)
		t.add_theme_constant_override("outline_size", 14)
		t.add_theme_color_override("font_outline_color", Color(0.22, 0.12, 0.03))
		t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		t.add_theme_constant_override("shadow_offset_y", 5)
		t.add_theme_constant_override("shadow_offset_x", 0)
		t.add_theme_constant_override("line_spacing", -12)
		col.add_child(t)
	t1.custom_minimum_size.y = 72
	t2.custom_minimum_size.y = 72
	t2.add_theme_color_override("font_color", Color(1.0, 0.92, 0.66))

	var sub_font := FontVariation.new()
	sub_font.base_font = ThemeDB.fallback_font
	sub_font.spacing_glyph = 3
	var sub := _label("ŞAFAK KRİSTALİ'NİN SON MUHAFIZI", 15, Color(0.95, 0.85, 0.7))
	sub.add_theme_font_override("font", sub_font)
	col.add_child(sub)
	col.add_child(_divider(430))

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 8
	col.add_child(spacer)

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	col.add_child(buttons)
	if not save.is_empty():
		var cname: String = ClassData.CLASSES.get(save.get("class_id", ""), {}).get("name", "?")
		var cont := _menu_button("Devam et", _continue_game,
			"Sv %d %s  ·  Ocak Sv %d" % [int(save.get("level", 1)), cname, int(save.get("hearth_level", 1))])
		buttons.add_child(cont)
		_has_save = true
	buttons.add_child(_menu_button("Yeni oyun", _new_game, "Mevcut kayıt silinir" if _has_save else ""))
	buttons.add_child(_menu_button("Kontroller", func(): _open_panel(_controls_panel)))
	buttons.add_child(_menu_button("Ayarlar", func(): _open_panel(_settings_panel)))
	if not OS.has_feature("web"):
		buttons.add_child(_menu_button("Çıkış", func(): get_tree().quit()))
	_menu_buttons[0].call_deferred("grab_focus")

	# Alt: hikâyeden sözler, sürüm
	_quote_label = _label("", 17, Color(0.96, 0.9, 0.8))
	_quote_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_quote_label.position = Vector2(-450, -62)
	_quote_label.size = Vector2(900, 30)
	_title_screen.add_child(_quote_label)
	_next_quote()

	var ver := _label("%s  ·  Godot 4.3" % VERSION, 13, Color(1, 1, 1, 0.45))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-260, -30)
	ver.size = Vector2(240, 20)
	_title_screen.add_child(ver)
	var hint := _label("Enter: başla  ·  Fare ya da ok tuşlarıyla seç", 13, Color(1, 1, 1, 0.45))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(24, -30)
	hint.size = Vector2(400, 20)
	_title_screen.add_child(hint)

	_build_panels()


func _menu_button(text: String, callback: Callable, sub := "") -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(330, 56 if sub != "" else 46)
	b.add_theme_stylebox_override("normal", _menu_style(false))
	b.add_theme_stylebox_override("hover", _menu_style(true))
	b.add_theme_stylebox_override("focus", _menu_style(true))
	b.add_theme_stylebox_override("pressed", _menu_style(true))
	b.add_theme_font_size_override("font_size", 27)
	b.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	b.add_theme_constant_override("outline_size", 5)
	b.pressed.connect(callback)
	if sub != "":
		var l := _label(sub, 13, Color(0.85, 0.78, 0.65, 0.85))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = Vector2(46, 34)
		l.size = Vector2(280, 18)
		b.add_child(l)
		(b.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_bottom = 18
		for st in ["hover", "focus", "pressed"]:
			(b.get_theme_stylebox(st) as StyleBoxFlat).content_margin_bottom = 18
	# Üzerine gelince / seçiliyken soldaki kristal işareti
	var gem := Control.new()
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem.position = Vector2(20, 23)
	gem.visible = false
	gem.draw.connect(func(): OrnateFrame.draw_gem(gem, Vector2.ZERO, 6.0, Color(1.0, 0.8, 0.35)))
	b.add_child(gem)
	var show := func(on: bool):
		gem.visible = on or b.has_focus() or b.is_hovered()
	b.mouse_entered.connect(func(): b.grab_focus())
	b.focus_entered.connect(func(): show.call(true))
	b.focus_exited.connect(func(): show.call(false))
	_menu_buttons.append(b)
	return b


func _menu_style(active: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.content_margin_left = 46
	sb.content_margin_right = 16
	if active:
		sb.bg_color = Color(0.35, 0.22, 0.08, 0.55)
		sb.border_color = Color(GOLD, 0.9)
		sb.border_width_left = 3
		sb.set_corner_radius_all(3)
		sb.shadow_color = Color(1.0, 0.7, 0.3, 0.12)
		sb.shadow_size = 8
	else:
		sb.bg_color = Color(0, 0, 0, 0)
	return sb


## Altın çizgi, ortada küçük kristal.
func _divider(w: float) -> Control:
	var d := Control.new()
	d.custom_minimum_size = Vector2(w, 22)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.draw.connect(func():
		var y := 11.0
		var m := w / 2.0
		for i in 2:
			var sgn := -1.0 if i == 0 else 1.0
			var pts := PackedVector2Array([Vector2(m + sgn * 14, y - 1.5), Vector2(m + sgn * (w * 0.46), y), Vector2(m + sgn * 14, y + 1.5)])
			d.draw_colored_polygon(pts, Color(GOLD, 0.75))
		OrnateFrame.draw_gem(d, Vector2(m, y), 6.0, Color(1.0, 0.75, 0.3)))
	return d


func _add_vignette() -> void:
	# Solda menü için karartma, üstte ve altta sinematik gölge
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.02, 0.03, 0.88))
	grad.add_point(0.42, Color(0.03, 0.02, 0.03, 0.5))
	grad.set_color(grad.get_point_count() - 1, Color(0.03, 0.02, 0.03, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	var left := TextureRect.new()
	left.texture = gt
	left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	left.stretch_mode = TextureRect.STRETCH_SCALE
	left.anchor_bottom = 1.0
	left.anchor_right = 0.62
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	for top in [true, false]:
		var g2 := Gradient.new()
		g2.set_color(0, Color(0, 0, 0, 0.7))
		g2.set_color(1, Color(0, 0, 0, 0))
		var t2 := GradientTexture2D.new()
		t2.gradient = g2
		t2.fill_from = Vector2(0, 0) if top else Vector2(0, 1)
		t2.fill_to = Vector2(0, 1) if top else Vector2(0, 0)
		var r := TextureRect.new()
		r.texture = t2
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.anchor_right = 1.0
		if top:
			r.offset_bottom = 90
		else:
			r.anchor_top = 1.0
			r.anchor_bottom = 1.0
			r.offset_top = -110
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)


func _fade_in() -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 0.0, 1.4).set_delay(0.15)
	tw.tween_callback(black.queue_free)


func _next_quote() -> void:
	if not is_instance_valid(_quote_label):
		return
	var q: Array = QUOTES[_quote_i % QUOTES.size()]
	_quote_i += 1
	_quote_label.text = "“%s”  — %s" % [q[0], q[1]]
	var tw := create_tween()
	tw.tween_property(_quote_label, "modulate:a", 1.0, 1.2).from(0.0)
	tw.tween_interval(6.0)
	tw.tween_property(_quote_label, "modulate:a", 0.0, 1.2)
	tw.tween_callback(_next_quote)


# ---------------------------------------------------------------- Kontroller ve Ayarlar pencereleri

func _build_panels() -> void:
	_panel_layer = Control.new()
	_panel_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_layer.visible = false
	_title_screen.add_child(_panel_layer)

	# Kontroller
	_controls_panel = _framed_panel("Kontroller", Vector2(520, 606))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 3)
	for row in CONTROLS:
		var k := _label(row[0], 15, GOLD)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		k.custom_minimum_size.x = 170
		grid.add_child(k)
		var v := _label(row[1], 15, Color(0.92, 0.9, 0.86))
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(v)
	_controls_panel.get_meta("body").add_child(grid)
	var note := _label("Tarayıcıda Ctrl+W sekmeyi kapatır: atılma için Q kullan.", 13, Color(0.85, 0.8, 0.7, 0.75))
	_controls_panel.get_meta("body").add_child(note)

	# Ayarlar
	_settings_panel = _framed_panel("Ayarlar", Vector2(520, 420))
	var body: VBoxContainer = _settings_panel.get_meta("body")
	body.add_child(_volume_row("Ana ses", Settings.master_volume, func(v: float):
		Settings.master_volume = v
		Settings.apply_audio()
		Settings.save()))
	body.add_child(_volume_row("Müzik", 0.0 if Music.muted else Music.volume, func(v: float):
		# Music autoload'u (P / - / + tuşlarıyla aynı ayar); bildirim göstermeden uygula
		Music.volume = v
		Music.muted = v <= 0.0
		Music._apply_volume()
		Music._save_settings()))
	body.add_child(_volume_row("Efektler", Sound.volume, func(v: float):
		Sound.set_volume(v)))

	var fs := CheckButton.new()
	fs.text = "Tam ekran"
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.add_theme_font_size_override("font_size", 18)
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		fs.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	fs.add_theme_color_override("font_color", Color(0.95, 0.9, 0.82))
	fs.toggled.connect(func(on: bool):
		Settings.set_fullscreen(on)
		Settings.save())
	body.add_child(fs)

	var erase := Button.new()
	erase.text = "Kaydı sil"
	erase.custom_minimum_size = Vector2(180, 42)
	erase.disabled = not _has_save
	erase.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	erase.pressed.connect(func():
		if erase.text == "Kaydı sil":
			erase.text = "Emin misin? Tekrar bas"
		else:
			SaveGame.clear()
			get_tree().reload_current_scene())
	body.add_child(erase)


func _volume_row(title: String, value: float, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var l := _label(title, 18, Color(0.95, 0.9, 0.82))
	l.custom_minimum_size.x = 120
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(l)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = round(value * 100)
	slider.custom_minimum_size = Vector2(250, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var pct := _label("%d%%" % int(slider.value), 18, GOLD)
	pct.custom_minimum_size.x = 60
	row.add_child(pct)
	slider.value_changed.connect(func(v: float):
		pct.text = "%d%%" % int(v)
		on_change.call(v / 100.0))
	return row


## Bronz çerçeveli pencere: başlık + gövde (meta "body") + Kapat düğmesi. Ekranın sağ yarısında durur.
func _framed_panel(title: String, sz: Vector2) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	root.position = Vector2(-sz.x - 90, -sz.y / 2.0)
	root.size = sz
	root.visible = false
	_panel_layer.add_child(root)
	var frame := Control.new()
	frame.set_script(OrnateFrame)
	frame.gem_color = Color(1.0, 0.75, 0.3)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(frame)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	root.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	box.add_child(_label(title, 30, GOLD))
	box.add_child(_divider(sz.x - 60))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	var close := Button.new()
	close.text = "Kapat  (Esc)"
	close.custom_minimum_size = Vector2(170, 42)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close_panels)
	box.add_child(close)
	root.set_meta("body", body)
	return root


func _open_panel(p: Control) -> void:
	var was_open := p.visible
	_close_panels()
	if was_open:
		return
	_panel_layer.visible = true
	p.visible = true
	p.modulate.a = 0.0
	create_tween().tween_property(p, "modulate:a", 1.0, 0.2)


func _close_panels() -> void:
	_panel_layer.visible = false
	for c in _panel_layer.get_children():
		c.visible = false


# ---------------------------------------------------------------- Sınıf seçme ekranı

func _build_select_screen() -> void:
	_select_screen = VBoxContainer.new()
	_select_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_select_screen.alignment = BoxContainer.ALIGNMENT_CENTER
	_select_screen.add_theme_constant_override("separation", 14)
	add_child(_select_screen)

	_select_screen.add_child(_label("İlahi yolunu seç", 40, GOLD))
	_select_screen.add_child(_label("Tanrının Alden'e verdiği güç, seçtiğin yolla şekillenir.  (A-D veya 1-4 ile seç, Enter ile başla)", 17, Color(0.8, 0.8, 0.85)))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	_select_screen.add_child(row)

	# Solda: seçilen yolun dönen 3D modeli, kaide üstünde
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	row.add_child(left)
	_preview = SubViewportContainer.new()
	_preview.set_script(ModelPreview)
	_preview.custom_minimum_size = Vector2(340, 400)
	left.add_child(_preview)
	_preview_name = _label("", 28, GOLD)
	left.add_child(_preview_name)
	_preview_role = _label("", 15, Color(0.85, 0.85, 0.9))
	left.add_child(_preview_role)

	# Sağda: 2x2 sınıf kartları
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	row.add_child(grid)
	for id in ClassData.ORDER:
		var card := _make_card(id)
		grid.add_child(card)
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
	card.custom_minimum_size = Vector2(290, 212)
	card.add_theme_stylebox_override("panel", _card_style(c, false, playable))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_entered.connect(func(): _preview_class(id))
	card.mouse_exited.connect(func(): _preview_class(_selected))
	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.double_click and playable:
				_select(id)
				_start_game()
			else:
				_select(id))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	var name := _label(data["name"], 21, c)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	head.add_child(_label("Oynanabilir" if playable else "Yakında", 13, Color(0.5, 1.0, 0.6) if playable else Color(1, 1, 1, 0.45)))
	var role := _label("%s  ·  %s" % [data["role"], data["weapon"]], 13, Color(0.8, 0.8, 0.85))
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(role)

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sep)
	for sk in data["skills"]:
		var l := _label(sk, 13, Color(0.9, 0.9, 0.95))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)

	if not playable:
		card.modulate = Color(0.78, 0.78, 0.82)
	return card


## Fareyle üstüne gelinen ya da seçilen yolun modelini önizlemede göster.
func _preview_class(id: String) -> void:
	if id == "" or not ClassData.CLASSES.has(id):
		return
	var data: Dictionary = ClassData.CLASSES[id]
	_preview.set_class(id)
	_preview_name.text = data["name"]
	_preview_name.add_theme_color_override("font_color", data["color"])
	_preview_role.text = "%s  ·  %s" % [data["role"], data["weapon"]]


func _select(id: String) -> void:
	_selected = id
	for other in _cards:
		var d: Dictionary = ClassData.CLASSES[other]
		_cards[other].add_theme_stylebox_override("panel", _card_style(d["color"], other == id, d["playable"]))
	var data: Dictionary = ClassData.CLASSES[id]
	_preview_class(id)
	_start_button.disabled = not data["playable"]
	if data["playable"]:
		_info_label.text = "%s seçildi. Başlamak için Başla'ya bas." % data["name"]
	else:
		_info_label.text = "%s henüz hazır değil. Şimdilik Kutsal Savaşçı oynanabilir." % data["name"]


func _continue_game() -> void:
	var save: Dictionary = SaveGame.load_data()
	if save.is_empty():
		return
	GameState.selected_class = save.get("class_id", "kutsal_savasci")
	GameState.continue_save = true
	get_tree().change_scene_to_file("res://main.tscn")


## Yeni oyun önce hikâye girişini (Önsöz) oynatır; giriş bitince sınıf seçimine dönülür.
func _new_game() -> void:
	get_tree().change_scene_to_file("res://intro.tscn")


func _start_game() -> void:
	if _selected == "" or not ClassData.CLASSES[_selected]["playable"]:
		return
	SaveGame.clear()
	GameState.continue_save = false
	GameState.village_intro = true
	GameState.selected_class = _selected
	get_tree().change_scene_to_file("res://main.tscn")


func _show_title() -> void:
	_title_screen.visible = true
	_select_screen.visible = false
	_dim.visible = false
	if not _menu_buttons.is_empty():
		_menu_buttons[0].grab_focus()


func _show_select() -> void:
	_close_panels()
	_title_screen.visible = false
	_select_screen.visible = true
	_dim.visible = true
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

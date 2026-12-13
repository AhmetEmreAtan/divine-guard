extends RefCounted
## Ortak görsel efektler: parlayan malzeme, genişleyen halka, yıldırım, hasar sayıları.
## Hepsi kısa ömürlü ve tek parça model; WebGL'de çok sayıda kalıcı model bırakmaz.


static func glow_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Yerde genişleyip kaybolan halka. rise = true ise yukarı doğru yükselir (iyileşme).
static func ring(parent: Node, pos: Vector3, c: Color, radius: float, time: float, rise := false) -> void:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 4
	r.mesh = tm
	var mat := glow_material(c)
	r.material_override = mat
	parent.add_child(r)
	r.global_position = pos + Vector3(0, 0.1, 0)
	r.scale = Vector3.ONE * 0.3
	var tw := r.create_tween()
	tw.set_parallel(true)
	tw.tween_property(r, "scale", Vector3(radius, 1.0, radius), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mat, "albedo_color:a", 0.0, time).set_ease(Tween.EASE_IN)
	if rise:
		tw.tween_property(r, "global_position:y", 1.8, time)
	tw.chain().tween_callback(r.queue_free)


## Hedefin üstüne inen ışık sütunu (yıldırım, infaz).
static func bolt(parent: Node, pos: Vector3, c := Color(0.85, 0.95, 1.0, 0.95), width := 0.18) -> void:
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 7.0, width)
	b.mesh = bm
	var mat := glow_material(c)
	b.material_override = mat
	parent.add_child(b)
	b.global_position = pos + Vector3(0, 3.5, 0)
	var tw := b.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(b.queue_free)


## Patlama: kısa süre büyüyen yarı saydam küre.
static func blast(parent: Node, pos: Vector3, c: Color, radius: float) -> void:
	var s := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.2
	sm.radial_segments = 12
	sm.rings = 6
	s.mesh = sm
	var mat := glow_material(c)
	s.material_override = mat
	parent.add_child(s)
	s.global_position = pos
	s.scale = Vector3.ONE * 0.3
	var tw := s.create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector3.ONE * radius, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.chain().tween_callback(s.queue_free)
	ring(parent, Vector3(pos.x, 0, pos.z), c, radius, 0.3)


## Düşmanın üstünde yükselip kaybolan hasar sayısı. crit = sarı ve büyük.
static func damage_number(parent: Node, pos: Vector3, amount: float, crit := false, color := Color(1, 1, 1)) -> void:
	var l := Label3D.new()
	l.text = str(int(round(amount))) + ("!" if crit else "")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0022 if crit else 0.0016
	l.font_size = 40
	l.outline_size = 10
	l.modulate = Color(1.0, 0.85, 0.25) if crit else color
	l.outline_modulate = Color(0, 0, 0, 0.85)
	parent.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 2.0, 0)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position:y", pos.y + 3.2, 0.7).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


## Yerde kalan, havada süzülen kısa yazı (seviye atlama, ganimet).
static func float_text(parent: Node, pos: Vector3, text: String, c: Color, size := 0.0022) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = size
	l.font_size = 40
	l.outline_size = 10
	l.modulate = c
	l.outline_modulate = Color(0, 0, 0, 0.85)
	parent.add_child(l)
	l.global_position = pos + Vector3(0, 2.4, 0)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position:y", pos.y + 3.6, 1.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.9)
	tw.chain().tween_callback(l.queue_free)

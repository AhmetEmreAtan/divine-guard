extends Control
## Yetenek ve eşya simgeleri: doku kullanmadan, şekillerle çizilir.
## kind: combo, heavy, speed, heal, burst, aura, dash, potion, mount, orb, fireball, arrow, daggers,
## step, blink, shield, rain, leap, eye, mark, storm, execute

const OrnateFrame := preload("res://scripts/ui/ornate_frame.gd")

var kind := "combo"
var accent := Color(1.0, 0.8, 0.35)
var locked := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := size
	var c := s / 2.0
	var u: float = minf(s.x, s.y) / 64.0  # 64 px'lik ızgaraya göre ölçek
	# Arka plan: koyudan simge rengine doğru ışık
	draw_rect(Rect2(Vector2.ZERO, s), accent.darkened(0.82))
	for i in 6:
		var t := float(i) / 6.0
		draw_circle(c + Vector2(0, 6 * u), (30 - i * 4.5) * u, Color(accent, 0.08 + t * 0.05))
	var a := accent.lightened(0.25)
	var w := Color(1, 1, 1, 0.95)
	match kind:
		"combo":
			for i in 3:
				var o: Vector2 = Vector2((i - 1) * 11, (i - 1) * -3) * u
				_arc_slash(c + o, 20 * u, -40, 70, a, 4 * u)
			_text(c + Vector2(-6, 26) * u, "1·2·3", 11 * u, w)
		"heavy":
			_sword(c + Vector2(0, -4) * u, u, a)
			for k in 5:
				var ang := deg_to_rad(200 + k * 35)
				var p: Vector2 = c + Vector2(0, 20) * u
				draw_line(p + Vector2(cos(ang), sin(ang)) * 8 * u, p + Vector2(cos(ang), sin(ang)) * 17 * u, a, 3 * u)
		"speed":
			for i in 3:
				var x: float = (-14 + i * 12) * u
				var pts := PackedVector2Array([c + Vector2(x, -14 * u), c + Vector2(x + 12 * u, 0), c + Vector2(x, 14 * u)])
				draw_polyline(pts, a if i == 2 else Color(a, 0.45 + i * 0.2), 5 * u)
		"heal":
			draw_circle(c, 20 * u, Color(a, 0.25))
			draw_rect(Rect2(c - Vector2(5, 17) * u, Vector2(10, 34) * u), w)
			draw_rect(Rect2(c - Vector2(17, 5) * u, Vector2(34, 10) * u), w)
			draw_rect(Rect2(c - Vector2(3, 15) * u, Vector2(6, 30) * u), a)
			draw_rect(Rect2(c - Vector2(15, 3) * u, Vector2(30, 6) * u), a)
		"burst":
			draw_circle(c, 22 * u, Color(a, 0.18))
			var bolt := PackedVector2Array([Vector2(4, -24), Vector2(-10, 2), Vector2(-1, 2), Vector2(-6, 24), Vector2(11, -4), Vector2(2, -4), Vector2(8, -24)])
			for i in bolt.size():
				bolt[i] = c + bolt[i] * u
			draw_colored_polygon(bolt, w)
			draw_polyline(bolt + PackedVector2Array([bolt[0]]), a, 2 * u)
		"aura":
			var sh := PackedVector2Array([Vector2(0, -22), Vector2(18, -14), Vector2(16, 6), Vector2(0, 22), Vector2(-16, 6), Vector2(-18, -14)])
			for i in sh.size():
				sh[i] = c + sh[i] * u
			draw_colored_polygon(sh, a.darkened(0.2))
			draw_polyline(sh + PackedVector2Array([sh[0]]), w, 2.5 * u)
			draw_circle(c + Vector2(0, -2) * u, 6 * u, w)
			for k in 8:
				var ang := TAU * k / 8.0
				draw_line(c + Vector2(cos(ang), sin(ang)) * 8 * u + Vector2(0, -2) * u, c + Vector2(cos(ang), sin(ang)) * 11 * u + Vector2(0, -2) * u, w, 1.5 * u)
		"dash":
			for i in 3:
				var y: float = (-10 + i * 10) * u
				draw_line(c + Vector2(-22 * u + i * 3 * u, y), c + Vector2(2 * u, y), Color(a, 0.4 + i * 0.2), 3 * u)
			var arrow := PackedVector2Array([c + Vector2(4, -14) * u, c + Vector2(22, 0) * u, c + Vector2(4, 14) * u])
			draw_colored_polygon(arrow, w)
		"potion":
			draw_rect(Rect2(c + Vector2(-4, -22) * u, Vector2(8, 10) * u), Color("c9b08a"))
			draw_circle(c + Vector2(0, 6) * u, 15 * u, Color(0.9, 0.9, 1.0, 0.35))
			draw_circle(c + Vector2(0, 9) * u, 12 * u, a)
			draw_circle(c + Vector2(-5, 2) * u, 3 * u, Color(1, 1, 1, 0.7))
		"mount":
			draw_arc(c + Vector2(0, -2) * u, 16 * u, deg_to_rad(-200), deg_to_rad(20), 20, w, 7 * u)
			draw_arc(c + Vector2(0, -2) * u, 16 * u, deg_to_rad(-200), deg_to_rad(20), 20, a, 4 * u)
			for k in 4:
				var ang := deg_to_rad(-180 + k * 55)
				draw_circle(c + Vector2(0, -2) * u + Vector2(cos(ang), sin(ang)) * 16 * u, 1.6 * u, Color("3e2d18"))
		"orb", "fireball":
			var col := Color(1.0, 0.6, 0.25) if kind == "fireball" else a
			for i in 3:
				draw_line(c + Vector2(-24 + i * 4, 10 - i * 8) * u, c + Vector2(-4, 4 - i * 4) * u, Color(col, 0.5), 3 * u)
			draw_circle(c + Vector2(6, -4) * u, 14 * u, Color(col, 0.45))
			draw_circle(c + Vector2(6, -4) * u, 9 * u, col)
			draw_circle(c + Vector2(3, -7) * u, 4 * u, w)
		"arrow":
			draw_line(c + Vector2(-20, 20) * u, c + Vector2(16, -16) * u, w, 3 * u)
			var head := PackedVector2Array([c + Vector2(22, -22) * u, c + Vector2(8, -18) * u, c + Vector2(18, -8) * u])
			draw_colored_polygon(head, a)
			for k in 2:
				var o := Vector2(-16 + k * 5, 16 - k * 5) * u
				draw_line(c + o, c + o + Vector2(-8, -2) * u, a, 2.5 * u)
				draw_line(c + o, c + o + Vector2(2, 8) * u, a, 2.5 * u)
		"daggers":
			for sgn in [-1, 1]:
				var base := c + Vector2(sgn * 10, 16) * u
				var tip := c + Vector2(-sgn * 12, -20) * u
				draw_line(base, tip, w, 5 * u)
				draw_line(base, tip, a, 2 * u)
				var perp := (tip - base).normalized().orthogonal() * 7 * u
				draw_line(base + (tip - base) * 0.12 - perp, base + (tip - base) * 0.12 + perp, Color("8a6a3e"), 3 * u)
		"step", "blink":
			draw_circle(c + Vector2(-12, 6) * u, 9 * u, Color(a, 0.3))
			draw_circle(c + Vector2(10, -6) * u, 11 * u, Color(a, 0.6))
			draw_circle(c + Vector2(10, -6) * u, 6 * u, w)
			for k in 3:
				draw_line(c + Vector2(-20 + k * 6, 14 - k * 2) * u, c + Vector2(-2 + k * 4, 0 - k * 2) * u, Color(a, 0.4 + k * 0.2), 2 * u)
		"shield":
			var sh := PackedVector2Array([Vector2(0, -22), Vector2(18, -14), Vector2(16, 6), Vector2(0, 22), Vector2(-16, 6), Vector2(-18, -14)])
			for i in sh.size():
				sh[i] = c + sh[i] * u
			draw_colored_polygon(sh, Color(0.55, 0.78, 1.0, 0.7))
			draw_polyline(sh + PackedVector2Array([sh[0]]), w, 2.5 * u)
			draw_arc(c, 26 * u, 0, TAU, 24, Color(0.7, 0.85, 1.0, 0.7), 2 * u)
		"rain":
			draw_circle(c + Vector2(0, 18) * u, 18 * u, Color(a, 0.18))
			for k in 6:
				var x := (-20 + k * 8) * u
				var y := (-22 + (k % 3) * 8) * u
				draw_line(c + Vector2(x, y), c + Vector2(x - 4 * u, y + 16 * u), w if k % 2 == 0 else a, 2.5 * u)
		"leap":
			draw_arc(c + Vector2(4, 10) * u, 18 * u, deg_to_rad(200), deg_to_rad(340), 12, Color(a, 0.6), 3 * u)
			var arrow := PackedVector2Array([c + Vector2(-20, 6) * u, c + Vector2(-10, -6) * u, c + Vector2(-6, 8) * u])
			draw_colored_polygon(arrow, w)
			draw_line(c + Vector2(-16, 22) * u, c + Vector2(20, 22) * u, Color(a, 0.5), 2 * u)
		"eye":
			var pts := PackedVector2Array()
			for k in 17:
				var t := float(k) / 16.0
				pts.append(c + Vector2(lerpf(-24, 24, t), -sin(t * PI) * 13) * u)
			for k in range(16, -1, -1):
				var t := float(k) / 16.0
				pts.append(c + Vector2(lerpf(-24, 24, t), sin(t * PI) * 13) * u)
			draw_colored_polygon(pts, Color(1, 1, 1, 0.9))
			draw_circle(c, 9 * u, a.darkened(0.2))
			draw_circle(c, 4 * u, Color(0.05, 0.05, 0.05))
		"mark":
			draw_arc(c, 20 * u, 0, TAU, 32, a, 3 * u)
			draw_arc(c, 12 * u, 0, TAU, 24, Color(a, 0.6), 2 * u)
			draw_line(c + Vector2(-12, 0) * u, c + Vector2(12, 0) * u, w, 3 * u)
			draw_line(c + Vector2(0, -16) * u, c + Vector2(0, 16) * u, w, 3 * u)
		"storm":
			for k in 3:
				var ang := TAU * k / 3.0
				draw_arc(c, (10 + k * 5) * u, ang, ang + 2.2, 12, Color(a, 0.5 + k * 0.2), 3 * u)
			draw_circle(c, 5 * u, w)
		"execute":
			var blade := PackedVector2Array([c + Vector2(-4, -24) * u, c + Vector2(4, -24) * u, c + Vector2(4, 8) * u, c + Vector2(0, 14) * u, c + Vector2(-4, 8) * u])
			draw_colored_polygon(blade, w)
			draw_rect(Rect2(c + Vector2(-12, -26) * u, Vector2(24, 4) * u), a)
			draw_line(c + Vector2(-22, 20) * u, c + Vector2(22, 20) * u, a, 4 * u)
	if locked:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.05, 0.07, 0.6))
		# Kilit
		draw_arc(c + Vector2(0, -2) * u, 7 * u, PI, TAU, 12, w, 3 * u)
		draw_rect(Rect2(c + Vector2(-10, -2) * u, Vector2(20, 15) * u), w)


func _arc_slash(p: Vector2, r: float, from_deg: float, to_deg: float, col: Color, width: float) -> void:
	draw_arc(p, r, deg_to_rad(from_deg), deg_to_rad(to_deg), 14, col, width)


func _sword(p: Vector2, u: float, col: Color) -> void:
	var blade := PackedVector2Array([p + Vector2(-4, -22) * u, p + Vector2(4, -22) * u, p + Vector2(4, 12) * u, p + Vector2(0, 20) * u, p + Vector2(-4, 12) * u])
	draw_colored_polygon(blade, Color(1, 1, 1, 0.95))
	draw_line(p + Vector2(0, -20) * u, p + Vector2(0, 14) * u, col, 2 * u)
	draw_rect(Rect2(p + Vector2(-12, -26) * u, Vector2(24, 5) * u), Color("8a6a3e"))
	draw_rect(Rect2(p + Vector2(-3, -36) * u, Vector2(6, 10) * u), Color("c9b08a"))


func _text(p: Vector2, t: String, fs: float, col: Color) -> void:
	draw_string(ThemeDB.fallback_font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs), col)

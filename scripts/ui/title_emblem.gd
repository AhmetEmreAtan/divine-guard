extends Control
## Giriş ekranı arması: Aurel'in güneşi (ışınlar), bronz halka ve ortada Şafak Kristali.
## Işınlar yavaşça döner, kristal nabız gibi parlar. Tamamen koddan çizilir.

const OrnateFrame := preload("res://scripts/ui/ornate_frame.gd")
const GOLD := Color(1.0, 0.84, 0.4)

var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	# Arkadaki yumuşak hale
	for i in 6:
		draw_circle(c, r * (1.0 - i * 0.12), Color(1.0, 0.75, 0.35, 0.025 + i * 0.012))
	# Dönen güneş ışınları: uzun ve kısa sırayla
	var rot := _t * 0.08
	for i in 24:
		var a := rot + TAU * i / 24.0
		var long := i % 2 == 0
		var len := r * (0.98 if long else 0.74)
		var w := 0.07 if long else 0.05
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x)
		var base := c + dir * r * 0.42
		var pts := PackedVector2Array([base + side * r * w, c + dir * len, base - side * r * w])
		draw_colored_polygon(pts, Color(GOLD, 0.55 if long else 0.32))
	# Bronz halka
	draw_arc(c, r * 0.44, 0, TAU, 48, OrnateFrame.BRONZE_DARK, r * 0.09, true)
	draw_arc(c, r * 0.44, 0, TAU, 48, OrnateFrame.BRONZE, r * 0.06, true)
	draw_arc(c, r * 0.44, 0, TAU, 48, Color(OrnateFrame.BRONZE_LIGHT, 0.9), r * 0.015, true)
	draw_circle(c, r * 0.39, Color(0.08, 0.06, 0.05, 0.92))
	# Halkadaki dört küçük perçin
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var p := c + Vector2(cos(a), sin(a)) * r * 0.44
		draw_circle(p, r * 0.035, OrnateFrame.BRONZE_DARK)
		draw_circle(p, r * 0.024, OrnateFrame.BRONZE_LIGHT)
	# Şafak Kristali: uzun elmas, nabız gibi parlar
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	draw_circle(c, r * (0.22 + 0.03 * pulse), Color(1.0, 0.85, 0.45, 0.18 + 0.12 * pulse))
	var h := r * 0.3
	var w2 := r * 0.15
	var outer := PackedVector2Array([c + Vector2(0, -h - 4), c + Vector2(w2 + 4, 0), c + Vector2(0, h + 4), c + Vector2(-w2 - 4, 0)])
	draw_colored_polygon(outer, OrnateFrame.BRONZE_LIGHT)
	var gem := PackedVector2Array([c + Vector2(0, -h), c + Vector2(w2, 0), c + Vector2(0, h), c + Vector2(-w2, 0)])
	draw_colored_polygon(gem, Color(1.0, 0.72, 0.3))
	var left := PackedVector2Array([c + Vector2(0, -h), c, c + Vector2(0, h), c + Vector2(-w2, 0)])
	draw_colored_polygon(left, Color(1.0, 0.9, 0.6).lerp(Color.WHITE, pulse * 0.3))
	draw_line(c + Vector2(0, -h), c + Vector2(0, h), Color(1, 1, 1, 0.5), 1.0, true)
	draw_circle(c + Vector2(-w2 * 0.35, -h * 0.4), r * 0.03, Color(1, 1, 1, 0.9))

extends Control
## Bronz çerçeveli, köşe taşlı fantastik panel arka planı. Tamamen koddan çizilir (doku yok).

const BRONZE := Color("8a6a3e")
const BRONZE_LIGHT := Color("d6b47a")
const BRONZE_DARK := Color("3e2d18")
const FILL := Color(0.09, 0.075, 0.06, 0.93)

var gem_color := Color("3fa86a")
var radius := 12.0
var gems := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	_round_rect(r, BRONZE_DARK, radius + 2)
	_round_rect(r.grow(-3), BRONZE, radius)
	_round_rect(r.grow(-6), BRONZE_LIGHT.darkened(0.25), radius - 2)
	_round_rect(r.grow(-8), FILL, radius - 4)
	# İnce iç altın çizgi
	var inner := r.grow(-12)
	draw_rect(inner, Color(BRONZE_LIGHT, 0.25), false, 1.0)
	if gems:
		for p in [Vector2(0, size.y / 2), Vector2(size.x, size.y / 2)]:
			draw_gem(self, p, 9.0, gem_color)
		for p in [Vector2(10, 10), Vector2(size.x - 10, 10), Vector2(10, size.y - 10), Vector2(size.x - 10, size.y - 10)]:
			draw_circle(p, 3.5, BRONZE_DARK)
			draw_circle(p, 2.5, BRONZE_LIGHT)


func _round_rect(r: Rect2, c: Color, rad: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(max(rad, 0)))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


## Bronz yuvalı, ışıltılı elmas taş.
static func draw_gem(ci: CanvasItem, p: Vector2, s: float, c: Color) -> void:
	var outer := PackedVector2Array([p + Vector2(0, -s - 3), p + Vector2(s + 3, 0), p + Vector2(0, s + 3), p + Vector2(-s - 3, 0)])
	ci.draw_colored_polygon(outer, BRONZE_DARK)
	var mid := PackedVector2Array([p + Vector2(0, -s - 1), p + Vector2(s + 1, 0), p + Vector2(0, s + 1), p + Vector2(-s - 1, 0)])
	ci.draw_colored_polygon(mid, BRONZE_LIGHT)
	var gem := PackedVector2Array([p + Vector2(0, -s + 1), p + Vector2(s - 1, 0), p + Vector2(0, s - 1), p + Vector2(-s + 1, 0)])
	ci.draw_colored_polygon(gem, c.darkened(0.35))
	var top := PackedVector2Array([p + Vector2(0, -s + 1), p + Vector2(s - 1, 0), p, p + Vector2(-s + 1, 0)])
	ci.draw_colored_polygon(top, c)
	ci.draw_circle(p + Vector2(-s * 0.25, -s * 0.35), s * 0.18, Color(1, 1, 1, 0.8))

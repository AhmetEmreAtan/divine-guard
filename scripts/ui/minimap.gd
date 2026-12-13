extends Control
## Mini harita: sağ üst köşede bronz çerçeveli yuvarlak harita, M ile büyük dünya haritası.
##
## Dünya ilk başta karanlık (Solgunluk sisi). Oyuncu dolaştıkça çevresindeki yerler açılır ve
## kaydedilir. Harita ekranla aynı açıya döner (izometrik kamera): ekranda yukarı = haritada yukarı.
## Ocak Köyü hep işaretli; köy haritanın dışında kalınca kenarda yönünü ve uzaklığını gösterir.
## Zindanda harita zindanın odalarını gösterir (girilen odalar açılır).
## Her şey koddan çizilir; doku dosyası yok.

const WM := preload("res://scripts/world/world_map.gd")
const HV := preload("res://scripts/world/regions/hearth_village.gd")
const Crypt := preload("res://scripts/dungeon/crypt.gd")
const OrnateFrame := preload("res://scripts/ui/ornate_frame.gd")

const BRONZE := Color("8a6a3e")
const BRONZE_LIGHT := Color("d6b47a")
const BRONZE_DARK := Color("3e2d18")
const GOLD := Color(1.0, 0.84, 0.45)
const TEXT := Color(0.96, 0.92, 0.84)
const FOG := Color(0.075, 0.065, 0.06)
const FOG_EDGE := Color(0.16, 0.14, 0.12)
const ENEMY := Color(0.95, 0.3, 0.22)

## Keşif ızgarası: hücre başına 4 m (dünya 448 m → 112 x 112).
const CELL := 4.0
const REVEAL_RADIUS := 30.0  # oyuncunun çevresinde açılan alan (m)
const SMALL_SIZE := 210.0  # mini harita çapı (piksel)
const SMALL_RANGE := 62.0  # mini haritada merkezden kenara görünen uzaklık (m)
const DUNGEON_RANGE := 30.0  # zindan odaları küçük: daha yakın görünüm

var main: Node
var big := false

var _n := 0
var _explored := PackedByteArray()
var _terrain: Image
var _img: Image
var _tex: ImageTexture
var _dirty := true
var _last_reveal := Vector2(INF, INF)
var _level := -1
var _rooms_seen := {}  # zindan odası -> true
var _seen_for: Node = null  # _rooms_seen hangi zindana ait
var _font: Font
var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_font = ThemeDB.fallback_font
	_n = int(ceil(WM.WORLD_HALF * 2.0 / CELL))
	_explored.resize(_n * _n)
	_explored.fill(0)
	_img = Image.create(_n, _n, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(_img)


# ---------------------------------------------------------------- Kayıt

func save_string() -> String:
	return Marshalls.raw_to_base64(_explored.compress(FileAccess.COMPRESSION_DEFLATE))


func load_string(s: String) -> void:
	if s.is_empty():
		return
	var raw := Marshalls.base64_to_raw(s).decompress(_n * _n, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() == _n * _n:
		_explored = raw
		_rebuild_image()


# ---------------------------------------------------------------- Keşif

func _process(delta: float) -> void:
	if main == null or not is_instance_valid(main.player):
		return
	_pulse += delta
	if Input.is_action_just_pressed("map"):
		big = not big
	var lvl: int = main.world.hearth_level
	if lvl != _level:
		_level = lvl
		_build_terrain()
	if _in_dungeon():
		_track_rooms()
	else:
		var p := _p2(main.player.global_position)
		if p.distance_to(_last_reveal) > 2.0:
			_last_reveal = p
			_reveal(p, REVEAL_RADIUS)
	if _dirty:
		_dirty = false
		_tex.update(_img)
	queue_redraw()


func _in_dungeon() -> bool:
	return main.dungeons != null and main.dungeons.active


func _cell_of(p: Vector2) -> Vector2:
	return (p + Vector2(WM.WORLD_HALF, WM.WORLD_HALF)) / CELL


## Keşfedilen alanın kenarı yumuşak: merkezden uzaklaştıkça değer azalır, en yükseği kalır.
func _reveal(p: Vector2, r: float) -> void:
	var c := _cell_of(p)
	var rc := r / CELL
	var x0 := maxi(int(c.x - rc) - 1, 0)
	var x1 := mini(int(c.x + rc) + 1, _n - 1)
	var y0 := maxi(int(c.y - rc) - 1, 0)
	var y1 := mini(int(c.y + rc) + 1, _n - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var v := int(clampf((rc - d) / 2.2, 0.0, 1.0) * 255.0)
			var i := y * _n + x
			if v > _explored[i]:
				_explored[i] = v
				_paint(x, y)


func reveal_all() -> void:
	_explored.fill(255)
	_rebuild_image()


func _build_terrain() -> void:
	_terrain = Image.create(_n, _n, false, Image.FORMAT_RGBA8)
	for y in _n:
		for x in _n:
			var wp := Vector2(x + 0.5, y + 0.5) * CELL - Vector2(WM.WORLD_HALF, WM.WORLD_HALF)
			var col := WM.ground_color(wp, _level)
			# Yollar haritada biraz daha belirgin
			if WM.road_distance(wp) < 2.4:
				col = col.lerp(Color(0.72, 0.6, 0.42), 0.55)
			# Ocak'ın ışığının ulaştığı yer hafif aydınlık, ötesi Solgunluk
			if wp.length() > WM.fog_clear_radius(_level):
				col = col.darkened(0.25)
			_terrain.set_pixel(x, y, col.lightened(0.12))
	_rebuild_image()


func _rebuild_image() -> void:
	if _terrain == null:
		return
	for y in _n:
		for x in _n:
			_paint(x, y)


func _paint(x: int, y: int) -> void:
	if _terrain == null:
		return
	var v := _explored[y * _n + x] / 255.0
	var fog := FOG.lerp(FOG_EDGE, clampf(v * 3.0, 0.0, 1.0))
	_img.set_pixel(x, y, fog.lerp(_terrain.get_pixel(x, y), smoothstep(0.15, 0.9, v)))
	_dirty = true


func _is_explored(p: Vector2) -> bool:
	var c := _cell_of(p)
	var x := int(c.x)
	var y := int(c.y)
	if x < 0 or y < 0 or x >= _n or y >= _n:
		return false
	return _explored[y * _n + x] > 90


func _track_rooms() -> void:
	# Yeni bir zindana girildiyse görülen odaları sıfırla
	if main.dungeons.current != _seen_for:
		_seen_for = main.dungeons.current
		_rooms_seen.clear()
	var p: Vector3 = main.player.global_position - Crypt.ORIGIN
	for i in _dungeon_rooms().size():
		var c: Vector2 = _dungeon_rooms()[i]["c"]
		var hs: Vector2 = _dungeon_rooms()[i]["size"] * 0.5 + Vector2(3, 3)
		if absf(p.x - c.x) < hs.x and absf(p.z - c.y) < hs.y:
			_rooms_seen[i] = true


# ---------------------------------------------------------------- Çizim

func _p2(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Kameranın yatay açısı: harita ekranla aynı yöne döner.
func _yaw() -> float:
	return main.camera.global_rotation.y if main.camera else 0.0


## Dünya farkını (metre) ekrana çevirir: ekranda yukarı = kameranın baktığı yön.
func _rot(d: Vector2) -> Vector2:
	var y := _yaw()
	return Vector2(d.x * cos(y) - d.y * sin(y), d.x * sin(y) + d.y * cos(y))


func _unrot(s: Vector2) -> Vector2:
	var y := -_yaw()
	return Vector2(s.x * cos(y) - s.y * sin(y), s.x * sin(y) + s.y * cos(y))


func _draw() -> void:
	if main == null or not is_instance_valid(main.player):
		return
	var vp := get_viewport_rect().size
	if big:
		_draw_big(vp)
	var center := Vector2(vp.x - SMALL_SIZE / 2.0 - 22.0, SMALL_SIZE / 2.0 + 22.0)
	_draw_small(center, SMALL_SIZE / 2.0)


func _draw_small(c: Vector2, r: float) -> void:
	# Bronz halka (çerçeve), içi harita
	draw_circle(c, r + 9.0, BRONZE_DARK)
	draw_circle(c, r + 6.5, BRONZE)
	draw_circle(c, r + 3.5, BRONZE_LIGHT.darkened(0.25))
	draw_circle(c, r + 1.5, BRONZE_DARK)
	var px_m := r / (DUNGEON_RANGE if _in_dungeon() else SMALL_RANGE)  # piksel / metre
	var me: Vector2 = _p2(main.player.global_position)
	if _in_dungeon():
		draw_circle(c, r, Color(0.06, 0.055, 0.06))
		_draw_dungeon(c, me, px_m, r)
	else:
		_draw_map_disc(c, r, me, px_m)
		_draw_markers(c, me, px_m, r, true)
	_draw_player(c, 1.0)
	# Pusula: kenarda K (kuzey) taşı
	var north := _rot(Vector2(0, -1)).normalized()
	var np := c + north * (r + 5.0)
	draw_circle(np, 11.0, BRONZE_DARK)
	draw_circle(np, 9.0, BRONZE_LIGHT)
	_text(np + Vector2(-5, 5), "K", 14, BRONZE_DARK)
	# Altta bölge adı
	var rn := _dungeon_name() if _in_dungeon() else WM.region_name_at(main.player.global_position)
	var w := _font.get_string_size(rn, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var lr := Rect2(c + Vector2(-w / 2.0 - 12.0, r + 8.0), Vector2(w + 24.0, 24.0))
	draw_rect(lr, Color(0.09, 0.075, 0.06, 0.93))
	draw_rect(lr, BRONZE, false, 2.0)
	_text(lr.position + Vector2(12, 18), rn, 15, GOLD)
	_text(c + Vector2(-r - 4, r + 50), "M: dünya haritası", 12, Color(TEXT, 0.6))


## Haritanın keşif dokusunu yuvarlak bir çokgene döndürülmüş UV ile çizer (kırpma gerekmez).
func _draw_map_disc(c: Vector2, r: float, me: Vector2, px_m: float) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var seg := 48
	var full := WM.WORLD_HALF * 2.0
	for i in seg:
		var a := TAU * i / seg
		var off := Vector2(cos(a), sin(a)) * r
		pts.append(c + off)
		var wp := me + _unrot(off / px_m)
		uvs.append((wp + Vector2(WM.WORLD_HALF, WM.WORLD_HALF)) / full)
	draw_colored_polygon(pts, Color.WHITE, uvs, _tex)
	# Kenara doğru hafif gölge
	for k in 3:
		draw_arc(c, r - 1.5 - k * 2.5, 0, TAU, 64, Color(0, 0, 0, 0.25 - k * 0.07), 3.0)


func _to_screen(c: Vector2, me: Vector2, px_m: float, wp: Vector2) -> Vector2:
	return c + _rot(wp - me) * px_m


func _draw_markers(c: Vector2, me: Vector2, px_m: float, r: float, clamp_edge: bool) -> void:
	var t := _pulse
	# Köy sınırı ve yapılar
	var hearth := _to_screen(c, me, px_m, WM.HEARTH_POS)
	if (hearth - c).length() < r + WM.VILLAGE_RADIUS * px_m:
		_draw_clipped_ring(c, r, hearth, WM.VILLAGE_RADIUS * px_m, Color(GOLD, 0.45))
		for plot in HV.PLOTS:
			if int(plot.get("from", 1)) > _level:
				continue
			var bp := _to_screen(c, me, px_m, plot["pos"])
			if (bp - c).length() < r - 3.0:
				var s := maxf(2.0, 3.2 * px_m)
				draw_rect(Rect2(bp - Vector2(s, s), Vector2(s, s) * 2.0), Color("6b4a2f"))
				draw_rect(Rect2(bp - Vector2(s, s), Vector2(s, s) * 2.0), Color("2a1d12"), false, 1.0)
	# Zindan girişleri (keşfedildiyse)
	for d in WM.DUNGEONS:
		if not _is_explored(d["pos"]):
			continue
		var dp := _to_screen(c, me, px_m, d["pos"])
		if (dp - c).length() < r - 6.0:
			_draw_dungeon_icon(dp, 7.0)
	# Düşmanlar: keşfedilmiş ve görünür alanda kırmızı nokta
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D) or e.get("cloaked") == true:
			continue  # görünmez Fısıltı haritada da görünmez
		var ep := _to_screen(c, me, px_m, _p2(e.global_position))
		if (ep - c).length() < r - 3.0:
			var boss: bool = e.get("is_boss") == true
			draw_circle(ep, 4.5 if boss else 2.6, Color(0.15, 0.03, 0.02))
			draw_circle(ep, 3.5 if boss else 1.9, ENEMY)
	# Ocak: köy merkezi. Harita dışındaysa kenarda yön oku + uzaklık.
	var off := hearth - c
	var dist := me.distance_to(WM.HEARTH_POS)
	if off.length() <= r - 10.0 or not clamp_edge:
		_draw_hearth_icon(hearth, 8.0 + sin(t * 3.0) * 0.8)
	else:
		var dir := off.normalized()
		var ep := c + dir * (r - 12.0)
		var tip := c + dir * (r + 1.0)
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip, ep + side * 7.0 - dir * 2.0, ep - side * 7.0 - dir * 2.0]), GOLD)
		_draw_hearth_icon(ep - dir * 10.0, 7.5 + sin(t * 3.0) * 0.8)
		var label := "%d m" % int(dist)
		var lp := ep - dir * 28.0 + Vector2(-12, 5)
		_text(lp, label, 13, GOLD, true)


## Ocak işareti: bronz yuvada titreyen alev.
func _draw_hearth_icon(p: Vector2, s: float) -> void:
	draw_circle(p, s + 2.5, BRONZE_DARK)
	draw_circle(p, s + 1.0, BRONZE_LIGHT)
	draw_circle(p, s - 0.5, Color(0.25, 0.12, 0.05))
	var flame := PackedVector2Array([p + Vector2(0, -s * 0.85), p + Vector2(s * 0.5, s * 0.1), p + Vector2(0, s * 0.6), p + Vector2(-s * 0.5, s * 0.1)])
	draw_colored_polygon(flame, Color(1.0, 0.55, 0.15))
	var inner := PackedVector2Array([p + Vector2(0, -s * 0.4), p + Vector2(s * 0.25, s * 0.15), p + Vector2(0, s * 0.45), p + Vector2(-s * 0.25, s * 0.15)])
	draw_colored_polygon(inner, Color(1.0, 0.9, 0.5))


## Zindan girişi: taş kapı kemeri ve içinde karanlık.
func _draw_dungeon_icon(p: Vector2, s: float) -> void:
	draw_circle(p, s + 2.0, BRONZE_DARK)
	draw_rect(Rect2(p + Vector2(-s * 0.7, -s * 0.5), Vector2(s * 1.4, s * 1.2)), Color("9a9288"))
	draw_circle(p + Vector2(0, -s * 0.5), s * 0.7, Color("9a9288"))
	draw_rect(Rect2(p + Vector2(-s * 0.4, -s * 0.3), Vector2(s * 0.8, s * 1.0)), Color("141110"))
	draw_circle(p + Vector2(0, -s * 0.3), s * 0.4, Color("141110"))
	draw_circle(p + Vector2(0, -s * 0.1), s * 0.14, Color(0.45, 0.95, 0.7))


## Köy sınırı çemberini yalnızca harita dairesinin içinde kalan yaylar olarak çizer.
func _draw_clipped_ring(c: Vector2, r: float, p: Vector2, rr: float, col: Color) -> void:
	var seg := 64
	var prev := Vector2.INF
	for i in seg + 1:
		var a := TAU * i / seg
		var q := p + Vector2(cos(a), sin(a)) * rr
		var inside := (q - c).length() < r - 2.0
		if inside and prev != Vector2.INF:
			draw_line(prev, q, col, 2.0, true)
		prev = q if inside else Vector2.INF


## Oyuncu oku: bakılan yön (karakterin yüzü), sınıf renginde, altın kenarlı.
func _draw_player(c: Vector2, k: float) -> void:
	var f: Vector3 = main.player.facing
	var dir := _rot(Vector2(f.x, f.z))
	if dir.length() < 0.01:
		dir = Vector2(0, -1)
	dir = dir.normalized()
	var side := Vector2(-dir.y, dir.x)
	var s := 9.0 * k
	var pts := PackedVector2Array([c + dir * s * 1.3, c + side * s * 0.8 - dir * s * 0.8, c - dir * s * 0.35, c - side * s * 0.8 - dir * s * 0.8])
	var halo := Color(1.0, 0.9, 0.6, 0.25 + 0.1 * sin(_pulse * 4.0))
	draw_circle(c, s * 1.2, halo)
	var outline := PackedVector2Array()
	for p in pts:
		outline.append(c + (p - c) * 1.3)
	draw_colored_polygon(outline, BRONZE_DARK)
	draw_colored_polygon(pts, GOLD)


func _draw_dungeon(c: Vector2, me: Vector2, px_m: float, r: float) -> void:
	var o := Vector2(Crypt.ORIGIN.x, Crypt.ORIGIN.z)
	var stone := Color(0.42, 0.39, 0.36)
	var prev_seen := false
	for i in _dungeon_rooms().size():
		var seen: bool = _rooms_seen.has(i)
		var rc: Vector2 = o + _dungeon_rooms()[i]["c"]
		if seen and i > 0 and prev_seen:
			var a := _to_screen(c, me, px_m, o + _dungeon_rooms()[i - 1]["c"])
			var b := _to_screen(c, me, px_m, rc)
			_clip_line(c, r, a, b, stone, 4.0 * px_m)
		prev_seen = seen
		if not seen:
			continue
		var hs: Vector2 = _dungeon_rooms()[i]["size"] * 0.5
		var corners := PackedVector2Array()
		for q in [Vector2(-hs.x, -hs.y), Vector2(hs.x, -hs.y), Vector2(hs.x, hs.y), Vector2(-hs.x, hs.y)]:
			corners.append(_to_screen(c, me, px_m, rc + q))
		var poly := _clip_poly(corners, c, r - 2.0)
		if poly.size() >= 3:
			draw_colored_polygon(poly, stone if not _dungeon_rooms()[i].has("boss") else Color(0.42, 0.3, 0.38))
			var loop := poly.duplicate()
			loop.append(poly[0])
			draw_polyline(loop, Color(0.2, 0.17, 0.15), 2.0)
	# Çıkış merdiveni
	var sp := _to_screen(c, me, px_m, o + Vector2(0, 4))
	if (sp - c).length() < r - 6.0:
		_draw_hearth_icon(sp, 6.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D:
			var ep := _to_screen(c, me, px_m, _p2(e.global_position))
			if (ep - c).length() < r - 3.0:
				draw_circle(ep, 2.6, Color(0.15, 0.03, 0.02))
				draw_circle(ep, 1.9, ENEMY)


func _clip_line(c: Vector2, r: float, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var steps := 24
	for i in steps:
		var p := a.lerp(b, float(i) / steps)
		var q := a.lerp(b, float(i + 1) / steps)
		if (p - c).length() < r - 2.0 and (q - c).length() < r - 2.0:
			draw_line(p, q, col, w)


## Çokgeni daireye yaklaşık kırpar (köşeleri daireye çeker): dörtgen odalar için yeterli.
func _clip_poly(pts: PackedVector2Array, c: Vector2, r: float) -> PackedVector2Array:
	var circle := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32
		circle.append(c + Vector2(cos(a), sin(a)) * r)
	var res := Geometry2D.intersect_polygons(pts, circle)
	return res[0] if res.size() > 0 else PackedVector2Array()


## Büyük dünya haritası (M): ekranın ortasında, bütün dünya, keşfedilmeyen yerler karanlık.
func _draw_big(vp: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.55))
	var side := minf(vp.y - 140.0, vp.x - 140.0)
	var c := vp / 2.0
	var frame := Rect2(c - Vector2(side, side) / 2.0 - Vector2(18, 18), Vector2(side, side) + Vector2(36, 60))
	_ornate(frame)
	var title := "Dünya Haritası"
	if _in_dungeon():
		title = _dungeon_name()
	var tw := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	_text(Vector2(c.x - tw / 2.0, frame.position.y + frame.size.y - 16.0), title, 22, GOLD)
	var r := side / 2.0
	if _in_dungeon():
		var me: Vector2 = _p2(main.player.global_position)
		var o := Vector2(Crypt.ORIGIN.x, Crypt.ORIGIN.z)
		var mid := o + Vector2(0, -55)
		var sc := r / 70.0
		draw_circle(c, r, Color(0.06, 0.055, 0.06))
		_draw_dungeon(c, mid, sc, r)
		_draw_player(c + _rot(me - mid) * sc, 1.2)
		return
	# Dünya karesi (kameraya göre döndürülmüş, eşkenar dörtgen gibi görünür)
	var half := WM.WORLD_HALF
	var sc := r / (half * 1.42)
	var corners := [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 4:
		pts.append(c + _rot(corners[i]) * sc)
		uvs.append(uv[i])
	draw_colored_polygon(pts, Color.WHITE, uvs, _tex)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, BRONZE, 3.0)
	var me: Vector2 = _p2(main.player.global_position)
	var origin := c  # dünya (0,0) ekranın ortasında
	_draw_markers(origin, Vector2.ZERO, sc, r * 1.5, false)
	# Biyom yönleri (henüz kurulmamış biyomlar): kenarda soluk yazı
	for id in WM.BIOMES:
		var b: Dictionary = WM.BIOMES[id]
		if b.has("dir"):
			var d: Vector2 = (b["dir"] as Vector2).normalized()
			var p := c + _rot(d * half * 0.92) * sc
			var nm: String = b["name"]
			var w := _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			_text(p - Vector2(w / 2.0, 0), nm, 14, Color(TEXT, 0.55), true)
	var hp := c + _rot(WM.HEARTH_POS) * sc
	_text(hp + Vector2(12, -8), "Ocak Köyü", 15, GOLD, true)
	_draw_player(c + _rot(me) * sc, 1.1)
	_text(Vector2(frame.position.x + 22, frame.position.y + 30), "M: kapat", 13, Color(TEXT, 0.6))


func _ornate(r: Rect2) -> void:
	_round_rect(r, BRONZE_DARK, 14)
	_round_rect(r.grow(-3), BRONZE, 12)
	_round_rect(r.grow(-6), BRONZE_LIGHT.darkened(0.25), 10)
	_round_rect(r.grow(-8), Color(0.09, 0.075, 0.06, 0.96), 8)
	for p in [r.position + Vector2(r.size.x / 2.0, 0), r.position + Vector2(r.size.x / 2.0, r.size.y)]:
		OrnateFrame.draw_gem(self, p, 9.0, Color("3fa86a"))


func _round_rect(r: Rect2, c: Color, rad: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _text(p: Vector2, s: String, size: int, col: Color, outline := false) -> void:
	if outline:
		draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.85))
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## İçinde bulunulan zindanın odaları (zindan dışında boş).
func _dungeon_rooms() -> Array:
	if main and main.dungeons and main.dungeons.active and is_instance_valid(main.dungeons.current):
		return main.dungeons.current.ROOMS
	return []



func _dungeon_name() -> String:
	if is_instance_valid(main.dungeons.current):
		for d in WM.DUNGEONS:
			if d["id"] == main.dungeons.current.dungeon_id:
				return d["name"]
	return "Zindan"

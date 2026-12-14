extends RefCounted
## Çürük Bataklık düşmanlarının yer etkileri ve mermileri: zehir bulutu/birikintisi, zıpkın,
## balçık topu, çapa dalgası ve çan halkası. Hepsi kısa ömürlü, kendi kendini siler.

const FX := preload("res://scripts/fx.gd")

const POISON_COLOR := Color(0.55, 0.85, 0.25)
const SM := preload("res://scripts/swamp_mesh.gd")


## Zehir bulutu (Şişkin patlayınca/ölünce) ya da zehirli balçık birikintisi (Balçık Kusan).
## İçinde duran oyuncunun zehir sayacı dolar; birikinti ayrıca biraz yavaşlatır.
class PoisonZone extends Node3D:
	var target: Node3D
	var radius := 2.6
	var life := 5.0
	var rate := 22.0  # saniyede zehir
	var slow := 1.0
	var cloud := true
	var _t := 0.0
	var _mat: StandardMaterial3D
	var _puffs: Array[MeshInstance3D] = []

	func _ready() -> void:
		var d := SM.disc(radius, Color(POISON_COLOR.r, POISON_COLOR.g, POISON_COLOR.b, 0.0), 0.045)
		_mat = d.material_override
		add_child(d)
		add_child(SM.ring(radius, Color(0.75, 1.0, 0.3, 0.55), 0.18))
		if cloud:
			for k in 6:
				var p := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 1.0
				sm.height = 1.4
				sm.radial_segments = 8
				sm.rings = 4
				p.mesh = sm
				p.material_override = FX.glow_material(Color(0.5, 0.75, 0.25, 0.22))
				var a := TAU * k / 6.0
				p.position = Vector3(cos(a), 0.5, sin(a)) * radius * 0.5
				p.scale = Vector3.ONE * radius * 0.45
				add_child(p)
				_puffs.append(p)

	func _process(delta: float) -> void:
		_t += delta
		var fade := clampf(_t * 4.0, 0.0, 1.0) * clampf((life - _t) * 1.5, 0.0, 1.0)
		_mat.albedo_color.a = 0.32 * fade
		for i in _puffs.size():
			var p := _puffs[i]
			p.position.y = 0.5 + sin(_t * 1.3 + i) * 0.15
			(p.material_override as StandardMaterial3D).albedo_color.a = 0.22 * fade
		if is_instance_valid(target) and fade > 0.3:
			var to := target.global_position - global_position
			to.y = 0
			if to.length() < radius:
				if target.has_method("add_poison"):
					target.add_poison(rate * delta)
				if slow < 1.0 and target.has_method("apply_slow"):
					target.apply_slow(slow, 0.2)
		if _t >= life:
			queue_free()


static func poison_zone(parent: Node, pos: Vector3, target: Node3D, radius: float, life: float, rate: float, cloud := true, slow := 1.0) -> void:
	var z := PoisonZone.new()
	z.target = target
	z.radius = radius
	z.life = life
	z.rate = rate
	z.cloud = cloud
	z.slow = slow
	parent.add_child(z)
	z.global_position = Vector3(pos.x, 0, pos.z)


## Zıpkın: düz uçar, arkasından zincir çizilir. Vurursa oyuncuyu sahibine çeker, kaçarsa sahibi
## savunmasız kalır (owner.harpoon_result çağrılır).
class Harpoon extends Node3D:
	var owner_enemy: Node3D
	var target: Node3D
	var dir := Vector3.FORWARD
	var speed := 22.0
	var max_range := 13.0
	var damage := 8.0
	var _travelled := 0.0
	var _chain: MeshInstance3D
	var _head: MeshInstance3D
	var _done := false

	func _ready() -> void:
		_head = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.1, 0.1, 0.9)
		_head.mesh = bm
		_head.material_override = FX.glow_material(Color(0.85, 0.85, 0.75, 1.0))
		add_child(_head)
		var tip := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.14
		cm.height = 0.3
		cm.radial_segments = 4
		tip.mesh = cm
		tip.material_override = _head.material_override
		tip.rotation_degrees.x = -90
		tip.position.z = -0.55
		_head.add_child(tip)
		_chain = MeshInstance3D.new()
		var ch := BoxMesh.new()
		ch.size = Vector3(0.05, 0.05, 1.0)
		_chain.mesh = ch
		_chain.material_override = FX.glow_material(Color(0.5, 0.45, 0.4, 0.95))
		_chain.top_level = true
		add_child(_chain)
		_head.look_at(global_position + dir, Vector3.UP)

	func _physics_process(delta: float) -> void:
		if _done:
			return
		if not is_instance_valid(owner_enemy) or owner_enemy.get("_state") == 4:  # sahibi öldü
			queue_free()
			return
		var step := speed * delta
		global_position += dir * step
		_travelled += step
		var from := owner_enemy.global_position + Vector3(0, 1.0, 0)
		var mid := (from + global_position) * 0.5
		var len := from.distance_to(global_position)
		_chain.global_position = mid
		if len > 0.05:
			_chain.look_at_from_position(mid, global_position, Vector3.UP)
		_chain.scale = Vector3(1, 1, maxf(len, 0.01))
		if is_instance_valid(target):
			var to := target.global_position - global_position
			to.y = 0
			if to.length() < 0.75 and not (target.has_method("is_dashing") and target.is_dashing()):
				_done = true
				target.take_damage(damage, dir)
				if target.has_method("apply_pull"):
					target.apply_pull(owner_enemy.global_position + (target.global_position - owner_enemy.global_position).normalized() * 1.6, 17.0)
				owner_enemy.harpoon_result(true)
				queue_free()
				return
		if _travelled > max_range:
			_done = true
			owner_enemy.harpoon_result(false)
			queue_free()


static func harpoon(parent: Node, owner_enemy: Node3D, target: Node3D, dir: Vector3, damage: float) -> void:
	var h := Harpoon.new()
	h.owner_enemy = owner_enemy
	h.target = target
	h.dir = dir
	h.damage = damage
	parent.add_child(h)
	h.global_position = owner_enemy.global_position + dir * 0.8 + Vector3(0, 1.0, 0)


## Balçık topu: yay çizerek hedef noktaya düşer, düştüğü yerde hasar + zehirli birikinti.
class Glob extends Node3D:
	var target: Node3D
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var time := 0.9
	var damage := 7.0
	var radius := 1.7
	var marker: Node3D
	var _t := 0.0

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.5
		sm.radial_segments = 8
		sm.rings = 4
		mi.mesh = sm
		mi.material_override = FX.glow_material(Color(0.45, 0.7, 0.2, 0.95))
		add_child(mi)

	func _physics_process(delta: float) -> void:
		_t += delta
		var k := clampf(_t / time, 0.0, 1.0)
		var p := from.lerp(to, k)
		p.y = lerpf(from.y, 0.2, k) + sin(k * PI) * 4.0
		global_position = p
		if k >= 1.0:
			FX.ring(get_parent(), to, Color(0.6, 0.9, 0.3, 0.8), radius, 0.3)
			if is_instance_valid(target):
				var d := target.global_position - to
				d.y = 0
				if d.length() < radius:
					target.take_damage(damage, d.normalized() if d.length() > 0.01 else Vector3.FORWARD)
					if target.has_method("add_poison"):
						target.add_poison(30.0)
			var z := PoisonZone.new()
			z.target = target
			z.radius = radius
			z.life = 5.0
			z.rate = 14.0
			z.cloud = false
			z.slow = 0.8
			get_parent().add_child(z)
			z.global_position = to
			if is_instance_valid(marker):
				marker.queue_free()
			queue_free()


## Yerde hedef noktayı gösteren sarı daire (Balçık Kusan nişan alırken).
static func target_marker(parent: Node, pos: Vector3, r: float, c: Color) -> Node3D:
	var n := Node3D.new()
	n.add_child(SM.disc(r, Color(c.r, c.g, c.b, 0.0), 0.05))
	n.add_child(SM.ring(r, Color(c.r, c.g, c.b, 0.8), 0.15))
	parent.add_child(n)
	n.global_position = Vector3(pos.x, 0, pos.z)
	return n


static func set_marker_alpha(n: Node3D, a: float) -> void:
	if is_instance_valid(n) and n.get_child_count() > 0:
		((n.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = a


static func glob(parent: Node, from: Vector3, to: Vector3, target: Node3D, damage: float, marker: Node3D) -> void:
	var g := Glob.new()
	g.from = from
	g.to = Vector3(to.x, 0, to.z)
	g.target = target
	g.damage = damage
	g.marker = marker
	parent.add_child(g)
	g.global_position = from


## Batık Kral'ın çapa dalgası: yer çizgisi boyunca ilerleyen su duvarı; değdiği oyuncuya bir kez vurur.
class Wave extends Node3D:
	var target: Node3D
	var dir := Vector3.FORWARD
	var speed := 13.0
	var max_range := 16.0
	var width := 1.6
	var damage := 16.0
	var _travelled := 0.0
	var _hit := false
	var _mat: StandardMaterial3D

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width * 1.3, 0.9, 0.6)
		mi.mesh = bm
		_mat = FX.glow_material(Color(0.45, 0.75, 0.65, 0.7))
		mi.material_override = _mat
		mi.position.y = 0.45
		add_child(mi)
		look_at(global_position + dir, Vector3.UP)

	func _physics_process(delta: float) -> void:
		var step := speed * delta
		global_position += dir * step
		_travelled += step
		_mat.albedo_color.a = 0.7 * clampf((max_range - _travelled) / 3.0, 0.0, 1.0)
		if not _hit and is_instance_valid(target):
			var to := target.global_position - global_position
			to.y = 0
			var along := to.dot(dir)
			var side := (to - dir * along).length()
			if absf(along) < 0.6 and side < width * 0.65 and not (target.has_method("is_airborne") and target.is_airborne()):
				_hit = true
				target.take_damage(damage, dir)
		if _travelled > max_range:
			queue_free()


static func wave(parent: Node, pos: Vector3, dir: Vector3, target: Node3D, damage: float) -> void:
	var w := Wave.new()
	w.dir = dir
	w.target = target
	w.damage = damage
	parent.add_child(w)
	w.global_position = Vector3(pos.x, 0, pos.z) + dir * 1.5


## Çan Bekçisi'nin çan halkası: dışa doğru büyüyen ses dalgası. Yerdeyken değerse vurur:
## üstünden zıplayarak (Boşluk) kaçılır.
class BellRing extends Node3D:
	var target: Node3D
	var speed := 8.5
	var max_r := 16.0
	var damage := 14.0
	var _r := 1.0
	var _hit := false
	var _mi: MeshInstance3D
	var _mat: StandardMaterial3D

	func _ready() -> void:
		_mi = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.86
		tm.outer_radius = 1.0
		tm.rings = 48
		tm.ring_segments = 4
		_mi.mesh = tm
		_mat = FX.glow_material(Color(1.0, 0.85, 0.45, 0.85))
		_mi.material_override = _mat
		_mi.position.y = 0.25
		add_child(_mi)

	func _physics_process(delta: float) -> void:
		_r += speed * delta
		_mi.scale = Vector3(_r, 3.0, _r)
		_mat.albedo_color.a = 0.85 * clampf((max_r - _r) / 4.0, 0.0, 1.0)
		if not _hit and is_instance_valid(target):
			var to := target.global_position - global_position
			to.y = 0
			if absf(to.length() - _r * 0.93) < 0.6 and not (target.has_method("is_airborne") and target.is_airborne()):
				_hit = true
				target.take_damage(damage, to.normalized() if to.length() > 0.01 else Vector3.FORWARD)
				if target.has_method("add_poison"):
					target.add_poison(20.0)
		if _r >= max_r:
			queue_free()


static func bell_ring(parent: Node, pos: Vector3, target: Node3D, damage: float) -> void:
	var b := BellRing.new()
	b.target = target
	b.damage = damage
	parent.add_child(b)
	b.global_position = Vector3(pos.x, 0, pos.z)


## Suyun altından gelen kabarcıklar (Boğulmuş çıkmadan önce, Batık Kral dalarken).
static func bubbles(parent: Node, pos: Vector3, r := 0.7) -> void:
	for k in 3:
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(0.08, 0.16) * (r / 0.7)
		sm.height = sm.radius * 2.0
		sm.radial_segments = 6
		sm.rings = 3
		b.mesh = sm
		var m := FX.glow_material(Color(0.7, 0.9, 0.75, 0.75))
		b.material_override = m
		parent.add_child(b)
		b.global_position = pos + Vector3(randf_range(-r, r), 0.05, randf_range(-r, r))
		var tw := b.create_tween()
		tw.set_parallel(true)
		tw.tween_property(b, "global_position:y", 0.35, 0.4)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.4)
		tw.chain().tween_callback(b.queue_free)

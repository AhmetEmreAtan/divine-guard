extends Node3D
## Aurel'in Gözü sert atışı: oyuncudan uzanan, her şeyi delen ışık huzmesi.
## Oyuncuyu izler, oyuncunun baktığı yöne döner; her TICK sn'de huzmedeki düşmanlara hasar verir.

const FX := preload("res://scripts/fx.gd")
const TICK := 0.15

var shooter: Node3D
var length := 16.0
var width := 0.9
var tick_dmg := 6.0
var duration := 1.5
var color := Color(1.0, 0.92, 0.6)

var _t := 0.0
var _tick := 0.0
var _core: MeshInstance3D
var _glow: MeshInstance3D
var _mat: StandardMaterial3D
var _gmat: StandardMaterial3D


func _ready() -> void:
	_core = _bar(0.22, Color(1, 1, 0.92, 0.95))
	_mat = _core.material_override
	_glow = _bar(width, Color(color, 0.35))
	_gmat = _glow.material_override
	scale = Vector3(0.2, 0.2, 1.0)
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.12)
	_follow()


func _bar(w: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, w, length)
	mi.mesh = bm
	mi.position.z = -length / 2.0
	mi.material_override = FX.glow_material(c)
	add_child(mi)
	return mi


func _follow() -> void:
	if not is_instance_valid(shooter):
		return
	var f: Vector3 = shooter.facing
	global_position = shooter.global_position + Vector3(0, 1.1, 0) + f * 0.6
	look_at(global_position + f, Vector3.UP)


func _physics_process(delta: float) -> void:
	_t += delta
	_follow()
	_core.scale.x = 1.0 + sin(_t * 40.0) * 0.15
	_glow.scale.x = 1.0 + sin(_t * 23.0) * 0.12
	_tick -= delta
	if _tick <= 0.0 and _t < duration and is_instance_valid(shooter):
		_tick = TICK
		var origin := Vector3(global_position.x, 0, global_position.z)
		var f: Vector3 = shooter.facing
		for enemy in get_tree().get_nodes_in_group("enemies"):
			var to: Vector3 = enemy.global_position - origin
			to.y = 0
			var along := to.dot(f)
			if along < -0.5 or along > length:
				continue
			if (to - f * along).length() > width * 0.5 + enemy.radius:
				continue
			shooter.deal_damage(enemy, tick_dmg, f, 0.25)
		if shooter.camera and shooter.camera.has_method("shake"):
			shooter.camera.shake(0.06)
	if _t >= duration:
		set_physics_process(false)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "scale", Vector3(0.05, 0.05, 1.0), 0.18)
		tw.tween_property(_mat, "albedo_color:a", 0.0, 0.18)
		tw.tween_property(_gmat, "albedo_color:a", 0.0, 0.18)
		tw.chain().tween_callback(queue_free)

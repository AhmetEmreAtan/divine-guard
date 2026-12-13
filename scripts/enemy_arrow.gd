extends Node3D
## Düşman oku (iskelet okçu): düz gider, oyuncuya çarparsa hasar verir. Atılma ile kaçınılabilir.

const FX := preload("res://scripts/fx.gd")

var dir := Vector3.FORWARD
var speed := 15.0
var damage := 8.0
var max_range := 16.0
var target: Node3D
var _travelled := 0.0


func _ready() -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 0.07, 0.8)
	mi.mesh = bm
	mi.material_override = FX.glow_material(Color(1.0, 0.45, 0.2, 0.95))
	add_child(mi)
	look_at(global_position + dir, Vector3.UP)


func _physics_process(delta: float) -> void:
	var step := speed * delta
	global_position += dir * step
	_travelled += step
	if is_instance_valid(target):
		var to := target.global_position - global_position
		to.y = 0
		if to.length() < 0.6:
			if target.has_method("take_damage"):
				target.take_damage(damage, dir)
			queue_free()
			return
	if _travelled > max_range:
		queue_free()

extends Camera3D
## Hedefi yukarıdan, hafif açılı takip eden kamera. Kısa sarsıntı desteği var.

var target: Node3D
var offset := Vector3(0, 16, 10)
var follow_speed := 6.0
var _shake := 0.0


func _ready() -> void:
	fov = 50.0
	current = true
	if target:
		global_position = target.global_position + offset
		look_at(target.global_position, Vector3.UP)


func shake(amount: float) -> void:
	_shake = max(_shake, amount)


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var desired := target.global_position + offset
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))
	look_at(global_position - offset, Vector3.UP)
	if _shake > 0.0:
		h_offset = randf_range(-1, 1) * _shake
		v_offset = randf_range(-1, 1) * _shake
		_shake = max(_shake - delta * 1.5, 0.0)
	else:
		h_offset = 0.0
		v_offset = 0.0

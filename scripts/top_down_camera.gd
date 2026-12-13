extends Camera3D
## Hedefi izometrik ortografik açıdan takip eden kamera (45° yatay, ~35° aşağı bakış).
## Kısa sarsıntı desteği var.

const ISO_YAW_DEG := 45.0
const ISO_PITCH_DEG := 35.26
const DISTANCE := 30.0

var target: Node3D
var view_size := 14.0  # ekranda dikeyde görünen dünya genişliği (metre)
var follow_speed := 6.0
var offset := Vector3.ZERO
var _shake := 0.0


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = view_size
	near = 0.1
	far = 200.0
	var yaw := deg_to_rad(ISO_YAW_DEG)
	var pitch := deg_to_rad(ISO_PITCH_DEG)
	offset = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * DISTANCE
	current = true
	if target:
		global_position = target.global_position + offset
		look_at(target.global_position, Vector3.UP)


func shake(amount: float) -> void:
	_shake = max(_shake, amount)


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var tp := target.global_position
	if "cam_y" in target:
		tp.y = target.cam_y  # zıplarken kamera sallanmasın: yalnızca basılan zeminin yüksekliğini izle
	var desired := tp + offset
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))
	look_at(global_position - offset, Vector3.UP)
	if _shake > 0.0:
		h_offset = randf_range(-1, 1) * _shake
		v_offset = randf_range(-1, 1) * _shake
		_shake = max(_shake - delta * 1.5, 0.0)
	else:
		h_offset = 0.0
		v_offset = 0.0

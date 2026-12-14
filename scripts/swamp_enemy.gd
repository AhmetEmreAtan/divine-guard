extends "res://scripts/enemy.gd"
## Çürük Bataklık düşmanları (hepsi boğulmuş ölüler). enemy.gd'nin kancalarıyla (_custom_*) çalışır;
## uyarı renkleri aynı: beyaz = vurarak bozulur, kırmızı = bozulmaz (atıl), sarı = menzilli + yer işareti.
##
##   "drowned" Boğulmuş: balçığın altından çıkar (önce kabarcık), sana uzanıp yakalar (beyaz).
##       Sudan çıkarken iki kat hasar alır; uzaktaysan suya dalıp yanında yeniden çıkar.
##   "bloater" Şişkin: yanına gelince şişip patlar (kırmızı daire, bozulmaz), zehir bulutu bırakır.
##       Öldürülünce de küçük bir bulut bırakır: uzaktan öldürmek en güvenlisi.
##   "harpooner" Zıpkıncı: zincirli zıpkın atar (sarı çizgi); vurursa seni kendine çeker, atılma
##       zinciri koparır. Iskalarsa birkaç saniye savunmasız kalır (fazla hasar alır).
##   "leech" Sülük: sürüyle gelir, üstüne sıçrayıp yapışır ve can emer; atılmayla silkelenir.
##   "lantern" Fenerci: ışığındaki dostları %30 daha az hasar alır. Fener kırılabilir
##       (sert vuruş ya da birkaç vuruş); kırılınca Fenerci kaçar.
##   "rust_knight" Paslı Şövalye: önden gelen vuruşları kalkanıyla %70 azaltır; sert vuruş kalkanı
##       kırar. Kalkan darbesi kırmızı (bozulmaz).
##   "spitter" Balçık Kusan: yay çizen balçık topu atar (sarı daire); düştüğü yerde zehirli birikinti.
##   "sunken_king" Batık Kral (boss): çapa dalgası (sarı çizgi), balçığa dalıp altından çıkma
##       (kırmızı daire), Boğulmuş Muhafız çağırma.
##   "bell_warden" Çan Bekçisi (Batık Çan Kulesi bossu): çan çalınca dışa yayılan halkalar:
##       üstünden zıplayarak kaçılır. Yakına çan tokmağı (kırmızı).

const SwampModel := preload("res://scripts/swamp_model.gd")
const SFX := preload("res://scripts/swamp_fx.gd")
const WMap := preload("res://scripts/world/world_map.gd")

const KINDS := ["drowned", "bloater", "harpooner", "leech", "lantern", "rust_knight", "spitter", "sunken_king", "bell_warden"]
const LANTERN_RADIUS := 5.5
const BLOAT_RADIUS := 2.8
const DIVE_RADIUS := 3.0

var _sub := ""
var _sub_t := 0.0
var _fresh_t := 0.0  # Boğulmuş: sudan yeni çıktı, iki kat hasar alır
var _exposed_t := 0.0  # Zıpkıncı: ıskaladı, savunmasız
var _wave_cd := 3.0
var _dive_cd := 8.0
var _ring_cd := 4.0
var _melee_cd := 0.0
var _lantern_hp := 20.0
var _lantern_ok := true
var _flee_t := 0.0
var _shield_up := true
var _attach_off := Vector3.ZERO
var _drain_t := 0.0
var _aim_pos := Vector3.ZERO
var _marker: Node3D
var _disc_node: MeshInstance3D
var _disc_mat: StandardMaterial3D
var _aura: MeshInstance3D
var _exploded := false
var _hint_shown := false
## Boğulmuş başlangıçta balçığın altından çıkar (false = doğrudan yürür).
var emerge := true


func _custom_stats() -> bool:
	_custom = true
	_base_color = Color(0.52, 0.58, 0.52)  # boğulmuş solgun yeşil-gri
	match kind:
		"drowned":
			radius = 0.5
			speed = randf_range(2.6, 3.1)
			max_hp = 34.0
			damage = 9.0
			attack_range = 1.6
			windup_time = 0.6
			points = 12
			_dive_cd = randf_range(5.0, 8.0)
		"bloater":
			radius = 0.65
			speed = 2.2
			max_hp = 30.0
			damage = 18.0
			attack_range = 2.1
			windup_time = 1.0
			points = 14
			_heavy = true
			_base_color = Color(0.5, 0.58, 0.38)
		"harpooner":
			speed = 3.0
			max_hp = 28.0
			damage = 8.0
			attack_range = 13.0
			windup_time = 1.0
			points = 16
			_shot_cd = randf_range(1.5, 2.5)
			_aim_len = 13.0
		"leech":
			radius = 0.25
			speed = randf_range(4.8, 5.6)
			max_hp = 7.0
			damage = 2.0
			attack_range = 4.0
			windup_time = 0.4
			points = 3
			_leap_cd = randf_range(0.5, 2.0)
			_orbit = 1.0 if randf() < 0.5 else -1.0
			_aim_len = 4.0
			_base_color = Color(0.45, 0.26, 0.22)
		"lantern":
			speed = 2.6
			max_hp = 30.0
			damage = 5.0
			attack_range = 11.0
			windup_time = 0.9
			points = 16
			_shot_cd = 2.5
		"rust_knight":
			radius = 0.6
			speed = 2.1
			max_hp = 90.0
			damage = 14.0
			attack_range = 2.0
			windup_time = 0.9
			points = 24
			_heavy = true
		"spitter":
			radius = 0.55
			speed = 2.4
			max_hp = 32.0
			damage = 8.0
			attack_range = 14.0
			windup_time = 1.1
			points = 16
			_shot_cd = randf_range(1.5, 3.0)
		"sunken_king":
			is_boss = true
			radius = 1.3
			speed = 2.4
			max_hp = 820.0
			damage = 16.0
			attack_range = 3.0
			windup_time = 0.9
			points = 240
			_summons_left = [0.6, 0.3]
			summon_kind = "drowned"
			boss_name = "Batık Kral"
			boss_title = "Çürük Bataklık'ın boğulmuş hükümdarı"
			_slam_r = DIVE_RADIUS
			_aim_len = 16.0
			_wave_cd = 3.0
			_dive_cd = 9.0
		"bell_warden":
			is_boss = true
			radius = 1.1
			speed = 2.6
			max_hp = 700.0
			damage = 15.0
			attack_range = 2.6
			windup_time = 0.8
			points = 200
			_summons_left = [0.6, 0.3]
			summon_kind = "leech"
			_heavy = true
	return true


func _custom_height(h: float) -> float:
	match kind:
		"leech": return 1.3
		"bloater": return 1.9
		"rust_knight": return 2.0
		"spitter": return 1.5
		"sunken_king": return 3.6
		"bell_warden": return 3.4
		_: return 1.7


func _build_model(h: float) -> Node3D:
	return SwampModel.build(kind, h, _mat)


func _wants_aim() -> float:
	match kind:
		"harpooner": return 0.2
		"leech": return 0.2
		"sunken_king": return 1.6
	return 0.0


func _ready() -> void:
	super._ready()
	if kind == "bloater":
		_disc_node = SFX.SM.disc(BLOAT_RADIUS, Color(1.0, 0.15, 0.1, 0.0), 0.06)
		_disc_mat = _disc_node.material_override
		_disc_node.visible = false
		add_child(_disc_node)
	elif kind == "lantern":
		_aura = SFX.SM.ring(LANTERN_RADIUS, Color(1.0, 0.85, 0.45, 0.22), 0.1)
		add_child(_aura)
	if kind == "drowned" and emerge:
		_start_emerge()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _state == State.WINDUP and windup_time > 0.0:
		var k := clampf(1.0 - _timer / windup_time, 0.0, 1.0)
		if kind == "spitter" and is_instance_valid(_marker):
			# Hedef dairesi önce oyuncuyu izler, son %40'ta kilitlenir: zamanında kaçan kurtulur
			if k < 0.6 and is_instance_valid(target):
				_aim_pos = target.global_position
				_marker.global_position = Vector3(_aim_pos.x, 0, _aim_pos.z)
			SFX.set_marker_alpha(_marker, 0.1 + 0.35 * k)
		elif kind == "bloater" and _disc_node:
			_disc_mat.albedo_color.a = 0.12 + 0.4 * k
			_visual.scale = Vector3.ONE * (1.0 + 0.35 * k)
	elif kind == "spitter" and is_instance_valid(_marker) and _state != State.DEAD:
		_marker.queue_free()  # nişan bozuldu
		_marker = null


# ---------------------------------------------------------------- Kovalama

func _custom_chase(delta: float, dist: float, dir: Vector3) -> Vector3:
	_melee_cd -= delta
	match kind:
		"drowned":
			_dive_cd -= delta
			if _fresh_t > 0.0:
				_fresh_t -= delta
			if dist > 9.0 and _dive_cd <= 0.0 and WMap.is_water(Vector2(global_position.x, global_position.z)):
				_start_submerge()
				return Vector3.ZERO
			if dist <= attack_range:
				_begin_windup(Warn.WHITE)
				return Vector3.ZERO
			return dir * speed
		"bloater":
			if dist <= BLOAT_RADIUS - 0.7:
				windup_time = 1.0
				_begin_windup(Warn.RED)
				_disc_node.visible = true
				return Vector3.ZERO
			return dir * speed
		"harpooner":
			if _exposed_t > 0.0:
				_exposed_t -= delta
			_shot_cd -= delta
			if dist < 2.2 and _melee_cd <= 0.0:
				windup_time = 0.5
				_aim_len = 2.5
				_begin_windup(Warn.WHITE)
				return Vector3.ZERO
			if dist > 11.0:
				return dir * speed
			if dist < 5.0 and _can_back_off(delta):
				return -dir * speed * 0.5
			if _shot_cd <= 0.0:
				windup_time = 1.0
				_aim_len = 13.0
				_begin_windup(Warn.YELLOW)
				return Vector3.ZERO
			return dir.cross(Vector3.UP) * _strafe * speed * 0.4
		"leech":
			_leap_cd -= delta
			if dist < attack_range and _leap_cd <= 0.0:
				_leap_dir = dir
				_begin_windup(Warn.WHITE)
				return Vector3.ZERO
			if dist < 3.5:
				return dir.cross(Vector3.UP) * _orbit * speed * 0.8 + dir * speed * 0.2
			return dir * speed
		"lantern":
			if _lantern_ok:
				for e in get_tree().get_nodes_in_group("enemies"):
					if e != self and e.global_position.distance_to(global_position) < LANTERN_RADIUS:
						e.ward_t = maxf(e.ward_t, 0.25)
			if _flee_t > 0.0:
				_flee_t -= delta
				return -dir * speed * 1.6
			if not _lantern_ok:
				if dist <= 1.6:
					windup_time = 0.6
					_begin_windup(Warn.WHITE)
					return Vector3.ZERO
				return dir * speed
			_shot_cd -= delta
			if dist > 10.0:
				return dir * speed
			if dist < 6.0 and _can_back_off(delta):
				return -dir * speed * 0.45
			if _shot_cd <= 0.0:
				_begin_windup(Warn.YELLOW)
				return Vector3.ZERO
			return dir.cross(Vector3.UP) * _strafe * speed * 0.35
		"rust_knight":
			if dist <= attack_range:
				_begin_windup(Warn.RED)
				return Vector3.ZERO
			return dir * speed
		"spitter":
			_shot_cd -= delta
			if dist > 12.0:
				return dir * speed
			if dist < 6.0 and _can_back_off(delta):
				return -dir * speed * 0.45
			if _shot_cd <= 0.0:
				_begin_windup(Warn.YELLOW)
				_aim_pos = target.global_position
				_marker = SFX.target_marker(get_parent(), _aim_pos, 1.7, WARN_COLORS[Warn.YELLOW])
				return Vector3.ZERO
			return dir.cross(Vector3.UP) * _strafe * speed * 0.35
		"sunken_king":
			_wave_cd -= delta
			_dive_cd -= delta
			if _dive_cd <= 0.0 and dist > 4.0:
				_start_submerge()
				return Vector3.ZERO
			if dist <= attack_range:
				windup_time = 0.9
				_aim_len = 3.5
				_begin_windup(Warn.RED)
				return Vector3.ZERO
			if _wave_cd <= 0.0 and dist < 14.0:
				windup_time = 1.0
				_aim_len = 16.0
				_begin_windup(Warn.YELLOW)
				return Vector3.ZERO
			return dir * speed
		"bell_warden":
			_ring_cd -= delta
			if _ring_cd <= 0.0:
				windup_time = 1.2
				_begin_windup(Warn.RED)
				_sub = "ring"
				if not _hint_shown:
					_hint_shown = true
					FX.float_text(get_parent(), global_position + Vector3(0, 4.2, 0), "Halkadan zıpla! (Boşluk)", Color(1.0, 0.85, 0.45))
				return Vector3.ZERO
			if dist <= attack_range:
				windup_time = 0.8
				_sub = ""
				_begin_windup(Warn.RED)
				return Vector3.ZERO
			return dir * speed
	return dir * speed


# ---------------------------------------------------------------- Saldırı

func _custom_strike(dist: float, dir: Vector3) -> bool:
	match kind:
		"drowned":
			# Yakalama: hasar + kısa süre neredeyse durdurur
			_knock = dir * 4.0
			if dist <= attack_range + 0.4:
				target.take_damage(damage, dir)
				if target.has_method("apply_slow"):
					target.apply_slow(0.3, 0.8)
				FX.float_text(get_parent(), target.global_position + Vector3(0, 2.0, 0), "Yakalandın!", Color(0.75, 0.95, 0.8))
			_state = State.RECOVER
			_timer = 1.0
			return true
		"bloater":
			_explode()
			return true
		"harpooner":
			if windup_time < 0.9:
				# Yakın: zıpkın dipçiği
				_melee_cd = 2.5
				_knock = dir * 5.0
				if dist <= 2.6:
					target.take_damage(damage, dir)
				_state = State.RECOVER
				_timer = 0.8
				return true
			SFX.harpoon(get_parent(), self, target, dir, damage)
			_shot_cd = 99.0  # zıpkın dönene kadar
			_state = State.RECOVER
			_timer = 0.6
			return true
		"leech":
			_leap_dir = dir
			_state = State.CUSTOM
			_sub = "leap"
			_sub_t = 0.3
			return true
		"lantern":
			if not _lantern_ok:
				_knock = dir * 4.0
				if dist <= 2.0:
					target.take_damage(damage, dir)
				_state = State.RECOVER
				_timer = 1.0
				return true
			var a := Node3D.new()
			a.set_script(EnemyArrow)
			a.dir = dir
			a.damage = damage
			a.target = target
			a.speed = 10.0
			a.max_range = 14.0
			a.orb = true
			a.color = Color(1.0, 0.85, 0.4, 0.95)
			a.position = global_position + dir * 0.6 + Vector3(0, 1.4, 0)
			get_parent().add_child(a)
			_shot_cd = randf_range(2.6, 3.4)
			_strafe = -_strafe if randf() < 0.4 else _strafe
			_state = State.RECOVER
			_timer = 0.4
			return true
		"spitter":
			var from := global_position + Vector3(0, 1.2, 0) + forward() * 0.4
			SFX.glob(get_parent(), from, _aim_pos, target, damage, _marker)
			_marker = null
			_shot_cd = randf_range(2.8, 3.6)
			_strafe = -_strafe if randf() < 0.4 else _strafe
			_state = State.RECOVER
			_timer = 0.5
			return true
		"sunken_king":
			if windup_time >= 1.0:
				SFX.wave(get_parent(), global_position, dir, target, damage)
				if hp_ratio() < 0.5:
					for sgn in [-1.0, 1.0]:
						SFX.wave(get_parent(), global_position, dir.rotated(Vector3.UP, deg_to_rad(28.0 * sgn)), target, damage * 0.8)
				_wave_cd = randf_range(4.5, 6.0)
				_state = State.RECOVER
				_timer = 0.8
				if target.get("camera") and target.camera.has_method("shake"):
					target.camera.shake(0.25)
				return true
			return false  # çapa savurma: varsayılan hamle
		"bell_warden":
			if _sub == "ring":
				_sub = ""
				_ring()
				return true
			return false
	return false


func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	_disc_node.visible = false
	FX.blast(get_parent(), global_position + Vector3(0, 0.8, 0), Color(0.55, 0.85, 0.25, 0.5), BLOAT_RADIUS)
	FX.ring(get_parent(), global_position, Color(0.65, 1.0, 0.3, 0.85), BLOAT_RADIUS, 0.35)
	var to := target.global_position - global_position
	to.y = 0
	if to.length() <= BLOAT_RADIUS:
		target.take_damage(damage, to.normalized() if to.length() > 0.01 else Vector3.FORWARD)
		if target.has_method("add_poison"):
			target.add_poison(45.0)
	SFX.poison_zone(get_parent(), global_position, target, 2.6, 6.0, 22.0)
	if target.get("camera") and target.camera.has_method("shake"):
		target.camera.shake(0.3)
	points = points / 2
	_die()


func _ring() -> void:
	FX.ring(get_parent(), global_position, Color(1.0, 0.85, 0.45, 0.9), 3.0, 0.3)
	SFX.bell_ring(get_parent(), global_position, target, damage)
	if hp_ratio() < 0.5:
		get_tree().create_timer(0.7).timeout.connect(func():
			if is_instance_valid(self) and _state != State.DEAD:
				SFX.bell_ring(get_parent(), global_position, target, damage))
	if target.get("camera") and target.camera.has_method("shake"):
		target.camera.shake(0.3)
	_ring_cd = randf_range(5.0, 7.0)
	_state = State.RECOVER
	_timer = 0.9


## Zıpkın döndü: vurduysa hemen yakın saldırıya geçer, ıskaladıysa savunmasız kalır.
func harpoon_result(hit: bool) -> void:
	if _state == State.DEAD:
		return
	if hit:
		_shot_cd = randf_range(3.5, 4.5)
		_melee_cd = 0.0
	else:
		_shot_cd = randf_range(3.0, 4.0)
		_exposed_t = 2.5
		_state = State.RECOVER
		_timer = 2.5
		FX.float_text(get_parent(), global_position + Vector3(0, 2.2, 0), "Savunmasız!", Color(1.0, 0.85, 0.4))


# ---------------------------------------------------------------- Özel durumlar

func _start_emerge() -> void:
	_state = State.CUSTOM
	_sub = "emerge"
	_sub_t = 1.4
	_visual.position.y = -1.8
	_hp_bar.visible = false


func _start_submerge() -> void:
	_state = State.CUSTOM
	_sub = "sink"
	_sub_t = 0.6
	_hide_warning()
	FX.ring(get_parent(), global_position, Color(0.6, 0.85, 0.75, 0.7), radius + 1.0, 0.4)


func _custom_state(delta: float, dist: float, dir: Vector3) -> Vector3:
	_sub_t -= delta
	match _sub:
		"emerge":
			# 0,8 sn kabarcık, sonra 0,6 sn yükseliş
			if _sub_t > 0.6:
				if int(_sub_t * 8.0) % 2 == 0:
					SFX.bubbles(get_parent(), global_position, radius + 0.3)
			else:
				_visual.position.y = lerpf(-1.8, 0.0, clampf(1.0 - _sub_t / 0.6, 0.0, 1.0))
			if _sub_t <= 0.0:
				_visual.position.y = 0.0
				_fresh_t = 1.2
				FX.ring(get_parent(), global_position, Color(0.6, 0.85, 0.75, 0.6), radius + 0.8, 0.35)
				_state = State.CHASE
				_sub = ""
			return Vector3.ZERO
		"sink":
			_visual.position.y = lerpf(0.0, -2.5 if is_boss else -1.8, clampf(1.0 - _sub_t / 0.6, 0.0, 1.0))
			if _sub_t <= 0.0:
				_sub = "under"
				_sub_t = 1.2 if is_boss else 1.0
				collision_layer = 0
				_visual.visible = false
			return Vector3.ZERO
		"under":
			# Görünmeden oyuncuya doğru gider; boss kabarcık izi bırakır
			if randf() < delta * 6.0:
				SFX.bubbles(get_parent(), global_position, 0.6)
			if _sub_t <= 0.0:
				_visual.visible = true
				collision_layer = 4
				if is_boss:
					# Çıkacağı yer: oyuncunun altı, kırmızı daire (bozulmaz, atıl!)
					global_position = Vector3(target.global_position.x, 0, target.global_position.z)
					_slam_disc.visible = true
					_slam_mat.albedo_color.a = 0.15
					_show_warning(Warn.RED)
					_sub = "erupt"
					_sub_t = 1.0
				else:
					var a := randf() * TAU
					global_position = target.global_position + Vector3(cos(a), 0, sin(a)) * 2.5
					global_position.y = 0.0
					_dive_cd = randf_range(7.0, 10.0)
					_start_emerge()
					_sub_t = 1.0
				return Vector3.ZERO
			if dist > 2.0:
				return dir * (6.5 if not is_boss else 9.0)
			return Vector3.ZERO
		"erupt":
			var k := 1.0 - _sub_t / 1.0
			_slam_mat.albedo_color.a = 0.15 + 0.4 * k
			if int(_sub_t * 10.0) % 2 == 0:
				SFX.bubbles(get_parent(), global_position, DIVE_RADIUS * 0.7)
			if _sub_t <= 0.0:
				_hide_warning()
				_slam_disc.visible = false
				var tw := create_tween()
				tw.tween_property(_visual, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_BACK)
				FX.ring(get_parent(), global_position, Color(0.55, 0.85, 0.75, 0.9), DIVE_RADIUS + 0.5, 0.4)
				FX.blast(get_parent(), global_position + Vector3(0, 0.4, 0), Color(0.45, 0.65, 0.55, 0.45), DIVE_RADIUS)
				if dist <= DIVE_RADIUS:
					target.take_damage(damage * 1.3, dir)
				if target.get("camera") and target.camera.has_method("shake"):
					target.camera.shake(0.45)
				_dive_cd = randf_range(9.0, 12.0)
				_sub = ""
				_state = State.RECOVER
				_timer = 1.3
			return Vector3.ZERO
		"leap":
			if dist < 0.9 and not target.is_dashing():
				_attach()
				return Vector3.ZERO
			if _sub_t <= 0.0:
				_sub = ""
				_state = State.RECOVER
				_timer = 0.6
				_leap_cd = randf_range(1.5, 2.5)
			return _leap_dir * 14.0
		"attached":
			if not is_instance_valid(target) or target.is_dashing() or target.get("_dead"):
				_detach()
				return Vector3.ZERO
			_drain_t -= delta
			if _drain_t <= 0.0:
				_drain_t = 0.5
				if target.has_method("drain"):
					target.drain(damage)
				hp = minf(hp + damage * 0.5, max_hp)
				_update_hp_bar()
			if target.has_method("apply_slow"):
				target.apply_slow(0.88, 0.2)
			global_position = target.global_position + _attach_off
			global_position.y = 0.0
			return Vector3.ZERO
	_state = State.CHASE
	return Vector3.ZERO


func _attach() -> void:
	_sub = "attached"
	_drain_t = 0.3
	var a := randf() * TAU
	_attach_off = Vector3(cos(a), 0, sin(a)) * 0.45
	collision_mask = 0
	collision_layer = 4
	_visual.position.y = randf_range(0.6, 1.1)
	_visual.rotation.x = deg_to_rad(-70)
	FX.float_text(get_parent(), global_position + Vector3(0, 2.0, 0), "Sülük!", Color(0.9, 0.5, 0.5))


func _detach() -> void:
	_sub = ""
	collision_mask = 1 | 2 | 4
	_visual.position.y = 0.0
	_visual.rotation.x = 0.0
	_knock = (global_position - target.global_position).normalized() * 8.0 if is_instance_valid(target) else Vector3.ZERO
	_state = State.STAGGER
	_timer = 0.9
	_leap_cd = randf_range(2.0, 3.0)
	FX.float_text(get_parent(), global_position + Vector3(0, 1.2, 0), "silkelendi", Color(0.85, 0.85, 0.85))


# ---------------------------------------------------------------- Hasar alma

func _custom_hit(amount: float, from_dir: Vector3) -> float:
	match kind:
		"drowned":
			if _state == State.CUSTOM and _sub in ["sink", "under"]:
				return 0.0
			if _state == State.CUSTOM and _sub == "emerge" and _sub_t > 0.6:
				return 0.0  # henüz suyun altında
			if _fresh_t > 0.0 or (_state == State.CUSTOM and _sub == "emerge"):
				FX.float_text(get_parent(), global_position + Vector3(0, 2.0, 0), "Sudan çıkarken!", Color(0.7, 1.0, 0.85))
				return amount * 2.0
		"sunken_king":
			if _state == State.CUSTOM and _sub in ["sink", "under"]:
				return 0.0
		"harpooner":
			if _exposed_t > 0.0:
				return amount * 1.5
		"lantern":
			if _lantern_ok:
				_lantern_hp -= amount if amount < 20.0 else 999.0
				if _lantern_hp <= 0.0:
					_break_lantern()
		"rust_knight":
			if _shield_up and from_dir.length() > 0.01 and forward().dot(from_dir.normalized()) < -0.2:
				if amount >= 25.0:
					_shield_up = false
					var sh: Node3D = _model.get_meta("shield")
					sh.visible = false
					FX.ring(get_parent(), global_position, Color(1.0, 0.6, 0.3, 0.9), 2.0, 0.3)
					FX.float_text(get_parent(), global_position + Vector3(0, 2.4, 0), "Kalkan kırıldı!", Color(1.0, 0.65, 0.3))
					_heavy = false
					return amount
				FX.float_text(get_parent(), global_position + Vector3(0, 2.2, 0), "kalkan", Color(0.8, 0.75, 0.65))
				return amount * 0.3
	return amount


func _break_lantern() -> void:
	_lantern_ok = false
	var lamp: Node3D = _model.get_meta("lantern")
	lamp.visible = false
	_aura.visible = false
	_flee_t = 3.5
	FX.blast(get_parent(), global_position + Vector3(0, 1.8, 0), Color(1.0, 0.85, 0.4, 0.5), 1.0)
	FX.float_text(get_parent(), global_position + Vector3(0, 2.4, 0), "Fener kırıldı!", Color(1.0, 0.85, 0.4))


func _die() -> void:
	if kind == "bloater" and not _exploded:
		# Öldürülen Şişkin de söner: küçük zehir bulutu (patlamadan zayıf)
		_exploded = true
		SFX.poison_zone(get_parent(), global_position, target, 2.0, 4.0, 18.0)
		FX.ring(get_parent(), global_position, Color(0.65, 1.0, 0.3, 0.7), 2.0, 0.3)
	if _disc_node:
		_disc_node.visible = false
	if is_instance_valid(_marker):
		_marker.queue_free()
	if _sub == "attached":
		_visual.rotation.x = 0.0
	_visual.visible = true
	super._die()

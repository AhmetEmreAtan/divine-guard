extends CharacterBody3D
## Düşman: oyuncuyu kovalar, yaklaşınca uyarı rengiyle hazırlanır ve vurur.
## "is_brute" iri, yavaş, dayanıklı ve daha sert vuran bir türdür.
## "is_boss" Mezar Bekçisi: Kül Ovası'nın komutanı. Yere vurma (kırmızı daire uyarısı) yapar,
## canı yarıya ve çeyreğe inince iskelet çağırır, ölünce Şafak Kristali parçası düşürür.
## "hound" Kül Tazısı: sürüyle gelir, oyuncunun çevresinde döner, kırmızı çizgiyle uyarıp sıçrar.
## "priest" Solgun Rahip: uzakta durur, ölen iskeletleri diriltir, yakın dostlarına kemik kalkanı
## verir, solgun ışık küresi atar. Vurulunca büyüsü bozulur.
##
## Fısıltılı Orman ruhları (is_spirit: yeteneklerin ışığından %25 fazla hasar alır):
##   "whisper" Fısıltı: görünmez yaklaşır (yerde soluk iz), arkanda belirip vurur; görünürken kırılgan.
##   "rootdead" Kök Ölüsü (ruh değil, ağaca gömülü ceset): yavaş, bozulmaz; yerden kök fırlatır
##       (kırmızı daire), sırtından vurulunca çok hasar alır.
##   "ghost_hunter" Hayalet Avcı: seni işaretler (uzun sarı çizgi), güçlü tek ok atar.
##   "mourner" Yas Tutan: uzakta durur; ağıdı yakındaki ruhları hızlandırır, ayağının dibine
##       seni yavaşlatan sarı halka bırakır. Vurulunca ağıdı bozulur.
##   "raven" Kuzgun Ruhu: sürüyle havada döner, beyaz uyarıyla dalış yapar.
##   "weeping_mother" Ağlayan Ana (orman bossu): çığlık konisi (kırmızı), sisin içinde kaybolup
##       başka yerde belirir, canı azalınca Fısıltı çağırır.
##   "silent_warden" Sessiz Bekçi (Kovuk Ağacı bossu): görünmez yaklaşır, belirince çevresini
##       biçer (kırmızı daire), görünürken ağır vuruşlar yapar, Fısıltı çağırır.
##
## Uyarı (Arkham tarzı): her saldırıdan önce başın üstünde şimşek işareti çıkar.
##   Beyaz = normal (vurarak bozulur ya da atılarak kaçılır), Kırmızı = bozulmaz (atıl!),
##   Sarı = menzilli (yerde gideceği çizgi de görünür).

signal died(points: int, pos: Vector3, brute: bool)
signal summon(pos: Vector3, count: int)
signal raise_dead(pos: Vector3)

const FX := preload("res://scripts/fx.gd")
const EnemyModel := preload("res://scripts/enemy_model.gd")
const EnemyArrow := preload("res://scripts/enemy_arrow.gd")
const MK := preload("res://scripts/world/mesh_kit.gd")
const SlowZone := preload("res://scripts/slow_zone.gd")

enum State { CHASE, WINDUP, RECOVER, STAGGER, DEAD, SLAM, LEAP, CAST, ROOT, VANISH, CUSTOM }
enum Warn { WHITE, RED, YELLOW }
const WARN_COLORS := [Color(0.92, 0.97, 1.0), Color(1.0, 0.18, 0.12), Color(1.0, 0.82, 0.2)]

var target: Node3D
## skeleton (iskelet savaşçı), archer (iskelet okçu), rat (leş faresi), brute (kül devi),
## hound (Kül Tazısı), priest (Solgun Rahip), boss, archpriest; orman: whisper, rootdead,
## ghost_hunter, mourner, raven, weeping_mother, silent_warden
var kind := "skeleton"
var is_brute := false
var radius := 0.5

var speed := 3.6
var max_hp := 30.0
var hp := 30.0
var damage := 6.0
var attack_range := 1.5
var windup_time := 0.45
var points := 10
var is_boss := false
var _shot_cd := 1.5
var _strafe := 1.0
var boss_name := "Mezar Bekçisi"
var boss_title := "Kül Ovası'nın komutanı"
var _slam_cd := 4.0
var _slam_disc: MeshInstance3D
var _slam_mat: StandardMaterial3D
var _summons_left := [0.5, 0.25]
## Bossun çağırdığı tür (main.gd / zindan okur)
var summon_kind := "skeleton"
var _slam_r := 4.2
const SLAM_RADIUS := 4.2
const SLAM_WINDUP := 1.0

## Rahibin dirilttiği iskelet: az puan verir, ikinci kez dirilemez.
var raised := false
## Kemik kalkanı (Solgun Rahip verir): hasarı önce bu emer.
var shield := 0.0
var _shield_mesh: MeshInstance3D
var _ability_cd := 3.0
var _raises_left := 2
var _cast_kind := ""
var _cast_corpse: Node3D
var _cast_marker: MeshInstance3D
var _leap_cd := 2.0
var _leap_dir := Vector3.FORWARD
var _leap_hit := false
var _orbit := 1.0

# Orman ruhları
var is_spirit := false
## Fısıltı / Sessiz Bekçi görünmezken true: vurulamaz, haritada görünmez.
var cloaked := false
var _reveal_t := 0.0
var _foot_t := 0.0
var _haste_t := 0.0
var _heavy := false  # bozulmaz (Kök Ölüsü)
var _leap_speed := 17.0
var _root_disc: MeshInstance3D
var _root_pos := Vector3.ZERO
var _cone: MeshInstance3D
var _cone_mat: StandardMaterial3D
var _cone_dir := Vector3.FORWARD
const ROOT_RADIUS := 1.7
const ROOT_TIME := 1.0
const CONE_RANGE := 9.0
const CONE_HALF_DEG := 32.0

# Uyarı işareti ve yer çizgisi
var _warn: MeshInstance3D
var _warn_mat: StandardMaterial3D
var _warn_kind := Warn.WHITE
var _aim_line: MeshInstance3D
var _aim_mat: StandardMaterial3D
var _aim_len := 6.0

# Yargı Mührü: işaretli düşman fazla hasar alır
var mark_timer := 0.0
var mark_amp := 0.0
var _mark_mesh: MeshInstance3D

var _state := State.CHASE
var _timer := 0.0
var _knock := Vector3.ZERO
var _mat: StandardMaterial3D
var _base_color := Color(0.85, 0.3, 0.3)
var _visual: Node3D
var _model: Node3D
var _walk_t := 0.0
var _walk_amt := 0.0
## Menzilliler geri çekilirken yorulur: en fazla BACKOFF_MAX sn kaçar, sonra bir süre yerinde durup ateş eder.
const BACKOFF_MAX := 1.1
const BACKOFF_REST := 2.6
var _backoff := 0.0
var _backoff_rest := 0.0
var _hp_bar: MeshInstance3D
## Biyomda yaşayan (gündüz de dolaşan) düşman: evinin çevresinde gezinir, oyuncu yaklaşınca ya da
## vurulunca saldırır (sürüsünü de uyandırır); evinden çok uzaklaşırsa geri döner.
var home := Vector3.INF
var aggro := true
const AGGRO_R := 11.0
const LEASH_R := 34.0
var _wander_to := Vector3.INF
var _wander_t := 0.0
## Alt sınıf (swamp_enemy.gd gibi) kendi davranışını kancalarla ekler: true ise _custom_* çağrılır.
var _custom := false
## Fenerci'nin ışığında: aldığı hasar %30 azalır.
var ward_t := 0.0
var _ward_mesh: MeshInstance3D
var _hp_bar_w := 1.0
var _hp_fill_mesh: QuadMesh
var _hp_fill_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("enemies")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	if is_brute:
		kind = "brute"
	if is_boss and kind == "skeleton":
		kind = "boss"
	_base_color = Color(0.86, 0.83, 0.74)  # kemik
	if _custom_stats():
		pass
	elif kind == "archer":
		speed = randf_range(3.0, 3.6)
		max_hp = 22.0
		damage = 8.0
		attack_range = 11.0
		windup_time = 0.7
		points = 12
	elif kind == "rat":
		radius = 0.32
		speed = randf_range(5.2, 6.0)
		max_hp = 12.0
		damage = 3.0
		attack_range = 1.0
		windup_time = 0.3
		points = 4
		_base_color = Color(0.5, 0.52, 0.42)  # çürümüş, yeşilimsi gri
	elif kind == "hound":
		radius = 0.42
		speed = randf_range(6.0, 6.8)
		max_hp = 18.0
		damage = 7.0
		attack_range = 7.5
		windup_time = 0.6
		points = 8
		_leap_cd = randf_range(1.0, 2.5)
		_orbit = 1.0 if randf() < 0.5 else -1.0
		_base_color = Color(0.8, 0.76, 0.68)
	elif kind == "priest":
		speed = 2.8
		max_hp = 30.0
		damage = 6.0
		attack_range = 12.0
		windup_time = 0.8
		points = 15
		_shot_cd = 2.5
	elif kind == "archpriest":
		# Solgun Başrahip Morvan (Unutulmuş Mahzen bossu): ışık küresi yelpazesi (sarı),
		# yakına gelene kemik halkası (kırmızı daire), canı 2/3 ve 1/3'te ölü çağırır.
		radius = 1.0
		speed = 2.3
		max_hp = 520.0
		damage = 9.0
		attack_range = 14.0
		windup_time = 0.9
		points = 160
		_shot_cd = 2.0
		_summons_left = [0.66, 0.33]
	elif kind == "whisper":
		is_spirit = true
		radius = 0.45
		speed = randf_range(4.4, 5.0)
		max_hp = 24.0
		damage = 9.0
		attack_range = 1.7
		windup_time = 0.5
		points = 12
	elif kind == "rootdead":
		radius = 0.7
		speed = 1.7
		max_hp = 75.0
		damage = 11.0
		attack_range = 1.9
		windup_time = 0.7
		points = 22
		_heavy = true
		_ability_cd = randf_range(1.5, 3.0)
		_base_color = Color(0.5, 0.45, 0.38)
	elif kind == "ghost_hunter":
		is_spirit = true
		speed = 3.0
		max_hp = 26.0
		damage = 14.0
		attack_range = 16.0
		windup_time = 1.1
		points = 16
		_shot_cd = 2.5
	elif kind == "mourner":
		is_spirit = true
		speed = 2.7
		max_hp = 32.0
		damage = 6.0
		attack_range = 12.0
		windup_time = 0.8
		points = 16
		_shot_cd = 3.0
		_ability_cd = randf_range(2.0, 4.0)
	elif kind == "raven":
		is_spirit = true
		radius = 0.3
		speed = randf_range(6.2, 7.0)
		max_hp = 9.0
		damage = 4.0
		attack_range = 6.0
		windup_time = 0.45
		points = 4
		_leap_speed = 15.0
		_leap_cd = randf_range(0.8, 2.5)
		_orbit = 1.0 if randf() < 0.5 else -1.0
	elif kind == "weeping_mother":
		is_spirit = true
		radius = 1.1
		speed = 2.6
		max_hp = 720.0
		damage = 14.0
		attack_range = 2.6
		windup_time = 1.1
		points = 220
		_shot_cd = 3.0
		_ability_cd = 9.0
		_summons_left = [0.6, 0.3]
		summon_kind = "whisper"
		boss_name = "Ağlayan Ana"
		boss_title = "Fısıltılı Orman'ın yaslı kraliçesi"
	elif kind == "silent_warden":
		is_spirit = true
		radius = 1.0
		speed = 3.4
		max_hp = 620.0
		damage = 15.0
		attack_range = 2.4
		windup_time = 0.8
		points = 180
		_summons_left = [0.6, 0.3]
		summon_kind = "whisper"
		_slam_r = 3.4
	elif is_brute:
		radius = 0.85
		speed = 2.4
		max_hp = 80.0
		damage = 12.0
		attack_range = 2.1
		windup_time = 0.7
		points = 30
	elif is_boss:
		radius = 1.3
		speed = 2.7
		max_hp = 650.0
		damage = 16.0
		attack_range = 2.9
		windup_time = 0.75
		points = 200
	elif kind == "skeleton":
		speed = randf_range(3.2, 4.2)
	hp = max_hp
	if is_spirit:
		_base_color = Color(0.72, 0.9, 0.95, 0.72)  # soluk ruh
	if kind in ["whisper", "silent_warden"]:
		cloaked = true

	var h := radius * 2.6
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = h
	shape.shape = cyl
	shape.position.y = h / 2.0
	add_child(shape)

	_visual = Node3D.new()
	add_child(_visual)
	_mat = StandardMaterial3D.new()
	if is_spirit:
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = _base_color
	_mat.emission_enabled = true
	_mat.emission = Color.BLACK
	var h_model := 1.6 * (radius / 0.5) if kind != "rat" else 0.9
	if kind == "hound" or kind == "priest":
		h_model = 1.6
	if kind in ["whisper", "ghost_hunter", "mourner", "rootdead"]:
		h_model = 1.75 if kind != "rootdead" else 2.0
	elif kind == "raven":
		h_model = 1.0
	elif kind == "weeping_mother":
		h_model = 3.6
	elif kind == "silent_warden":
		h_model = 3.3
	if kind == "archpriest":
		h_model = 3.2
	elif kind == "boss":
		h_model = 3.4
	elif kind == "brute":
		h_model = 2.3
	h_model = _custom_height(h_model)
	_model = _build_model(h_model)
	_visual.add_child(_model)
	_walk_t = randf() * TAU
	if kind == "raven":
		_visual.position.y = 1.0  # havada uçar

	# Can barı (kameraya dönük): koyu zemin + soldan dolan dolgu. Billboard ölçeği yok
	# saydığı için dolgu, mesh boyu ve ofsetiyle kısaltılır (_update_hp_bar).
	_hp_bar_w = maxf(radius * 2.2, 0.9)
	_hp_bar = MeshInstance3D.new()
	var bg := QuadMesh.new()
	bg.size = Vector2(_hp_bar_w + 0.08, 0.2)
	_hp_bar.mesh = bg
	_hp_bar.material_override = _bar_material(Color(0.05, 0.04, 0.05, 0.85), 0)
	_hp_bar.position.y = maxf(h, h_model) + 0.3
	_hp_bar.visible = false
	_hp_fill_mesh = QuadMesh.new()
	_hp_fill_mesh.size = Vector2(_hp_bar_w, 0.12)
	var fill := MeshInstance3D.new()
	fill.mesh = _hp_fill_mesh
	_hp_fill_mat = _bar_material(Color(0.3, 1.0, 0.4), 1)
	fill.material_override = _hp_fill_mat
	_hp_bar.add_child(fill)
	add_child(_hp_bar)

	if is_boss:
		# Yere vurma uyarısı (kırmızı daire)
		_slam_disc = MeshInstance3D.new()
		var cm2 := CylinderMesh.new()
		cm2.top_radius = _slam_r
		cm2.bottom_radius = _slam_r
		cm2.height = 0.02
		cm2.radial_segments = 28
		cm2.rings = 1
		_slam_disc.mesh = cm2
		_slam_mat = FX.glow_material(Color(1.0, 0.15, 0.1, 0.0))
		_slam_disc.material_override = _slam_mat
		_slam_disc.position.y = 0.06
		_slam_disc.visible = false
		add_child(_slam_disc)
		_hp_bar.visible = false  # boss can barı ekranın üstünde (HUD)

	# Yargı Mührü simgesi: başın üstünde dönen mor halka
	_mark_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.6
	tm.outer_radius = radius * 0.8
	tm.rings = 16
	tm.ring_segments = 4
	_mark_mesh.mesh = tm
	_mark_mesh.material_override = FX.glow_material(Color(0.85, 0.6, 1.0, 0.85))
	_mark_mesh.position.y = h + 0.7
	_mark_mesh.visible = false
	add_child(_mark_mesh)

	# Kemik kalkanı: gövdeyi saran soluk halka
	_shield_mesh = MeshInstance3D.new()
	var sm := TorusMesh.new()
	sm.inner_radius = radius + 0.15
	sm.outer_radius = radius + 0.3
	sm.rings = 16
	sm.ring_segments = 4
	_shield_mesh.mesh = sm
	_shield_mesh.material_override = FX.glow_material(Color(0.75, 0.95, 0.9, 0.55))
	_shield_mesh.position.y = h * 0.5
	_shield_mesh.visible = false
	add_child(_shield_mesh)
	# Fenerci ışığı: ayak altında altın halka
	_ward_mesh = MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = radius + 0.1
	wm.outer_radius = radius + 0.22
	wm.rings = 16
	wm.ring_segments = 4
	_ward_mesh.mesh = wm
	_ward_mesh.material_override = FX.glow_material(Color(1.0, 0.85, 0.45, 0.6))
	_ward_mesh.position.y = 0.1
	_ward_mesh.visible = false
	add_child(_ward_mesh)

	# Arkham tarzı uyarı: başın üstünde şimşek
	_warn = MeshInstance3D.new()
	_warn.mesh = _bolt_mesh()
	_warn_mat = StandardMaterial3D.new()
	_warn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warn_mat.vertex_color_use_as_albedo = true
	_warn_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_warn_mat.no_depth_test = true
	_warn_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_warn_mat.render_priority = 10
	_warn.material_override = _warn_mat
	_warn.position.y = maxf(h, h_model) + (0.75 if not is_boss else 1.1)
	_warn.visible = false
	add_child(_warn)

	# Yer çizgisi: menzilli saldırının ve tazı sıçramasının gideceği yol
	if kind in ["archer", "priest", "hound", "ghost_hunter", "mourner", "raven"] or _wants_aim() > 0.0:
		_aim_line = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5 if kind == "hound" else (0.3 if kind == "raven" else 0.18), 0.02, 1.0)
		if _wants_aim() > 0.0:
			bm.size.x = _wants_aim()
		_aim_line.mesh = bm
		_aim_mat = FX.glow_material(Color(1, 1, 1, 0.0))
		_aim_line.material_override = _aim_mat
		_aim_line.position.y = 0.06
		_aim_line.visible = false
		add_child(_aim_line)

	if kind == "weeping_mother":
		# Çığlık konisi: yerde kırmızı yelpaze
		_cone = MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var seg := 12
		for i in seg:
			var a0 := deg_to_rad(-CONE_HALF_DEG + 2.0 * CONE_HALF_DEG * i / seg)
			var a1 := deg_to_rad(-CONE_HALF_DEG + 2.0 * CONE_HALF_DEG * (i + 1) / seg)
			st.add_vertex(Vector3.ZERO)
			st.add_vertex(Vector3(sin(a0), 0, -cos(a0)) * CONE_RANGE)
			st.add_vertex(Vector3(sin(a1), 0, -cos(a1)) * CONE_RANGE)
		_cone.mesh = st.commit()
		_cone_mat = FX.glow_material(Color(1.0, 0.15, 0.1, 0.0))
		_cone.material_override = _cone_mat
		_cone.position.y = 0.07
		_cone.visible = false
		add_child(_cone)
	if cloaked:
		_set_cloak(true, true)


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return
	if burn_t > 0.0:
		_tick_burn(delta)
		if _state == State.DEAD:
			return
	if mark_timer > 0.0:
		mark_timer -= delta
		_mark_mesh.rotation.y += delta * 3.0
		_mark_mesh.visible = mark_timer > 0.0
	if not is_instance_valid(target):
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0
	var dist := to.length()
	var dir := to.normalized() if dist > 0.01 else Vector3.FORWARD

	var move := Vector3.ZERO
	_check_leash(dist)
	if is_boss:
		_slam_cd -= delta
	match _state:
		State.CHASE:
			_visual.rotation.y = atan2(-dir.x, -dir.z)
			if not aggro and not _wake(dist):
				move = _idle_move(delta)
				if move.length() > 0.1:
					_visual.rotation.y = atan2(-move.x, -move.z)
			elif kind in ["boss", "archpriest"] and _slam_cd <= 0.0 and dist < (4.6 if kind == "archpriest" else 7.0):
				_state = State.SLAM
				_timer = SLAM_WINDUP
				_slam_disc.visible = true
				_show_warning(Warn.RED)
			elif _custom:
				move = _custom_chase(delta, dist, dir)
			elif kind in ["whisper", "silent_warden"]:
				move = _whisper_chase(delta, dist, dir)
			elif kind == "rootdead":
				move = _rootdead_chase(delta, dist, dir)
			elif kind == "weeping_mother":
				move = _mother_chase(delta, dist, dir)
			elif kind == "hound" or kind == "raven":
				move = _hound_chase(delta, dist, dir)
			elif kind == "priest" or kind == "mourner":
				move = _priest_chase(delta, dist, dir)
			elif kind == "archpriest":
				_shot_cd -= delta
				if _shot_cd <= 0.0:
					_begin_windup(Warn.YELLOW)
				elif dist > 9.0:
					move = dir * speed
				elif dist < 4.0:
					move = -dir * speed * 0.45
				else:
					move = dir.cross(Vector3.UP) * _strafe * speed * 0.5
			elif kind == "archer" or kind == "ghost_hunter":
				# Mesafeyi korur: çok yakınsa geri çekilir, uzaksa yaklaşır, arada yan yana kayıp ok atar
				_shot_cd -= delta
				var far := 10.0 if kind == "archer" else 13.0
				if dist > far:
					move = dir * speed
				elif dist < (5.5 if kind == "archer" else 7.0) and _can_back_off(delta):
					move = -dir * speed * 0.45
				else:
					move = dir.cross(Vector3.UP) * _strafe * speed * 0.4
					if _shot_cd <= 0.0:
						_begin_windup(Warn.YELLOW)
			elif dist <= attack_range:
				_begin_windup(Warn.RED if (is_brute or is_boss) else Warn.WHITE)
			else:
				move = dir * speed
		State.WINDUP:
			_timer -= delta
			var k := 1.0 - _timer / windup_time
			_mat.emission = (Color(0.45, 0.85, 1.0) if is_spirit else Color(1.0, 0.6, 0.1)) * k * 1.5
			_visual.scale = Vector3.ONE * (1.0 + 0.12 * k)
			if kind == "weeping_mother":
				if k < 0.6:
					_cone_dir = dir
				_visual.rotation.y = atan2(-_cone_dir.x, -_cone_dir.z)
				if _cone.visible:
					_cone.rotation.y = atan2(-_cone_dir.x, -_cone_dir.z)
					_cone_mat.albedo_color.a = 0.12 + 0.38 * k
			elif kind == "hound" or kind == "raven":
				# Son %30'da yön kilitlenir: zamanında atılan kaçar
				if k < 0.7:
					_leap_dir = dir
				_visual.rotation.y = atan2(-_leap_dir.x, -_leap_dir.z)
				_update_aim(_leap_dir, k)
			elif _aim_line:
				_visual.rotation.y = atan2(-dir.x, -dir.z)
				_update_aim(dir, k)
			if _timer <= 0.0:
				_strike(dist, dir)
		State.SLAM:
			_timer -= delta
			var k := 1.0 - _timer / SLAM_WINDUP
			_slam_mat.albedo_color.a = 0.15 + 0.35 * k
			_visual.scale = Vector3(1.0 + 0.1 * k, 1.0 + 0.25 * k, 1.0 + 0.1 * k)
			if _timer <= 0.0:
				_slam(dist, dir)
		State.LEAP:
			_timer -= delta
			move = _leap_dir * _leap_speed
			if not _leap_hit and dist <= radius + 0.7 and target.has_method("take_damage"):
				_leap_hit = true
				target.take_damage(damage, _leap_dir)
			if _timer <= 0.0:
				_state = State.RECOVER
				_timer = 0.9
				_visual.rotation.x = 0.0
		State.ROOT:
			# Kök Ölüsü: hedefin altında kırmızı daire büyür, süre dolunca kökler fışkırır
			_timer -= delta
			var k := 1.0 - _timer / ROOT_TIME
			if is_instance_valid(_root_disc):
				(_root_disc.material_override as StandardMaterial3D).albedo_color.a = 0.15 + 0.4 * k
			_mat.emission = Color(0.6, 0.35, 0.1) * k
			if _timer <= 0.0:
				_erupt_roots()
		State.VANISH:
			# Ağlayan Ana sisin içinde: görünmez, sonra oyuncunun çevresinde başka yerde belirir
			_timer -= delta
			if _timer <= 0.0:
				var a := randf() * TAU
				global_position = target.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(6.0, 8.0)
				_set_cloak(false)
				FX.ring(get_parent(), global_position, Color(0.75, 0.95, 1.0, 0.8), 3.0, 0.5, true)
				_state = State.RECOVER
				_timer = 0.4
				_shot_cd = minf(_shot_cd, 0.6)  # belirir belirmez çığlık
		State.CAST:
			_timer -= delta
			var k := 1.0 - _timer / 1.3
			_mat.emission = Color(0.5, 1.0, 0.8) * k
			if _cast_marker:
				_cast_marker.scale = Vector3.ONE * (0.4 + 0.8 * k)
			if _timer <= 0.0:
				_finish_cast()
		State.CUSTOM:
			move = _custom_state(delta, dist, dir)
		State.RECOVER, State.STAGGER:
			_timer -= delta
			if _timer <= 0.0:
				_state = State.CHASE
				_mat.emission = Color.BLACK

	if ward_t > 0.0:
		ward_t -= delta
		_ward_mesh.visible = ward_t > 0.0
	_backoff_rest = maxf(_backoff_rest - delta, 0.0)
	if _haste_t > 0.0:
		_haste_t -= delta
		move *= 1.4
	_animate_walk(delta, move)
	_knock = _knock.move_toward(Vector3.ZERO, 30.0 * delta)
	velocity = move + _knock
	velocity.y = 0
	move_and_slide()
	global_position.y = 0.0


## Kaçma izni: art arda en fazla BACKOFF_MAX sn geri çekilir, sonra BACKOFF_REST sn yerinde kalır.
## Böylece okçu ve rahip yakalanabilir; kovalayan oyuncudan sonsuza kadar kaçamazlar.
func _can_back_off(delta: float) -> bool:
	if _backoff_rest > 0.0:
		return false
	_backoff += delta
	if _backoff >= BACKOFF_MAX:
		_backoff = 0.0
		_backoff_rest = BACKOFF_REST
	return true


## Yürüme animasyonu: adım hızı yürüme hızına bağlı, durunca bacaklar yavaşça toparlanır.
func _animate_walk(delta: float, move: Vector3) -> void:
	var ms := move.length()
	var target := clampf(ms / 3.2, 0.0, 1.2) if _state == State.CHASE else 0.0
	_walk_amt = lerpf(_walk_amt, target, 1.0 - exp(-10.0 * delta))
	_walk_t += delta * (2.5 + ms * 1.7)
	EnemyModel.animate(_model, _walk_t, _walk_amt)


func _strike(dist: float, dir: Vector3) -> void:
	_visual.scale = Vector3.ONE
	# Menzilli olanların sesi mermiden gelir (enemy_arrow.gd)
	if kind not in ["archer", "priest", "ghost_hunter", "mourner", "archpriest"]:
		Sound.play_at("enemy_swing", global_position, 3.0 if (is_brute or is_boss) else 0.0, 0.75 if (is_brute or is_boss) else 1.0)
	_mat.emission = Color.BLACK
	_hide_warning()
	if _custom and _custom_strike(dist, dir):
		return
	if kind == "weeping_mother":
		_mother_scream()
		return
	if kind == "hound" or kind == "raven":
		_state = State.LEAP
		_timer = 0.38 if kind == "hound" else 0.32
		_leap_hit = false
		_leap_cd = randf_range(2.0, 3.5)
		_visual.rotation.x = deg_to_rad(-12)
		return
	if kind == "archpriest":
		# 5'li solgun küre yelpazesi
		for k in 5:
			var d := dir.rotated(Vector3.UP, deg_to_rad(-36.0 + k * 18.0))
			var o := Node3D.new()
			o.set_script(EnemyArrow)
			o.dir = d
			o.damage = damage
			o.target = target
			o.speed = 9.5
			o.max_range = 16.0
			o.orb = true
			o.color = Color(0.65, 1.0, 0.85, 0.95)
			o.position = global_position + d * 1.2 + Vector3(0, 1.4, 0)
			get_parent().add_child(o)
		_shot_cd = randf_range(2.4, 3.4)
		_strafe = -_strafe if randf() < 0.5 else _strafe
		_state = State.RECOVER
		_timer = 0.5
		return
	if kind in ["archer", "priest", "ghost_hunter", "mourner"]:
		var a := Node3D.new()
		a.set_script(EnemyArrow)
		a.dir = dir
		a.damage = damage
		a.target = target
		if kind == "ghost_hunter":
			a.speed = 26.0
			a.max_range = 22.0
			a.color = Color(0.6, 0.95, 1.0, 0.95)
		elif kind == "priest" or kind == "mourner":
			a.speed = 9.0
			a.max_range = 14.0
			a.orb = true
			a.color = Color(0.65, 1.0, 0.85, 0.95)
		a.position = global_position + dir * 0.6 + Vector3(0, 1.0, 0)
		get_parent().add_child(a)
		_shot_cd = randf_range(1.8, 2.6) if kind == "archer" else randf_range(2.8, 3.6)
		if kind == "mourner":
			a.color = Color(0.7, 0.9, 1.0, 0.95)
		_strafe = -_strafe if randf() < 0.4 else _strafe
		_state = State.RECOVER
		_timer = 0.3
		return
	if kind == "whisper":
		_reveal_t = minf(_reveal_t, 0.9)  # vurduktan kısa süre sonra yine kaybolur
	# Hamle: biraz ileri atıl
	_knock = dir * (6.0 if not is_brute else 4.0)
	if dist <= attack_range + 0.4 and target.has_method("take_damage"):
		target.take_damage(damage, dir)
	_state = State.RECOVER
	_timer = 1.0 if not is_brute else 1.2


func _slam(dist: float, dir: Vector3) -> void:
	_visual.scale = Vector3.ONE
	Sound.play_at("slam", global_position)
	_hide_warning()
	_slam_disc.visible = false
	_slam_cd = randf_range(5.0, 7.0)
	FX.ring(get_parent(), global_position, Color(1.0, 0.5, 0.3, 0.8), _slam_r, 0.35)
	FX.blast(get_parent(), global_position + Vector3(0, 0.3, 0), Color(0.9, 0.75, 0.6, 0.4), _slam_r * 0.8)
	if dist <= _slam_r and target.has_method("take_damage"):
		target.take_damage(damage * 1.6, dir)
	if target.get("camera") and target.camera.has_method("shake"):
		target.camera.shake(0.45)
	_state = State.RECOVER
	_timer = 1.1


func take_hit(amount: float, from_dir: Vector3, crit := false) -> void:
	if _state == State.DEAD:
		return
	if not aggro:
		_wake(0.0)
	if cloaked:
		return  # görünmez ruh: vuruş içinden geçer
	if mark_timer > 0.0:
		amount *= 1.0 + mark_amp
	if kind == "whisper" or kind == "silent_warden":
		amount *= 1.4  # görünürken kırılgan
	if ward_t > 0.0:
		amount *= 0.7
	if _custom:
		amount = _custom_hit(amount, from_dir)
		if amount <= 0.0:
			return
	if kind == "rootdead" and from_dir.length() > 0.01 and forward().dot(from_dir.normalized()) > 0.35:
		amount *= 1.6
		FX.float_text(get_parent(), global_position + Vector3(0, 2.0, 0), "Sırt!", Color(1.0, 0.7, 0.3))
	if shield > 0.0:
		var absorbed := minf(shield, amount)
		shield -= absorbed
		amount -= absorbed
		if shield <= 0.0:
			_shield_mesh.visible = false
			FX.ring(get_parent(), global_position, Color(0.8, 1.0, 0.95, 0.8), radius + 0.8, 0.3)
		if amount <= 0.0:
			FX.float_text(get_parent(), global_position + Vector3(0, 1.6, 0), "kalkan", Color(0.75, 0.95, 0.9))
			_flash()
			return
	hp -= amount
	FX.damage_number(get_parent(), global_position, amount, crit, Color(1, 0.75, 1.0) if mark_timer > 0.0 else Color.WHITE)
	_knock = from_dir * (1.2 if is_boss else (9.0 if not is_brute else 4.0))
	_hp_bar.visible = not is_boss
	_update_hp_bar()
	_flash()
	if hp <= 0.0:
		_die()
		return
	if is_boss and not _summons_left.is_empty() and hp_ratio() <= _summons_left[0]:
		_summons_left.pop_front()
		summon.emit(global_position, 3)
	# Sıradan düşmanlar vurulunca saldırısı bozulur, iri olanlar ve boss bozulmaz.
	# Tazı sıçrarken ve sıçramaya hazırlanırken bozulmaz (kırmızı uyarı).
	if kind == "hound" and _state in [State.WINDUP, State.LEAP]:
		return
	if _heavy or _state == State.CUSTOM:
		return
	if not is_brute and not is_boss:
		_cancel_cast()
		_hide_warning()
		_state = State.STAGGER
		_timer = 0.25
		_visual.scale = Vector3.ONE


func hp_ratio() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


## Düşmanın baktığı yön (yatay).
func forward() -> Vector3:
	var r := _visual.rotation.y
	return Vector3(-sin(r), 0, -cos(r))


## Verilen nokta düşmanın arkasında mı? (İlahi Yargıç arkadan vuruşu)
func is_behind(pos: Vector3) -> bool:
	var to := pos - global_position
	to.y = 0
	if to.length() < 0.01:
		return false
	return forward().dot(to.normalized()) < -0.3


## Kül Baltası: saniyede dps hasar veren yanma (vuruş gibi saldırıyı bozmaz).
var burn_t := 0.0
var burn_dps := 0.0
var burn_col := Color(1.0, 0.55, 0.2)  # yanma / kanama / zehir sayısının rengi
var _burn_acc := 0.0


func ignite(dps: float, duration: float, col := Color(1.0, 0.55, 0.2)) -> void:
	burn_dps = maxf(burn_dps, dps)
	burn_t = maxf(burn_t, duration)
	burn_col = col


## Batık Dişler: her isabet zehri biriktirir (en fazla cap hasar/sn), süre tazelenir.
func envenom(add: float, duration: float, cap: float) -> void:
	burn_dps = minf(burn_dps + add, cap)
	burn_t = maxf(burn_t, duration)
	burn_col = Color(0.55, 0.95, 0.35)


func _tick_burn(delta: float) -> void:
	burn_t -= delta
	_burn_acc += burn_dps * delta
	if _burn_acc >= 2.0 or burn_t <= 0.0:
		var d := _burn_acc
		_burn_acc = 0.0
		hp -= d
		FX.damage_number(get_parent(), global_position, d, false, burn_col)
		_hp_bar.visible = not is_boss
		_hp_bar.scale.x = max(hp / max_hp, 0.0)
		if hp <= 0.0:
			_die()
	if burn_t <= 0.0:
		burn_dps = 0.0


## Muhafız Gürzü: sıradan düşmanı kısa süre sersemletir (boss ve iriler yarım süre).
func stun(sec: float) -> void:
	if _state == State.DEAD:
		return
	if is_boss:
		return
	_cancel_cast()
	_hide_warning()
	_state = State.STAGGER
	_timer = sec * (0.5 if is_brute else 1.0)
	_visual.scale = Vector3.ONE
	FX.float_text(get_parent(), global_position + Vector3(0, 2.0, 0), "Sersem", Color(1.0, 0.9, 0.5))


func apply_mark(amp: float, duration: float) -> void:
	mark_amp = amp
	mark_timer = duration
	_mark_mesh.visible = true


## Guardian Aura: düşmanı oyuncuya doğru çeker ve saldırısını bozup kovalamaya döndürür.
func pull_toward(pos: Vector3) -> void:
	if _state == State.DEAD or is_boss:
		return
	var to := pos - global_position
	to.y = 0
	_knock = to.normalized() * min(to.length() * 4.0, 14.0)
	_cancel_cast()
	_hide_warning()
	_state = State.STAGGER
	_timer = 0.3
	_visual.scale = Vector3.ONE
	_mat.emission = Color(1.0, 0.8, 0.3) * 0.8


func _flash() -> void:
	_mat.albedo_color = Color.WHITE
	var tw := create_tween()
	tw.tween_property(_mat, "albedo_color", _base_color, 0.15)


# ---------------------------------------------------------------- Biyom sakinleri (nöbet ve gezinme)

## Oyuncu yakınsa uyanır ve yakındaki uyuyan sürü arkadaşlarını da uyandırır. true = uyandı.
func _wake(dist: float) -> bool:
	if dist >= AGGRO_R:
		return false
	aggro = true
	FX.float_text(get_parent(), global_position + Vector3(0, 2.2, 0), "!", Color(1.0, 0.85, 0.3))
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and not e.aggro and e.global_position.distance_to(global_position) < 9.0:
			e.aggro = true
	return true


## Uyurken evinin çevresinde yavaşça gezinir.
func _idle_move(delta: float) -> Vector3:
	if home == Vector3.INF:
		home = global_position
	_wander_t -= delta
	if _wander_t <= 0.0 or _wander_to == Vector3.INF:
		_wander_t = randf_range(2.5, 5.0)
		var a := randf() * TAU
		_wander_to = home + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 5.0)
	var to := _wander_to - global_position
	to.y = 0
	if to.length() < 0.4:
		return Vector3.ZERO
	var far := global_position.distance_to(home) > 7.0
	return to.normalized() * speed * (0.7 if far else 0.3)


## Kovalarken evinden çok uzaklaştıysa (ve oyuncu da uzaksa) vazgeçip eve döner.
func _check_leash(dist: float) -> void:
	if aggro and home != Vector3.INF and not is_boss and dist > 16.0 and global_position.distance_to(home) > LEASH_R:
		aggro = false
		_wander_to = home


# ---------------------------------------------------------------- Alt sınıf kancaları
## Tür istatistiklerini ayarlar; true dönerse yerleşik türler atlanır.
func _custom_stats() -> bool:
	return false


## Yer çizgisi isteyen alt türler çizginin genişliğini döndürür (0 = çizgi yok).
func _wants_aim() -> float:
	return 0.0


func _custom_height(h: float) -> float:
	return h


func _build_model(h: float) -> Node3D:
	return EnemyModel.build(kind, h, _mat)


func _custom_chase(_delta: float, _dist: float, _dir: Vector3) -> Vector3:
	return Vector3.ZERO


func _custom_state(_delta: float, _dist: float, _dir: Vector3) -> Vector3:
	return Vector3.ZERO


func _custom_strike(_dist: float, _dir: Vector3) -> bool:
	return false


func _custom_hit(amount: float, _from_dir: Vector3) -> float:
	return amount


static func _bar_material(c: Color, prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = prio
	return m


## Can barını güncel cana göre kısaltır (sola yaslı) ve rengini yeşil → sarı → kırmızı yapar.
func _update_hp_bar() -> void:
	if _hp_fill_mesh == null:
		return
	var r := clampf(hp / max_hp, 0.0, 1.0)
	_hp_fill_mesh.size.x = maxf(_hp_bar_w * r, 0.001)
	_hp_fill_mesh.center_offset.x = -_hp_bar_w * (1.0 - r) * 0.5
	var c := Color(0.95, 0.2, 0.15).lerp(Color(1.0, 0.85, 0.2), clampf(r * 2.0, 0.0, 1.0))
	if r > 0.5:
		c = Color(1.0, 0.85, 0.2).lerp(Color(0.3, 1.0, 0.4), (r - 0.5) * 2.0)
	_hp_fill_mat.albedo_color = c

func _die() -> void:
	_state = State.DEAD
	Sound.play_at("spirit_die" if is_spirit else "enemy_die", global_position, 3.0 if is_boss else 0.0, 0.7 if (is_boss or is_brute) else 1.0)
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	_hp_bar.visible = false
	_mark_mesh.visible = false
	_shield_mesh.visible = false
	_ward_mesh.visible = false
	_hide_warning()
	_cancel_cast()
	_clear_ground_marks()
	if cloaked:
		_set_cloak(false, true)
	if _slam_disc:
		_slam_disc.visible = false
	if kind in ["skeleton", "archer"] and not raised:
		_leave_corpse()
	died.emit(points, global_position, is_brute)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_visual, "scale", Vector3(1.4, 0.05, 1.4), 0.25)
	tw.tween_property(_mat, "albedo_color", Color(0.2, 0.05, 0.05), 0.25)
	tw.chain().tween_interval(0.5)
	tw.chain().tween_callback(queue_free)


# ---------------------------------------------------------------- Uyarı (Arkham tarzı)

func _begin_windup(w: int) -> void:
	_state = State.WINDUP
	_timer = windup_time
	_show_warning(w)


func _show_warning(w: int) -> void:
	_warn_kind = w
	var c: Color = WARN_COLORS[w]
	_warn.mesh = _bolt_mesh(c)
	_warn.visible = true
	_warn.scale = Vector3.ZERO
	var tw := create_tween()
	var big := 1.6 if is_boss else 1.0
	tw.tween_property(_warn, "scale", Vector3.ONE * 1.35 * big, 0.08)
	tw.tween_property(_warn, "scale", Vector3.ONE * big, 0.1)
	if _aim_line:
		_aim_mat.albedo_color = Color(c.r, c.g, c.b, 0.0)


func _hide_warning() -> void:
	if _warn:
		_warn.visible = false
	if _aim_line:
		_aim_line.visible = false


func _update_aim(d: Vector3, k: float) -> void:
	var length := 11.0
	match kind:
		"hound": length = 7.0
		"raven": length = 6.0
		"ghost_hunter": length = 18.0
	if _custom:
		length = _aim_len
	_aim_line.visible = true
	_aim_line.scale.z = length
	_aim_line.rotation.y = atan2(d.x, d.z)
	_aim_line.position = Vector3(d.x * length * 0.5, 0.06, d.z * length * 0.5)
	_aim_mat.albedo_color.a = 0.1 + 0.35 * k


## Şimşek simgesi: koyu kenarlı, renkli dolgu; arkasında Arkham'daki gibi iki kısa ışın.
static var _bolt_cache := {}
static func _bolt_mesh(c := Color.WHITE) -> ArrayMesh:
	var key := c.to_html()
	if _bolt_cache.has(key):
		return _bolt_cache[key]
	var poly := PackedVector2Array([
		Vector2(-0.06, 0.5), Vector2(0.17, 0.5), Vector2(0.04, 0.1), Vector2(0.19, 0.1),
		Vector2(-0.1, -0.52), Vector2(0.0, -0.04), Vector2(-0.16, -0.04)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := Color(0.05, 0.03, 0.03)
	# Işınlar (sol ve sağ, kısa çizgiler)
	for side in [-1.0, 1.0]:
		for i in 3:
			var a := deg_to_rad(-30.0 + i * 30.0)
			var dir2 := Vector2(cos(a) * side, sin(a))
			var p0 := dir2 * 0.32
			var p1 := dir2 * 0.48
			var n := Vector2(-dir2.y, dir2.x) * 0.03
			_quad(st, p0 - n, p1 - n, p1 + n, p0 + n, -0.002, c)
	for k in 8:
		var o := Vector2.RIGHT.rotated(TAU * k / 8.0) * 0.045
		_poly(st, poly, 1.0, o, -0.001, outline)
	_poly(st, poly, 1.0, Vector2.ZERO, 0.0, c)
	var m := st.commit()
	_bolt_cache[key] = m
	return m


static func _poly(st: SurfaceTool, poly: PackedVector2Array, sc: float, off: Vector2, z: float, c: Color) -> void:
	var idx := Geometry2D.triangulate_polygon(poly)
	for i in idx:
		var p := poly[i] * sc + off
		st.set_color(c)
		st.add_vertex(Vector3(p.x, p.y, z))


static func _quad(st: SurfaceTool, a: Vector2, b: Vector2, c2: Vector2, d: Vector2, z: float, c: Color) -> void:
	for p in [a, b, c2, a, c2, d]:
		st.set_color(c)
		st.add_vertex(Vector3(p.x, p.y, z))


# ---------------------------------------------------------------- Kül Tazısı

func _hound_chase(delta: float, dist: float, dir: Vector3) -> Vector3:
	_leap_cd -= delta
	var ring := 5.2 if kind == "hound" else 4.0
	if dist > ring + 2.3:
		return dir * speed
	if _leap_cd <= 0.0:
		_leap_dir = dir
		# Tazı sıçraması bozulmaz (kırmızı); kuzgun dalışı vurularak bozulur (beyaz)
		_begin_windup(Warn.RED if kind == "hound" else Warn.WHITE)
		return Vector3.ZERO
	# Çevresinde dön, belli bir uzaklıkta kal
	var tangent := dir.cross(Vector3.UP) * _orbit
	var radial := dir * clampf(dist - ring, -1.0, 1.0)
	_visual.rotation.y = atan2(-(tangent.x + radial.x), -(tangent.z + radial.z))
	return (tangent * 0.8 + radial).normalized() * speed * 0.75


# ---------------------------------------------------------------- Solgun Rahip

func _priest_chase(delta: float, dist: float, dir: Vector3) -> Vector3:
	_ability_cd -= delta
	_shot_cd -= delta
	if kind == "mourner" and _ability_cd <= 0.0:
		_start_cast("scream", null)
		_show_warning(Warn.YELLOW)
		return Vector3.ZERO
	if kind == "priest" and _ability_cd <= 0.0:
		var corpse := _find_corpse(12.0) if _raises_left > 0 else null
		if corpse:
			_start_cast("raise", corpse)
			return Vector3.ZERO
		if _shield_allies(true) > 0:
			_start_cast("shield", null)
			return Vector3.ZERO
		_ability_cd = 1.0
	if dist > 11.0:
		return dir * speed
	if dist < 6.0 and _can_back_off(delta):
		return -dir * speed * 0.45
	if _shot_cd <= 0.0:
		_begin_windup(Warn.YELLOW)
		return Vector3.ZERO
	return dir.cross(Vector3.UP) * _strafe * speed * 0.35


func _find_corpse(max_d: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_d
	for c in get_tree().get_nodes_in_group("corpses"):
		var d := global_position.distance_to(c.global_position)
		if d < best_d:
			best = c
			best_d = d
	return best


## Yakındaki kalkansız dostları sayar; check_only false ise kalkanı verir.
func _shield_allies(check_only: bool) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or e.is_boss or e.kind == "priest" or e.shield > 0.0:
			continue
		if global_position.distance_to(e.global_position) > 12.0:
			continue
		if not check_only:
			e.give_shield(15.0 if not e.is_brute else 30.0)
			FX.bolt(get_parent(), e.global_position, Color(0.7, 1.0, 0.9, 0.7), 0.12)
		n += 1
		if n >= 3:
			break
	return n


func give_shield(amount: float) -> void:
	shield = amount
	_shield_mesh.visible = true


func _start_cast(what: String, corpse: Node3D) -> void:
	_state = State.CAST
	_timer = 1.3
	_cast_kind = what
	_cast_corpse = corpse
	var at := corpse.global_position if corpse else global_position
	if corpse:
		corpse.remove_from_group("corpses")  # başka rahip almasın
	_cast_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	cm.radial_segments = 20
	cm.rings = 1
	_cast_marker.mesh = cm
	_cast_marker.material_override = FX.glow_material(Color(0.55, 1.0, 0.75, 0.35))
	get_parent().add_child(_cast_marker)
	_cast_marker.global_position = at + Vector3(0, 0.05, 0)
	_cast_marker.scale = Vector3.ONE * 0.4


func _finish_cast() -> void:
	_mat.emission = Color.BLACK
	if _cast_kind == "raise" and is_instance_valid(_cast_corpse):
		_raises_left -= 1
		raise_dead.emit(_cast_corpse.global_position)
		_cast_corpse.queue_free()
	elif _cast_kind == "scream":
		_hide_warning()
		_mourner_wail()
	elif _cast_kind == "shield":
		_shield_allies(false)
		FX.ring(get_parent(), global_position, Color(0.7, 1.0, 0.9, 0.7), 12.0, 0.5)
	_cast_corpse = null
	if _cast_marker:
		_cast_marker.queue_free()
		_cast_marker = null
	_ability_cd = randf_range(6.0, 8.0)
	_state = State.RECOVER
	_timer = 0.6


## Büyü vurulunca bozulur; ceset yerinde kalır, tekrar diriltilebilir.
func _cancel_cast() -> void:
	if _state != State.CAST:
		return
	if is_instance_valid(_cast_corpse):
		_cast_corpse.add_to_group("corpses")
	_cast_corpse = null
	if _cast_marker:
		_cast_marker.queue_free()
		_cast_marker = null
	_ability_cd = 2.5
	_mat.emission = Color.BLACK


## İskelet ölünce yerde kemik yığını kalır; Solgun Rahip 12 sn içinde onu diriltebilir.
func _leave_corpse() -> void:
	var c := Node3D.new()
	c.add_to_group("corpses")
	var pile := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.08, 0.25)
	pile.mesh = bm
	pile.material_override = MK.mat(Color(0.82, 0.79, 0.7))
	pile.rotation.y = randf() * TAU
	c.add_child(pile)
	var skull := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.13
	sp.height = 0.24
	sp.radial_segments = 6
	sp.rings = 3
	skull.mesh = sp
	skull.material_override = MK.mat(Color(0.82, 0.79, 0.7))
	skull.position = Vector3(0.18, 0.1, 0.05)
	c.add_child(skull)
	get_parent().add_child(c)
	c.global_position = global_position
	var tw := c.create_tween()
	tw.tween_interval(12.0)
	tw.tween_callback(c.queue_free)



# ---------------------------------------------------------------- Fısıltılı Orman

## Görünmezlik (Fısıltı, Sessiz Bekçi; Ağlayan Ana kaybolurken). Görünmezken model gizli,
## vurulamaz ve haritada görünmez; yerde soluk ayak izleri kalır.
func _set_cloak(on: bool, instant := false) -> void:
	cloaked = on
	if on:
		_hp_bar.visible = false
		if instant:
			_visual.visible = false
		else:
			FX.ring(get_parent(), global_position, Color(0.75, 0.95, 1.0, 0.6), 1.6, 0.3)
			var tw := create_tween()
			tw.tween_property(_visual, "scale", Vector3(0.2, 1.4, 0.2), 0.18)
			tw.tween_callback(func(): _visual.visible = false; _visual.scale = Vector3.ONE)
	else:
		_visual.visible = true
		_visual.scale = Vector3.ONE
		if not instant:
			FX.ring(get_parent(), global_position, Color(0.75, 0.95, 1.0, 0.8), 2.0, 0.35, true)


## Fısıltı / Sessiz Bekçi: görünmezken arkana dolanır, belirip vurur; bir süre görünür kalıp yine kaybolur.
func _whisper_chase(delta: float, dist: float, dir: Vector3) -> Vector3:
	if cloaked:
		var behind: Vector3 = target.global_position
		var f = target.get("facing")
		if f is Vector3:
			behind -= (f as Vector3) * 1.8
		var to := behind - global_position
		to.y = 0
		_foot_t -= delta
		if _foot_t <= 0.0:
			_foot_t = 0.32
			_footprint()
		if to.length() < 1.0 or dist < 2.0:
			_set_cloak(false)
			_reveal_t = 2.6 if kind == "whisper" else 4.5
			if kind == "silent_warden":
				# Belirir belirmez çevresini biçer: kırmızı daire
				_state = State.SLAM
				_timer = SLAM_WINDUP
				_slam_disc.visible = true
				_show_warning(Warn.RED)
			else:
				_begin_windup(Warn.WHITE)
			return Vector3.ZERO
		_visual.rotation.y = atan2(-to.x, -to.z)
		return to.normalized() * speed * 1.15
	_reveal_t -= delta
	if _reveal_t <= 0.0:
		_set_cloak(true)
		return Vector3.ZERO
	if dist <= attack_range:
		_begin_windup(Warn.RED if is_boss else Warn.WHITE)
		return Vector3.ZERO
	return dir * speed


func _footprint() -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.01, 0.34) * (2.0 if is_boss else 1.0)
	m.mesh = bm
	var mat := FX.glow_material(Color(0.7, 0.92, 1.0, 0.35))
	m.material_override = mat
	get_parent().add_child(m)
	m.global_position = global_position + Vector3(randf_range(-0.15, 0.15), 0.04, randf_range(-0.15, 0.15))
	m.rotation.y = _visual.rotation.y
	var tw := m.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.6)
	tw.tween_callback(m.queue_free)


## Kök Ölüsü: yavaşça yürür; aradaki mesafede yerden kök fırlatır, yakındaysa ağır vurur.
func _rootdead_chase(delta: float, dist: float, dir: Vector3) -> Vector3:
	_ability_cd -= delta
	if dist <= attack_range:
		_begin_windup(Warn.RED)
		return Vector3.ZERO
	if _ability_cd <= 0.0 and dist < 11.0:
		_state = State.ROOT
		_timer = ROOT_TIME
		_root_pos = target.global_position
		_root_disc = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = ROOT_RADIUS
		cm.bottom_radius = ROOT_RADIUS
		cm.height = 0.02
		cm.radial_segments = 20
		cm.rings = 1
		_root_disc.mesh = cm
		_root_disc.material_override = FX.glow_material(Color(1.0, 0.15, 0.1, 0.15))
		get_parent().add_child(_root_disc)
		_root_disc.global_position = _root_pos + Vector3(0, 0.06, 0)
		_show_warning(Warn.RED)
		return Vector3.ZERO
	return dir * speed


func _erupt_roots() -> void:
	_hide_warning()
	_mat.emission = Color.BLACK
	if is_instance_valid(_root_disc):
		_root_disc.queue_free()
	_root_disc = null
	# Yerden fışkıran sivri kökler
	var wood := MK.mat(Color(0.3, 0.22, 0.15))
	for k in 6:
		var a := TAU * k / 6.0 + randf() * 0.4
		var spike := MeshInstance3D.new()
		spike.mesh = MK.cone(0.16, 1.4, 4)
		spike.material_override = wood
		get_parent().add_child(spike)
		var r := randf_range(0.2, ROOT_RADIUS * 0.8)
		spike.global_position = _root_pos + Vector3(cos(a) * r, -0.7, sin(a) * r)
		spike.rotation = Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
		var tw := spike.create_tween()
		tw.tween_property(spike, "global_position:y", 0.6, 0.12)
		tw.tween_interval(0.5)
		tw.tween_property(spike, "global_position:y", -0.8, 0.3)
		tw.tween_callback(spike.queue_free)
	var to := target.global_position - _root_pos
	to.y = 0
	if to.length() <= ROOT_RADIUS and target.has_method("take_damage"):
		target.take_damage(damage * 1.2, to.normalized() if to.length() > 0.01 else Vector3.FORWARD)
	_ability_cd = randf_range(4.0, 6.0)
	_state = State.RECOVER
	_timer = 0.6


## Yas Tutan'ın ağıdı: yakındaki ruhlar hızlanır, oyuncunun ayağının dibinde yavaşlatan halka kalır.
func _mourner_wail() -> void:
	FX.ring(get_parent(), global_position, Color(0.7, 0.9, 1.0, 0.7), 10.0, 0.6)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.get("is_spirit") and global_position.distance_to(e.global_position) < 10.0:
			e._haste_t = 5.0
			FX.ring(get_parent(), e.global_position, Color(0.7, 0.95, 1.0, 0.6), 1.2, 0.3, true)
	var zone := Node3D.new()
	zone.set_script(SlowZone)
	zone.target = target
	get_parent().add_child(zone)
	zone.global_position = Vector3(target.global_position.x, 0, target.global_position.z)
	_ability_cd = randf_range(7.0, 9.0)


## Ağlayan Ana: çığlık konisi, sisin içinde kaybolma, yakındakine ağır vuruş.
func _mother_chase(delta: float, dist: float, dir: Vector3) -> Vector3:
	_shot_cd -= delta
	_ability_cd -= delta
	if _ability_cd <= 0.0 and dist < 12.0:
		_ability_cd = randf_range(10.0, 13.0)
		_set_cloak(true)
		_state = State.VANISH
		_timer = 1.3
		return Vector3.ZERO
	if _shot_cd <= 0.0 and dist < CONE_RANGE:
		_cone_dir = dir
		_cone.visible = true
		_begin_windup(Warn.RED)
		return Vector3.ZERO
	if dist <= attack_range:
		_begin_windup(Warn.RED)
		return Vector3.ZERO
	return dir * speed


func _mother_scream() -> void:
	var cone_attack := _cone.visible
	_cone.visible = false
	_cone_mat.albedo_color.a = 0.0
	var to := target.global_position - global_position
	to.y = 0
	if cone_attack:
		# Çığlık: koni içindeki oyuncu ağır hasar alır
		var ang := rad_to_deg(_cone_dir.angle_to(to.normalized())) if to.length() > 0.01 else 0.0
		for k in 3:
			FX.ring(get_parent(), global_position + _cone_dir * (2.5 + k * 2.5), Color(0.75, 0.95, 1.0, 0.7), 1.2 + k * 0.8, 0.35)
		if to.length() <= CONE_RANGE and ang <= CONE_HALF_DEG + 4.0 and target.has_method("take_damage"):
			target.take_damage(damage * 1.3, _cone_dir)
		if target.get("camera") and target.camera.has_method("shake"):
			target.camera.shake(0.3)
		_shot_cd = randf_range(3.5, 5.0)
	elif to.length() <= attack_range + 0.6 and target.has_method("take_damage"):
		target.take_damage(damage, to.normalized())
	_state = State.RECOVER
	_timer = 0.8


func _clear_ground_marks() -> void:
	if is_instance_valid(_root_disc):
		_root_disc.queue_free()
	_root_disc = null
	if _cone:
		_cone.visible = false

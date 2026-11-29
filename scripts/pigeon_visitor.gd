class_name PigeonVisitor
extends Node3D
## Голубь-гость в 3D-комнате (dancing_pigeon.glb):
## прилетает 1–2 раза в день, выбирает уютное место (комод, столик, крыша клетки, стеллаж),
## показывает 4 разных анимации/настроения и радостно танцует за семечку при нажатии!

const PIGEON_PATH := "res://assets/models/dancing_pigeon.glb"
const SEED_PATH := "res://assets/models/sunflower_seed.glb"
const PIGEON_SCALE := 1.42

static var _pigeon_ps: PackedScene
static var _seed_ps: PackedScene

var model_root: Node3D
var anim_player: AnimationPlayer
var seeds_group: Node3D
var anim_mode := 0 # 0 = танец на комоде, 1 = клюёт семечки, 2 = энергичный танец с прыжками, 3 = спокойное воркование
var _t := 0.0
var _happy_t := 0.0
var _auto_hide_t := 0.0
var _swoop_t := 0.0
var _base_pos := Vector3.ZERO
var _base_yaw := 0.0

static func _ensure_loaded() -> void:
	if _pigeon_ps == null and ResourceLoader.exists(PIGEON_PATH):
		_pigeon_ps = load(PIGEON_PATH)
	if _seed_ps == null and ResourceLoader.exists(SEED_PATH):
		_seed_ps = load(SEED_PATH)

func _ready() -> void:
	_ensure_loaded()
	_build_model()
	visible = false

func _build_model() -> void:
	for c in get_children():
		c.queue_free()
	model_root = Node3D.new()
	add_child(model_root)
	anim_player = null

	if _pigeon_ps:
		var inst := _pigeon_ps.instantiate() as Node3D
		inst.scale = Vector3.ONE * PIGEON_SCALE
		# Лапки голубя ровно стоят на поверхности стола/комода/крыши (не парит в воздухе!)
		inst.position = Vector3(0.0, 0.05, 0.0)
		model_root.add_child(inst)
		var stack: Array = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is AnimationPlayer:
				anim_player = n
			elif n is MeshInstance3D:
				n.extra_cull_margin = 8.0
				n.ignore_occlusion_culling = true
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			for ch in n.get_children():
				stack.append(ch)
		if anim_player:
			for lib_name in anim_player.get_animation_library_list():
				var orig := anim_player.get_animation_library(lib_name)
				var dup := orig.duplicate(true) as AnimationLibrary
				anim_player.remove_animation_library(lib_name)
				anim_player.add_animation_library(lib_name, dup)
				for an in dup.get_animation_list():
					var a := dup.get_animation(an)
					if a:
						a.loop_mode = Animation.LOOP_LINEAR
			var list := anim_player.get_animation_list()
			if not list.is_empty():
				anim_player.play(list[0])

	# Горстка 3D-семечек перед голубем (показывается в режиме «клюёт семечки» или после угощения!)
	seeds_group = Node3D.new()
	seeds_group.visible = false
	add_child(seeds_group)
	if _seed_ps:
		var offs := [
			Vector3(0.0, 0.06, 0.85), Vector3(-0.32, 0.06, 0.78),
			Vector3(0.28, 0.06, 0.92), Vector3(-0.14, 0.06, 1.08), Vector3(0.18, 0.06, 0.68),
		]
		for i in offs.size():
			var s := _seed_ps.instantiate() as Node3D
			s.scale = Vector3.ONE * 0.065
			s.position = offs[i]
			s.rotation = Vector3(PI * 0.45, i * 1.15, 0.2)
			seeds_group.add_child(s)

func setup_visit(world_h: float, mode: int) -> void:
	anim_mode = posmod(mode, 4)
	_t = 0.0
	_happy_t = 0.0
	match anim_mode:
		0:
			# Ровно на столешнице дубового комода справа от клетки — танец!
			_base_pos = Vector3(6.72, World.CABINET_TOP_Y, 1.85)
			_base_yaw = -0.35
		1:
			# Ровно на столешнице круглого столика справа (высота верха стола = FLOOR_Y + 3.41) — клюёт 3D-семечки!
			_base_pos = Vector3(11.35, World.FLOOR_Y + 3.41, -1.35)
			_base_yaw = -0.55
		2:
			# На крыше клетки — энергичный танец!
			_base_pos = Vector3(2.9, world_h + 0.02, 0.35)
			_base_yaw = -0.20
		_:
			# Ровно на столешнице дубового комода слева от клетки — спокойное воркование!
			_base_pos = Vector3(-6.72, World.CABINET_TOP_Y, 1.85)
			_base_yaw = 0.42
	position = _base_pos
	rotation = Vector3(0.0, _base_yaw, 0.0)
	scale = Vector3.ONE
	_auto_hide_t = 0.0
	_swoop_t = 0.0
	visible = true
	_apply_mode_anim()

func setup_window_perch(pos: Vector3, yaw := PI * 0.5, scale_mul := 1.45, duration := 18.0) -> void:
	anim_mode = 2
	_t = 0.0
	_happy_t = 0.0
	_auto_hide_t = duration
	_swoop_t = 0.75
	_base_pos = pos
	_base_yaw = yaw
	position = pos + Vector3(-1.4, 2.6, 0.0)
	rotation = Vector3(0.0, yaw, 0.0)
	scale = Vector3.ONE * scale_mul
	visible = true
	_apply_mode_anim()
	if seeds_group:
		seeds_group.visible = false
	if anim_player:
		anim_player.speed_scale = 1.25

func _apply_mode_anim() -> void:
	if seeds_group:
		seeds_group.visible = (anim_mode == 1) or (_happy_t > 0.0)
	if anim_player == null:
		return
	var list := anim_player.get_animation_list()
	if list.is_empty():
		return
	if not anim_player.is_playing():
		anim_player.play(list[0])
	match anim_mode:
		0:
			anim_player.speed_scale = 1.05
		1:
			anim_player.speed_scale = 0.35
		2:
			anim_player.speed_scale = 1.45
		_:
			anim_player.speed_scale = 0.65

func trigger_happy_dance() -> String:
	anim_mode = (anim_mode + 1) % 4
	_happy_t = 4.2
	_apply_mode_anim()
	if anim_player:
		anim_player.speed_scale = 1.65
	if seeds_group:
		seeds_group.visible = true
	var phrases := [
		"Голубь исполнил фирменный танец на радостях! 🐦",
		"Голубь с аппетитом клюёт вкусные семечки! 🌻",
		"Голубь весело подпрыгивает и кружится! 💃",
		"Голубь довольно воркует и машет крылышками! 🎵",
	]
	return phrases[anim_mode]

func focus_pos() -> Vector3:
	return global_position + Vector3(0.0, 1.15, 0.0)

func _process(delta: float) -> void:
	if not visible or model_root == null:
		return
	var dt := minf(delta, 0.05)
	_t += dt
	if _swoop_t > 0.0:
		_swoop_t = maxf(0.0, _swoop_t - dt)
		var u := 1.0 - (_swoop_t / 0.75)
		var e := 1.0 - pow(1.0 - u, 3.0)
		position = (_base_pos + Vector3(-1.4, 2.6, 0.0)).lerp(_base_pos, e)
	if _auto_hide_t > 0.0:
		_auto_hide_t -= dt
		if _auto_hide_t <= 0.0:
			visible = false
			return
	if _happy_t > 0.0:
		_happy_t = maxf(0.0, _happy_t - dt)
		model_root.position.y = absf(sin(_t * 9.0)) * 0.42
		model_root.rotation.y = sin(_t * 6.0) * 0.45 + (_happy_t * 3.0)
		model_root.rotation.x = 0.0
		if _happy_t <= 0.0:
			model_root.rotation = Vector3.ZERO
			model_root.position = Vector3.ZERO
			_apply_mode_anim()
		return

	match anim_mode:
		0: # Танец — лапки стоят на столе!
			model_root.position.y = 0.0
			model_root.rotation.y = sin(_t * 2.4) * 0.32
			model_root.rotation.x = 0.0
		1: # Клюёт семечки
			var peck := maxf(0.0, sin(_t * 6.2))
			model_root.position.y = 0.0
			model_root.rotation.x = peck * 0.46
			model_root.rotation.y = sin(_t * 1.4) * 0.25
		2: # Энергичный танец с редкими лёгкими прыжками
			model_root.position.y = maxf(0.0, sin(_t * 6.0) - 0.55) * 0.35
			model_root.rotation.y = sin(_t * 3.2) * 0.50
			model_root.rotation.x = 0.0
		_: # Спокойное воркование и осмотр комнаты
			model_root.position.y = 0.0
			model_root.rotation.y = sin(_t * 1.2) * 0.48
			model_root.rotation.x = sin(_t * 2.4) * 0.08

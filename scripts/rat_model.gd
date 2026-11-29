class_name RatModel
extends Node3D
## 3D-модель декоративной крысы v2 на базе единого рига rat_rigged.glb из Blender 5.2
## с UV-привязанным шейдером шерсти для всех 21 окрасов, переключаемыми ушками Стандарт/Дамбо
## и 6 плавными скелетными анимациями (включая Eat_Nibble — кормление из лапок).

const RIG_PATH := "res://assets/models/rat_rigged.glb"
const MODEL_SCALE := 1.26

static var _rig_scene: PackedScene
static var _fur_shader: Shader
static var _skin_shader: Shader
static var _fur_bump_tex: Texture2D
static var _fur_rough_tex: Texture2D
static var _blob_mat: StandardMaterial3D

var app: Dictionary = {}
var rig_root: Node3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var meshes := {}
var fur_mat: ShaderMaterial
var skin_mat: ShaderMaterial
var ear_mat: ShaderMaterial
var tail_mat: ShaderMaterial
var nose_mat: ShaderMaterial
var hands: BoneAttachment3D
var hand_anchor: Node3D
var mouth: BoneAttachment3D
var mouth_anchor: Node3D
var head_acc_anchor: Node3D
var held: Node3D
var acc_node: Node3D
var blob: MeshInstance3D

var current_clip := ""
var walk_rate := 0.0
var turn_rate := 0.0
var reduced_motion := false
var shells_on := true
var pose := {"eyes": 1.0, "sniff": 0.35}
var target := {"eyes": 1.0, "sniff": 0.35}

# Живая физика хвоста («как шнурок»): 8 сегментов с инерцией, опорой на пол и ситуативной анимацией!
var _tail_idx: Array[int] = []
var _tail_lens: Array[float] = []
var _tail_pts: Array[Vector3] = []
var _tail_inited := false
var _tail_override := 1.0
var _tail_t := 0.0
var _tail_flick_cd := 2.4
var _tail_flick_t := 0.0
var _tail_flick_dir := 1.0
var _tail_rest_side := 1.0
var _prev_root_pos := Vector3.ZERO
var _happy_wiggle_t := 0.0
var is_climbing := false

static func _init_static() -> void:
	if _rig_scene:
		return
	if ResourceLoader.exists(RIG_PATH):
		_rig_scene = load(RIG_PATH)
	_fur_shader = load("res://shaders/fur_v2.gdshader")
	_skin_shader = load("res://shaders/skin.gdshader")
	if ResourceLoader.exists("res://assets/textures/fur_bump.png"):
		_fur_bump_tex = load("res://assets/textures/fur_bump.png")
	if ResourceLoader.exists("res://assets/textures/fur_roughness.png"):
		_fur_rough_tex = load("res://assets/textures/fur_roughness.png")

	_blob_mat = StandardMaterial3D.new()
	_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new()
	g.set_color(0, Color(0.11, 0.07, 0.05, 0.34))
	g.set_color(1, Color(0.11, 0.07, 0.05, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	_blob_mat.albedo_texture = gt

func build(appearance: Dictionary) -> void:
	_init_static()
	app = appearance.duplicate()
	var prev_clip := current_clip
	current_clip = ""
	for c in get_children():
		remove_child(c)
		c.queue_free()
	meshes.clear()
	skeleton = null
	anim_player = null
	hands = null
	hand_anchor = null
	mouth = null
	mouth_anchor = null
	held = null

	# Мягкая контактная тень под крыской
	blob = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.45, 2.35)
	q.orientation = PlaneMesh.FACE_Y
	blob.mesh = q
	blob.material_override = _blob_mat
	blob.position = Vector3(0, 0.012, -0.04)
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blob)

	if _rig_scene:
		rig_root = _rig_scene.instantiate()
		rig_root.scale = Vector3.ONE * MODEL_SCALE
		add_child(rig_root)
		_collect_nodes(rig_root)

	if skeleton:
		hands = BoneAttachment3D.new()
		hands.bone_name = "front_paw_L"
		skeleton.add_child(hands)
		hand_anchor = Node3D.new()
		hand_anchor.position = Vector3(0.085, 0.035, -0.055)
		hands.add_child(hand_anchor)

		mouth = BoneAttachment3D.new()
		mouth.bone_name = "head"
		skeleton.add_child(mouth)
		mouth_anchor = Node3D.new()
		mouth_anchor.position = Vector3(0.0, 0.42, -0.06)
		mouth.add_child(mouth_anchor)
		head_acc_anchor = Node3D.new()
		mouth.add_child(head_acc_anchor)

	_setup_animations()
	_setup_tail_chain()
	_apply_appearance()
	_build_accessory()

	var start_clip := prev_clip if prev_clip != "" else "Idle_Sniff"
	play_clip(start_clip, 1.0, true)

func _setup_tail_chain() -> void:
	_tail_idx.clear()
	_tail_lens.clear()
	_tail_pts.clear()
	_tail_inited = false
	_tail_rest_side = -1.0 if (randi() % 2 == 0) else 1.0
	_tail_flick_cd = randf_range(2.2, 4.5)
	if skeleton == null:
		return
	for i in range(1, 9):
		var bi := skeleton.find_bone("tail_%02d" % i)
		if bi >= 0:
			_tail_idx.append(bi)
	if _tail_idx.size() < 2:
		return
	for i in _tail_idx.size():
		var seg_len := 0.23
		if i + 1 < _tail_idx.size():
			seg_len = maxf(0.14, skeleton.get_bone_rest(_tail_idx[i + 1]).origin.length())
		_tail_lens.append(seg_len * MODEL_SCALE)
	_tail_pts.resize(_tail_idx.size() + 1)

func trigger_tail_wiggle(dur := 1.8) -> void:
	_happy_wiggle_t = maxf(_happy_wiggle_t, dur)

func _collect_nodes(n: Node) -> void:
	if n is Skeleton3D:
		skeleton = n
		skeleton.show_rest_only = false
	elif n is AnimationPlayer:
		anim_player = n
	elif n is MeshInstance3D:
		# Расширяем границу отсечения, чтобы скиннинг-меш крысы НИКОГДА не пропадал при приближении/стойке на Android GLES3!
		n.extra_cull_margin = 8.0
		n.ignore_occlusion_culling = true
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		meshes[n.name] = n
	for c in n.get_children():
		_collect_nodes(c)

func _setup_animations() -> void:
	if anim_player == null:
		return
	# Дублируем библиотеку анимаций, чтобы каждая крыска имела независимое состояние зацикливания
	for lib_name in anim_player.get_animation_library_list():
		var orig := anim_player.get_animation_library(lib_name)
		var dup := orig.duplicate(true) as AnimationLibrary
		anim_player.remove_animation_library(lib_name)
		anim_player.add_animation_library(lib_name, dup)
		for anim_name in dup.get_animation_list():
			var anim := dup.get_animation(anim_name)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR

func _resolve_clip_name(name_or_short: String) -> String:
	if anim_player == null:
		return ""
	var list := anim_player.get_animation_list()
	if name_or_short in list:
		return name_or_short
	for full in list:
		if full.ends_with(name_or_short) or full.to_lower() == name_or_short.to_lower():
			return full
	return list[0] if not list.is_empty() else ""

func play_clip(clip_name: String, speed := 1.0, immediate := false) -> void:
	if anim_player == null:
		return
	var target_name := _resolve_clip_name(clip_name)
	if target_name == "":
		return
	var eff_speed := (speed * 0.45) if reduced_motion else speed
	if current_clip != target_name or not anim_player.is_playing():
		current_clip = target_name
		anim_player.play(target_name, 0.0 if immediate else 0.22, eff_speed)
	else:
		anim_player.speed_scale = eff_speed

func _apply_appearance() -> void:
	var base_c: Color = Data.COLORS.get(app.get("base", "white"), Data.WHITE)
	var mark_c: Color = Data.COLORS.get(app.get("mark", "gray"), Color.GRAY)
	var pat := int(app.get("pattern", 2))
	var dark: bool = (base_c.v < 0.38 and pat in [0, 1, 5]) or pat == 9
	var skin := Color(0.95, 0.72, 0.70)
	if dark:
		skin = Color(0.72, 0.56, 0.56) if pat != 9 else Color(0.60, 0.45, 0.43)
	elif pat == 10:
		skin = Color(0.84, 0.68, 0.65)

	fur_mat = ShaderMaterial.new()
	fur_mat.shader = _fur_shader
	fur_mat.set_shader_parameter("pattern", pat)
	fur_mat.set_shader_parameter("base_col", base_c)
	fur_mat.set_shader_parameter("mark_col", mark_c)
	fur_mat.set_shader_parameter("white_col", Data.WHITE)
	fur_mat.set_shader_parameter("rex", 1.0 if bool(app.get("rex", false)) else 0.0)
	fur_mat.set_shader_parameter("ticking", float(app.get("ticking", 0.0)))
	fur_mat.set_shader_parameter("silver", float(app.get("silver", 0.0)))
	fur_mat.set_shader_parameter("seed", float(app.get("seed", 0.3)))
	if _fur_bump_tex:
		fur_mat.set_shader_parameter("fur_bump_tex", _fur_bump_tex)
	if _fur_rough_tex:
		fur_mat.set_shader_parameter("fur_rough_tex", _fur_rough_tex)

	skin_mat = ShaderMaterial.new()
	skin_mat.shader = _skin_shader
	skin_mat.set_shader_parameter("skin_col", skin)

	ear_mat = ShaderMaterial.new()
	ear_mat.shader = _skin_shader
	ear_mat.set_shader_parameter("skin_col", skin.lerp(Color(0.98, 0.66, 0.68), 0.35) if not dark else skin.lightened(0.08))

	tail_mat = ShaderMaterial.new()
	tail_mat.shader = _skin_shader
	tail_mat.set_shader_parameter("skin_col", skin.lerp(Color(0.86, 0.71, 0.69), 0.22) if pat != 9 else skin.darkened(0.12))
	tail_mat.set_shader_parameter("rings", 1.0)

	nose_mat = ShaderMaterial.new()
	nose_mat.shader = _skin_shader
	nose_mat.set_shader_parameter("skin_col", Color(0.96, 0.62, 0.66) if not dark else Color(0.68, 0.48, 0.50))

	# Цвет век подстраивается под окрас головы
	var lid_col := base_c
	if pat in [3, 4, 6, 8]:
		lid_col = mark_c
	elif pat in [2, 7, 10]:
		lid_col = Data.WHITE
	elif pat == 9:
		lid_col = base_c.lerp(mark_c, 0.35)
	var eyelid_mat := StandardMaterial3D.new()
	eyelid_mat.albedo_color = lid_col
	eyelid_mat.roughness = 0.88

	var eye_key: String = app.get("eye", "black")
	var eye_col: Color = Data.EYES.get(eye_key, Data.EYES.black).color
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = eye_col
	eye_mat.roughness = 0.14
	eye_mat.metallic_specular = 0.55
	eye_mat.clearcoat_enabled = true
	eye_mat.clearcoat = 0.35
	eye_mat.clearcoat_roughness = 0.12
	if eye_key in ["ruby", "red"]:
		eye_mat.emission_enabled = true
		eye_mat.emission = eye_col
		eye_mat.emission_energy_multiplier = 0.28 if eye_key == "red" else 0.12

	var whisk_mat := StandardMaterial3D.new()
	whisk_mat.albedo_color = Color(0.93, 0.90, 0.86) if not dark else Color(0.45, 0.43, 0.42)
	whisk_mat.roughness = 0.42

	var dumbo: bool = app.get("ears", "normal") == "dumbo"

	for mname in meshes:
		var mi: MeshInstance3D = meshes[mname]
		if mname.begins_with("RatBody"):
			mi.material_override = fur_mat
		elif mname.begins_with("RatPaws"):
			mi.material_override = skin_mat
		elif mname.begins_with("RatTail"):
			mi.material_override = tail_mat
		elif mname.begins_with("RatNose"):
			mi.material_override = nose_mat
		elif mname.begins_with("RatWhiskers"):
			mi.material_override = whisk_mat
		elif mname.begins_with("RatEye_"):
			mi.material_override = eye_mat
		elif mname.begins_with("RatEyelid_"):
			mi.material_override = eyelid_mat
		elif mname.begins_with("RatEarStd"):
			mi.material_override = ear_mat
			mi.visible = not dumbo
		elif mname.begins_with("RatEarDumbo"):
			mi.material_override = ear_mat
			mi.visible = dumbo

func set_shells(on: bool) -> void:
	shells_on = on

func set_highlight(v: float) -> void:
	if fur_mat:
		fur_mat.set_shader_parameter("highlight", v)

func set_dirt(v: float) -> void:
	if fur_mat:
		fur_mat.set_shader_parameter("dirt", v)

func set_blob(v: bool) -> void:
	if blob:
		blob.visible = v

func set_turn_rate(rate: float) -> void:
	turn_rate = clampf(rate, -4.5, 4.5)

## Предмет в лапках (еда) или во рту (бумага, мячик)
func hold(kind: String, in_mouth := false) -> void:
	drop_held()
	if kind == "":
		return
	held = Node3D.new()
	var custom_glb: Node3D = null
	if kind == "veg":
		custom_glb = Items3D._load_glb("res://assets/models/veg_carrot.glb")
		if custom_glb:
			custom_glb.scale = Vector3.ONE * 0.48
			custom_glb.rotation = Vector3(0.2, 0.8, 0.4)
	elif kind == "seeds":
		custom_glb = Items3D._load_glb("res://assets/models/sunflower_seed.glb")
		if custom_glb:
			custom_glb.scale = Vector3.ONE * 0.042
			custom_glb.rotation = Vector3(0.5, 0.4, 0.3)
	if custom_glb:
		held.add_child(custom_glb)
	else:
		var m := MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.72
		match kind:
			"pellets":
				var b := BoxMesh.new(); b.size = Vector3(0.085, 0.06, 0.095); m.mesh = b; mat.albedo_color = Color(0.56, 0.39, 0.24)
			"veg":
				var c := CylinderMesh.new(); c.top_radius = 0.032; c.bottom_radius = 0.048; c.height = 0.14; m.mesh = c; m.rotation.z = 1.2; mat.albedo_color = Color(0.95, 0.52, 0.16)
			"fruit":
				var s := SphereMesh.new(); s.radius = 0.055; s.height = 0.11; m.mesh = s; mat.albedo_color = Color(0.32, 0.36, 0.78)
			"treat":
				var s2 := SphereMesh.new(); s2.radius = 0.048; s2.height = 0.096; m.mesh = s2; mat.albedo_color = Color(0.96, 0.62, 0.22)
			"paper":
				var b2 := BoxMesh.new(); b2.size = Vector3(0.42, 0.028, 0.14); m.mesh = b2; mat.albedo_color = Color(0.98, 0.96, 0.91); m.rotation = Vector3(0.15, 0.35, 0.25)
			"stick":
				var cs := CylinderMesh.new(); cs.top_radius = 0.028; cs.bottom_radius = 0.032; cs.height = 0.34; m.mesh = cs; mat.albedo_color = Color(0.52, 0.36, 0.21); m.rotation = Vector3(0.1, 0.15, PI * 0.5)
			"ball":
				var s3 := SphereMesh.new(); s3.radius = 0.10; s3.height = 0.20; m.mesh = s3; mat.albedo_color = Color(0.89, 0.78, 0.60)
			_:
				var b3 := BoxMesh.new(); b3.size = Vector3(0.065, 0.065, 0.065); m.mesh = b3; mat.albedo_color = Color(0.6, 0.45, 0.3)
		m.material_override = mat
		held.add_child(m)
	var parent_node: Node3D = mouth_anchor if (in_mouth and mouth_anchor) else (hand_anchor if hand_anchor else self)
	parent_node.add_child(held)

func drop_held() -> void:
	if held and is_instance_valid(held):
		held.queue_free()
	held = null

## 3D-аксессуары, привязанные напрямую к кости головы крыски (движутся и кивают вместе с ней!)
func _build_accessory() -> void:
	if acc_node and is_instance_valid(acc_node):
		acc_node.queue_free()
	acc_node = null
	if head_acc_anchor == null:
		return
	var acc_id: String = str(app.get("accessory", ""))
	if acc_id == "" or not Data.ACCESSORIES.has(acc_id):
		return
	acc_node = Node3D.new()
	acc_node.name = "Accessory_" + acc_id
	# В локальных осях кости head: +Y идёт к носу, +Z вверх к макушке, ±X влево/вправо!
	# Поворачиваем локальную систему так, чтобы внутри acc_node ось +Y смотрела вверх из макушки!
	acc_node.position = Vector3(0.0, 0.07, 0.145)
	acc_node.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	head_acc_anchor.add_child(acc_node)

	match acc_id:
		"crown":
			var gold := Items3D.mat(Color(0.96, 0.78, 0.24), 0.22, "metal")
			var ruby := Items3D.mat(Color(0.90, 0.24, 0.32), 0.28)
			var band := Items3D.cyl(acc_node, 0.095, 0.088, 0.065, gold, Vector3(0, 0.032, 0), Vector3.ZERO, 16)
			band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in 5:
				var ang := i * TAU / 5.0
				var spk := Items3D.cyl(acc_node, 0.008, 0.030, 0.075, gold, Vector3(cos(ang) * 0.082, 0.088, sin(ang) * 0.082), Vector3.ZERO, 6)
				spk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				Items3D.sph(acc_node, Vector3.ONE * 0.018, ruby if i == 0 else gold, Vector3(cos(ang) * 0.084, 0.128, sin(ang) * 0.084))
		"bow":
			var pink := Items3D.mat(Color(0.95, 0.42, 0.56), 0.78, "fabric")
			var pink_d := Items3D.mat(Color(0.84, 0.30, 0.44), 0.80, "fabric")
			Items3D.sph(acc_node, Vector3(0.036, 0.034, 0.032), pink_d, Vector3(0, 0.025, 0))
			var lwing := Items3D.sph(acc_node, Vector3(0.085, 0.048, 0.032), pink, Vector3(-0.075, 0.038, 0))
			lwing.rotation = Vector3(0.0, 0.15, 0.28)
			var rwing := Items3D.sph(acc_node, Vector3(0.085, 0.048, 0.032), pink, Vector3(0.075, 0.038, 0))
			rwing.rotation = Vector3(0.0, -0.15, -0.28)
		"sprout":
			var stem_m := Items3D.mat(Color(0.28, 0.62, 0.30), 0.75)
			var leaf_m := Items3D.mat(Color(0.38, 0.78, 0.38), 0.70)
			Items3D.cyl(acc_node, 0.014, 0.018, 0.13, stem_m, Vector3(0, 0.065, 0), Vector3.ZERO, 8)
			var l1 := Items3D.sph(acc_node, Vector3(0.072, 0.020, 0.038), leaf_m, Vector3(-0.055, 0.13, 0))
			l1.rotation = Vector3(0.0, 0.0, 0.45)
			var l2 := Items3D.sph(acc_node, Vector3(0.072, 0.020, 0.038), leaf_m, Vector3(0.055, 0.13, 0))
			l2.rotation = Vector3(0.0, 0.0, -0.45)
		"party_hat":
			var blue := Items3D.mat(Color(0.42, 0.58, 0.90), 0.65)
			var gold2 := Items3D.mat(Color(0.98, 0.80, 0.28), 0.55)
			Items3D.cyl(acc_node, 0.008, 0.095, 0.20, blue, Vector3(0, 0.10, 0), Vector3.ZERO, 16)
			Items3D.torus(acc_node, 0.082, 0.102, gold2, Vector3(0, 0.01, 0), Vector3.ZERO)
			Items3D.sph(acc_node, Vector3.ONE * 0.036, gold2, Vector3(0, 0.205, 0))
		"bandana":
			acc_node.position = Vector3(0.0, -0.05, -0.02)
			var red := Items3D.mat(Color(0.86, 0.30, 0.26), 0.88, "fabric")
			var trim := Items3D.mat(Color(0.98, 0.94, 0.86), 0.88, "fabric")
			Items3D.torus(acc_node, 0.135, 0.175, red, Vector3(0, 0.0, 0), Vector3(PI * 0.5, 0, 0))
			var knot := Items3D.sph(acc_node, Vector3(0.068, 0.052, 0.034), red, Vector3(0, -0.02, -0.175))
			knot.rotation = Vector3(0.35, 0, 0)
			Items3D.sph(acc_node, Vector3(0.024, 0.024, 0.024), trim, Vector3(0, -0.03, -0.19))

func set_anim_targets(d: Dictionary) -> void:
	if float(d.get("curl", 0.0)) > 0.55 or float(d.get("relax", 0.0)) > 0.75:
		play_clip("Sleep_Curl", 1.0)
	elif float(d.get("walk", 0.0)) > 0.25:
		play_clip("Walk_Scurry", clampf(walk_rate / 7.5, 0.75, 1.85) if walk_rate > 0.1 else 1.0)
	elif float(d.get("groom", 0.0)) > 0.45:
		play_clip("Groom_Face", 1.0)
	elif float(d.get("chew", 0.0)) > 0.45:
		play_clip("Eat_Nibble", 1.0)
	elif float(d.get("rear", 0.0)) > 0.45 or float(d.get("box", 0.0)) > 0.45:
		play_clip("Rear_Beg", 1.0)
	else:
		play_clip("Idle_Sniff", 1.0)

func set_activity_anim(act: String, speed := 1.0) -> void:
	match act:
		"eat", "hand_treat", "dig", "gnaw", "play_toy":
			play_clip("Eat_Nibble", speed)
		"walk", "wheel", "tunnel_run", "spin", "fetch", "bridge", "come":
			play_clip("Walk_Scurry", speed)
		"drink":
			play_clip("Drink_Bottle", speed)
		"stand", "wrestle", "target", "button":
			play_clip("Rear_Beg", speed)
		"groom_face", "groom_body", "groom_other":
			play_clip("Groom_Face", speed)
		"sleep_curl", "sleep", "sleep_hammock":
			play_clip("Sleep_Curl", 0.85)
		"sleep_loaf", "relax", "groomed":
			play_clip("Sleep_Loaf", 0.85 if act == "sleep_loaf" else 1.0)
		_:
			play_clip("Idle_Sniff", speed)

func _process(delta: float) -> void:
	_update_tail(delta)

func _update_tail(delta: float) -> void:
	if skeleton == null or _tail_idx.size() < 8 or not is_inside_tree():
		return
	var dt := minf(delta, 0.05)
	if dt <= 0.0:
		return
	_tail_t += dt

	# Если крыска спит клубочком — плавно отдаём хвост в уютную позу анимации сна!
	var want_ov := 0.0 if current_clip == "Sleep_Curl" else 1.0
	_tail_override = move_toward(_tail_override, want_ov, dt * 3.5)
	if _tail_override <= 0.01:
		for bi in _tail_idx:
			skeleton.set_bone_global_pose_override(bi, Transform3D.IDENTITY, 0.0, false)
		_tail_inited = false
		return

	var root_local: Vector3 = skeleton.get_bone_global_pose_no_override(_tail_idx[0]).origin
	var root_world: Vector3 = skeleton.to_global(root_local)
	var back_dir := global_basis.z
	back_dir.y = 0.0
	back_dir = back_dir.normalized() if back_dir.length_squared() > 0.0001 else Vector3.BACK
	var right_dir := global_basis.x
	right_dir.y = 0.0
	right_dir = right_dir.normalized() if right_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var floor_y := global_position.y + 0.042
	var scale_world := global_transform.basis.get_scale().length() / sqrt(3.0)

	# Первичная укладка хвоста («мягкий шнурок» свободно лежит сзади на полу, а не загнут жёстким крюком!)
	if not _tail_inited or root_world.distance_to(_tail_pts[0]) > 2.2 * scale_world:
		_tail_pts[0] = root_world
		var cur := root_world
		var curve_sign := _tail_rest_side
		for i in _tail_idx.size():
			var u := float(i + 1) / float(_tail_idx.size())
			var d := (back_dir + right_dir * (curve_sign * sin(u * PI * 0.85) * 0.34)).normalized()
			cur = cur + d * (_tail_lens[i] * scale_world)
			cur.y = lerpf(root_world.y, floor_y, clampf(u * 1.6, 0.0, 1.0))
			_tail_pts[i + 1] = cur
		_prev_root_pos = root_world
		_tail_inited = true

	var move_v := (root_world - _prev_root_pos) / maxf(dt, 0.001)
	var horiz_spd := Vector2(move_v.x, move_v.z).length()
	_prev_root_pos = root_world
	_tail_pts[0] = root_world

	var is_walking := current_clip == "Walk_Scurry" or horiz_spd > 0.22
	var is_rearing := current_clip in ["Rear_Beg", "Drink_Bottle"]
	var is_loaf := current_clip == "Sleep_Loaf"

	# Редкие живые движения кончика хвоста в покое (как у настоящей крыски!)
	if _happy_wiggle_t > 0.0:
		_happy_wiggle_t = maxf(0.0, _happy_wiggle_t - dt)
	if not is_walking and not is_loaf:
		_tail_flick_cd -= dt
		if _tail_flick_cd <= 0.0:
			_tail_flick_cd = randf_range(3.5, 6.8)
			_tail_flick_t = 1.15
			_tail_flick_dir = -_tail_flick_dir
	if _tail_flick_t > 0.0:
		_tail_flick_t = maxf(0.0, _tail_flick_t - dt)

	# 1. Мягкие физические силы для каждого узла хвоста
	for k in range(1, _tail_pts.size()):
		var u := float(k) / float(_tail_idx.size())
		var p: Vector3 = _tail_pts[k]

		if is_climbing:
			# Когда крыска карабкается вертикально по прутьям — хвост естественно СВИСАЕТ ВНИЗ под гравитацией (не вбок!)
			var hang_t := root_world + Vector3(0.0, -u * 1.85 * scale_world, 0.0) + right_dir * (sin(_tail_t * 5.0 - k * 0.55) * 0.14 * u)
			p = p.lerp(hang_t, 1.0 - exp(-9.5 * dt))
			_tail_pts[k] = p
			continue

		# Гравитация: мягко укладывает хвост-шнурок на пол/поверхность
		var rest_h := floor_y + (0.015 if is_walking else 0.0)
		if k == 1:
			rest_h = lerpf(root_world.y, floor_y, 0.55)
		p.y = lerpf(p.y, rest_h, 1.0 - exp(-9.0 * dt))

		if is_walking:
			# Хвост тянется шлейфом (инерция в мировых координатах!), лишь чуть покачиваясь от шага
			var sway := sin(_tail_t * 8.0 - k * 0.55) * 0.06 * u
			p += right_dir * (sway * dt)
			if k == 1:
				p += back_dir * (0.25 * dt)
		elif is_rearing:
			# В стойке «Столбик» крыса опирается хвостом назад на пол как третьей лапой!
			var target_pt := root_world + back_dir * (u * 1.55 * scale_world) + right_dir * (_tail_rest_side * pow(u, 2.0) * 0.35 * scale_world)
			target_pt.y = floor_y if k >= 2 else lerpf(root_world.y, floor_y, 0.5)
			p = p.lerp(target_pt, 1.0 - exp(-4.8 * dt))
		elif is_loaf:
			# В позе «булочки» хвост уютно поджат вдоль бока на полу
			var ang := u * 1.85 * _tail_rest_side
			var target_pt := root_world + (back_dir * cos(ang) + right_dir * sin(ang)) * (u * 1.25 * scale_world)
			target_pt.y = floor_y
			p = p.lerp(target_pt, 1.0 - exp(-2.8 * dt))
		else:
			# В покое/еде/умывании хвост расслабленно лежит шнурком там, куда лёг при остановке!
			# Только у основания чуть выравниваем выход из таза, а кончик изредка мягко шевелится
			if k == 1:
				var root_out := root_world + back_dir * (_tail_lens[0] * scale_world)
				root_out.y = lerpf(root_world.y, floor_y, 0.55)
				p = p.lerp(root_out, 1.0 - exp(-2.2 * dt))
			if _happy_wiggle_t > 0.0 and k >= 3:
				var w_amp := sin(_tail_t * 11.0 - k * 0.6) * 0.35 * u
				p += right_dir * (w_amp * dt)
			elif _tail_flick_t > 0.0 and k >= 4:
				var env := sin((_tail_flick_t / 1.15) * PI)
				var flick := sin(_tail_t * 6.5 - k * 0.45) * 0.22 * env * _tail_flick_dir * u
				p += right_dir * (flick * dt)

		# Не даём хвосту заходить внутрь тела крысы
		var torso_c := global_position - back_dir * (0.12 * scale_world)
		var to_t := Vector2(p.x - torso_c.x, p.z - torso_c.z)
		var min_r := 0.44 * scale_world
		if k >= 2 and to_t.length() < min_r:
			var push_dir := to_t.normalized() if to_t.length_squared() > 0.0001 else Vector2(back_dir.x, back_dir.z)
			p.x = torso_c.x + push_dir.x * min_r
			p.z = torso_c.z + push_dir.y * min_r

		_tail_pts[k] = p

	# 2. Итерации ограничений длины «шнурка» + защита от заломов + контакт с полом
	for _iter in 3:
		_tail_pts[0] = root_world
		for k in range(1, _tail_pts.size()):
			var seg_l := _tail_lens[k - 1] * scale_world
			var diff: Vector3 = _tail_pts[k] - _tail_pts[k - 1]
			var dlen := diff.length()
			var fall_dir := Vector3(0.0, -1.0, 0.0) if is_climbing else back_dir
			var dir := (diff / dlen) if dlen > 0.0001 else fall_dir
			# Мягкое ограничение максимального угла изгиба (при лазании — плавно свисает ВНИЗ!)
			var prev_dir := fall_dir if k == 1 else (_tail_pts[k - 1] - _tail_pts[k - 2]).normalized()
			if dir.dot(prev_dir) < 0.62:
				dir = prev_dir.slerp(dir, 0.55).normalized()
			var np: Vector3 = _tail_pts[k - 1] + dir * seg_l
			if not is_climbing and np.y < floor_y:
				np.y = floor_y
			elif is_climbing and np.y < 0.04:
				np.y = 0.04
			_tail_pts[k] = np

	# 3. Переводим мировые точки шнурка в кости Skeleton3D без скручивания (parallel transport!)
	var lp: Array[Vector3] = []
	lp.resize(_tail_pts.size())
	for k in _tail_pts.size():
		lp[k] = skeleton.to_local(_tail_pts[k])

	var prev_up := Vector3.UP
	for i in _tail_idx.size():
		var seg := lp[i + 1] - lp[i]
		if seg.length_squared() < 0.00001:
			continue
		var y_ax := seg.normalized()
		var z_ax := prev_up - y_ax * prev_up.dot(y_ax)
		if z_ax.length_squared() < 0.0001:
			var alt := Vector3.RIGHT if absf(y_ax.y) > 0.9 else Vector3.UP
			z_ax = (alt - y_ax * alt.dot(y_ax)).normalized()
		else:
			z_ax = z_ax.normalized()
		var x_ax := y_ax.cross(z_ax).normalized()
		z_ax = x_ax.cross(y_ax).normalized()
		prev_up = z_ax
		var b := Basis(x_ax, y_ax, z_ax)
		skeleton.set_bone_global_pose_override(_tail_idx[i], Transform3D(b, lp[i]), _tail_override, true)

class_name Rat
extends Node3D
## Новая логика ИИ крыски: Utility-AI с естественными циклами бодрствования и сна,
## плавной инерцией поворотов, 15+ живыми действиями, социальными связями и тёплым откликом на игрока.

signal said(rat: Rat, text: String)

const CAPACITY := {"hide": 3, "cozy": 3, "platform": 2, "tunnel": 2}

var data: Dictionary
var world: World
var model: RatModel
var label: Label3D
var zzz: Label3D
var heart_lbl: Label3D
var _heart_t := 0.0
var pers: Dictionary

# Навигация и плавное движение
var path: Array = []
var cur_node := ""
var seg_from := Vector3.ZERO
var seg_to := Vector3.ZERO
var seg_t := 0.0
var seg_len := 1.0
var seg_type := "walk"
var moving := false
var goal: Dictionary = {}
var cur_speed := 0.0

# Состояние Utility AI
var activity := "idle"
var act_t := 0.0
var act_dur := 2.4
var act_data: Dictionary = {}
var spot := ""
var offset := Vector3.ZERO
var yaw := 0.0
var _prev_yaw := 0.0
var pitch := 0.0
var controlled := ""      # "", hand, training, held, show, play
var selected := false
var think_cd := 0.0
var _name_t := 0.0
var _partner: Rat = null
var _sleep_wave := 0.0
var _said_recent := {}
var _play_target := Vector3.ZERO
var _has_play_target := false

func setup(d: Dictionary, w: World) -> void:
	data = d
	world = w
	pers = Data.PERSONALITIES.get(d.personality, Data.PERSONALITIES.curious)
	add_to_group("rats")

	model = RatModel.new()
	add_child(model)
	rebuild_model()

	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 58
	label.outline_size = 13
	label.outline_modulate = Color(0.24, 0.17, 0.12, 0.92)
	label.modulate = Color(1.0, 0.97, 0.91)
	label.position = Vector3(0, 1.8, 0)
	label.no_depth_test = true
	label.visible = false
	var lbl_font: Font = load("res://assets/fonts/Montserrat-Bold.ttf")
	if lbl_font == null:
		lbl_font = load("res://assets/fonts/Montserrat.ttf")
	label.font = lbl_font
	add_child(label)

	zzz = Label3D.new()
	zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	zzz.font_size = 46
	zzz.text = "z z"
	zzz.modulate = Color(0.58, 0.66, 0.88, 0.85)
	zzz.position = Vector3(0.32, 1.32, 0)
	zzz.visible = false
	zzz.font = lbl_font
	add_child(zzz)

	heart_lbl = Label3D.new()
	heart_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	heart_lbl.font_size = 54
	heart_lbl.text = "♥"
	heart_lbl.modulate = Color(0.96, 0.44, 0.52, 0.95)
	heart_lbl.outline_size = 8
	heart_lbl.outline_modulate = Color(1.0, 0.95, 0.92, 0.9)
	heart_lbl.position = Vector3(0.0, 1.55, 0.0)
	heart_lbl.no_depth_test = true
	heart_lbl.visible = false
	heart_lbl.font = lbl_font
	add_child(heart_lbl)

	offset = Vector3(Game.rng.randf_range(-0.22, 0.22), 0.0, Game.rng.randf_range(-0.20, 0.20))
	var ar: String = d.get("loc", "cage")
	if ar == "pen" and not bool(Game.state.playpen):
		d.loc = "cage"
		ar = "cage"
	cur_node = world.random_node(ar)
	if cur_node != "" and world.nodes.has(cur_node):
		position = _clamp_cage_pos(world.nodes[cur_node] + offset)
	yaw = Game.rng.randf() * TAU
	_prev_yaw = yaw
	_sleep_wave = Game.rng.randf() * TAU
	think_cd = Game.rng.randf_range(0.4, 1.8)

func _clamp_cage_pos(p: Vector3) -> Vector3:
	if area() == "cage":
		p.x = clampf(p.x, -World.HALF_X + 0.72, World.HALF_X - 0.72)
		p.z = clampf(p.z, -World.HALF_Z + 0.72, World.HALF_Z - 0.72)
	return p

func rebuild_model() -> void:
	var app: Dictionary = data.app.duplicate()
	app["seed"] = float(int(data.id) % 7) * 0.37
	model.reduced_motion = bool(Game.setting("reduced_motion"))
	model.shells_on = int(Game.setting("quality")) >= 1
	model.build(app)
	var a := float(data.age)
	var s := clampf(0.48 + a / 12.0 * 0.52, 0.48, 1.02) * (1.06 if data.sex == "m" else 1.0)
	model.scale = Vector3.ONE * s
	if label:
		label.position = Vector3(0, 1.65 * s + 0.35, 0)

func display_name() -> String:
	return str(data.get("name", "Крыска"))

func area() -> String:
	return str(data.get("loc", "cage"))

func energy() -> float:
	return float(data.get("energy", 75.0))

func is_sleeping() -> bool:
	return activity in ["sleep", "sleep_hammock"]

func is_busy_social() -> bool:
	return activity in ["groom_other", "groomed", "wrestle", "nose", "sleep", "sleep_hammock"] or controlled != ""

# =====================================================================
#  Главный цикл обновления ИИ
# =====================================================================
func _process(delta: float) -> void:
	if data.is_empty() or not bool(data.get("alive", true)):
		return
	var dt := minf(delta, 0.05)
	_sleep_wave += dt * 0.025

	# Всплывающее имя над питомцем
	if _name_t > 0.0:
		_name_t -= dt
		label.visible = true
		label.text = display_name()
		label.modulate.a = clampf(_name_t * 1.2, 0.0, 1.0)
	else:
		label.visible = selected
		label.text = display_name()
		label.modulate.a = 1.0

	zzz.visible = is_sleeping()
	if zzz.visible:
		zzz.position.y = 1.32 + sin(Time.get_ticks_msec() / 550.0) * 0.12

	if _heart_t > 0.0 and heart_lbl:
		_heart_t = maxf(0.0, _heart_t - dt)
		heart_lbl.visible = _heart_t > 0.0
		var u := 1.0 - (_heart_t / 1.9)
		heart_lbl.position.y = 1.45 + u * 0.65
		heart_lbl.modulate.a = clampf(sin(u * PI) * 1.4, 0.0, 1.0)
	elif heart_lbl:
		heart_lbl.visible = false

	# Естественный цикл энергии (бодрствование ↔ спокойный сон)
	var e := energy()
	if is_sleeping():
		e += dt * 2.1
	elif activity in ["rest", "lounge", "groom_face", "groom_body", "groomed", "relax"]:
		e += dt * 0.45
	else:
		var act_drain := 0.24 + 0.22 * float(pers.activity)
		if Game.stage_name(float(data.age)) == "Пожилая крыска":
			act_drain *= 1.35
		e -= dt * act_drain
	data.energy = clampf(e, 0.0, 100.0)

	# Интерактивная игра с пёрышком / пальцем
	if controlled == "play" and _has_play_target:
		_process_play_chase(dt)
	elif moving:
		_move(dt)
	else:
		act_t += dt
		_act_process(dt)
		if act_t >= act_dur and controlled == "":
			_finish_activity()
			think_cd -= dt
			if think_cd <= 0.0:
				_choose_utility_action()

	_separate_from_peers(dt)
	# Жёсткий инвариант физики: крыска НИКОГДА не может стоять/сидеть в воздухе без опоры!
	if not moving and controlled == "" and spot == "" and not world.is_supported_pos(global_position, area()):
		var safe_node := world.nearest_node(Vector3(global_position.x, 0.0, global_position.z), area())
		if safe_node != "" and go_to(safe_node, {"type": "explore"}):
			pass
		else:
			global_position.y = 0.0
			pitch = 0.0
	if model:
		model.is_climbing = (moving and seg_type == "climb") or absf(pitch) > 0.65
	_orient(dt)

func show_heart(dur := 1.9, symbol := "♥") -> void:
	_heart_t = maxf(_heart_t, dur)
	if heart_lbl:
		heart_lbl.text = symbol

## Всплывающие сердечки и радостные смайлики при поглаживании пальцем!
func spawn_pet_emoji(sym_override := "") -> void:
	var pool := ["♥", "💕", "🥰", "😊", "💛", "✨"]
	var sym: String = sym_override if sym_override != "" else pool[Game.rng.randi() % pool.size()]
	show_heart(1.6, sym)
	var fl := Label3D.new()
	fl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fl.font_size = 56
	fl.text = sym
	fl.modulate = Color(1.0, 0.42, 0.54, 0.98) if sym in ["♥", "💕"] else Color(1.0, 0.94, 0.72, 0.98)
	fl.outline_size = 8
	fl.outline_modulate = Color(0.28, 0.16, 0.12, 0.85)
	fl.no_depth_test = true
	fl.position = Vector3(Game.rng.randf_range(-0.68, 0.68), Game.rng.randf_range(1.38, 1.85), Game.rng.randf_range(-0.28, 0.28))
	add_child(fl)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(fl, "position:y", fl.position.y + 1.15, 1.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(fl, "modulate:a", 0.0, 1.25).set_delay(0.25)
	tw.chain().tween_callback(fl.queue_free)

## Жёсткое мягкое разделение коллизий между крысками, чтобы их 3D-тела и текстуры НИКОГДА не пересекались!
func _separate_from_peers(dt: float) -> void:
	if seg_type == "climb":
		return
	var ar := area()
	var my_pos := global_position
	var push := Vector3.ZERO
	for o_raw in _others():
		var o: Rat = o_raw
		if not is_instance_valid(o) or o.seg_type == "climb":
			continue
		if absf(my_pos.y - o.global_position.y) > 1.05:
			continue
		var diff := Vector2(my_pos.x - o.global_position.x, my_pos.z - o.global_position.z)
		var dist := diff.length()
		var both_sleep: bool = is_sleeping() and o.is_sleeping()
		var interacting: bool = (_partner == o) or (o._partner == self)
		var min_d := 1.28 if both_sleep else (1.78 if interacting else 1.68)
		if dist < min_d:
			var dir2: Vector2
			if dist > 0.002:
				dir2 = diff / dist
			else:
				var ang := float(int(data.id) * 137 % 360) * PI / 180.0
				dir2 = Vector2(cos(ang), sin(ang))
			var overlap := (min_d - dist) * 0.55
			push.x += dir2.x * overlap
			push.z += dir2.y * overlap
	if push.length_squared() > 0.00001:
		var k := minf(1.0, dt * 18.0)
		var np := global_position + push * k
		if ar == "cage":
			np.x = clampf(np.x, -World.HALF_X + 0.78, World.HALF_X - 0.78)
			np.z = clampf(np.z, -World.HALF_Z + 0.72, World.HALF_Z - 0.72)
		else:
			np.x = clampf(np.x, World.PEN_C.x - 4.7, World.PEN_C.x + 4.7)
			np.z = clampf(np.z, World.PEN_C.z - 4.7, World.PEN_C.z + 4.7)
		global_position.x = np.x
		global_position.z = np.z

func _orient(dt: float) -> void:
	var dyaw := wrapf(yaw - _prev_yaw, -PI, PI)
	_prev_yaw = yaw
	model.set_turn_rate(dyaw / maxf(dt, 0.005))
	var target_b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	basis = basis.slerp(target_b.orthonormalized(), 1.0 - exp(-7.5 * dt)).orthonormalized()

func face_point(p: Vector3) -> void:
	var d := p - global_position
	d.y = 0.0
	if d.length() > 0.01:
		yaw = atan2(-d.x, -d.z)

# =====================================================================
#  Плавное перемещение по графу клетки
# =====================================================================
func go_to(node_id: String, g: Dictionary = {}) -> bool:
	if node_id == "" or not world.nodes.has(node_id):
		return false
	var start := cur_node if world.nodes.has(cur_node) else world.nearest_node(global_position, area())
	var p := world.find_path(start, node_id)
	if p.is_empty():
		return false
	goal = g
	path = p
	if path.size() > 0 and path[0] == start:
		path.remove_at(0)
	if global_position.distance_to(world.nodes[start]) > 0.55:
		path.push_front(start)
		cur_node = start
	_set_activity("walk", 999.0)
	spot = ""
	model.set_blob(true)
	if path.is_empty():
		_arrive()
		return true
	_next_segment()
	return true

func _node_pos(id: String) -> Vector3:
	var p: Vector3 = world.nodes[id]
	if id.begins_with("s_") or id in ["bowl", "drink", "door", "litter"] or id.ends_with("e"):
		return _clamp_cage_pos(p)
	return _clamp_cage_pos(p + offset)

func _next_segment() -> void:
	var nxt: String = path.pop_front()
	seg_type = world.edge_type(cur_node, nxt) if world.nodes.has(cur_node) else "walk"
	seg_from = global_position
	seg_to = _node_pos(nxt)
	seg_len = maxf(0.06, seg_from.distance_to(seg_to))
	seg_t = 0.0
	cur_node = nxt
	moving = true

func _target_speed() -> float:
	var base := 2.1 + 1.15 * float(pers.activity)
	if Game.stage_name(float(data.age)) == "Пожилая крыска":
		base *= 0.72
	match seg_type:
		"ramp": base *= 0.75
		"climb": base *= 0.48
		"hop": base *= 0.95
	if goal.get("cautious", false):
		base *= 0.55
	if goal.get("run", false):
		base *= 1.55
	return base

func _move(dt: float) -> void:
	cur_speed = lerpf(cur_speed, _target_speed(), 1.0 - exp(-7.0 * dt))
	seg_t += cur_speed * dt / seg_len
	var t := clampf(seg_t, 0.0, 1.0)
	# Мягкое сглаживание на последнем сегменте
	var smooth_t := t if not path.is_empty() else (t * t * (3.0 - 2.0 * t) * 0.45 + t * 0.55)
	var p := seg_from.lerp(seg_to, smooth_t)
	var d := seg_to - seg_from
	var flat := Vector2(d.x, d.z)
	var climb_desc := (seg_type == "climb" and d.y < -0.25)
	var jump_h := minf(0.68, absf(d.y) * 0.30) if climb_desc else 0.0
	var jump_t0 := (1.0 - jump_h / maxf(0.3, absf(d.y))) if climb_desc else 1.0
	if seg_type == "hop":
		p.y += sin(t * PI) * 0.72
	elif climb_desc and t > jump_t0:
		# У самого низа (~0.68 над полом) крыска разворачивается НОСОМ внутрь клетки и невысоко спрыгивает на лапки!
		var ju := clampf((t - jump_t0) / maxf(0.05, 1.0 - jump_t0), 0.0, 1.0)
		var inward_dir := -signf(seg_from.x)
		p.x = seg_from.x + inward_dir * 0.82 * smoothstep(0.0, 1.0, ju)
		p.y = maxf(seg_to.y, lerpf(seg_to.y + jump_h, seg_to.y, ju) + sin(ju * PI) * 0.12)
	global_position = p

	if seg_type == "climb":
		var wall_yaw := PI / 2.0 if seg_to.x < 0.0 else -PI / 2.0
		if d.y > 0.0:
			yaw = wall_yaw
			pitch = 1.25
		elif climb_desc and t > jump_t0:
			# Прыгаем строго НОСОМ ВПЕРЁД внутрь клетки (никакого прыжка попкой вперёд!)
			var ju2 := clampf((t - jump_t0) / maxf(0.05, 1.0 - jump_t0), 0.0, 1.0)
			yaw = lerp_angle(wall_yaw, -wall_yaw, smoothstep(0.0, 0.22, ju2))
			pitch = lerpf(-0.18, 0.0, ju2)
		else:
			yaw = wall_yaw
			pitch = lerpf(-1.05, -0.25, smoothstep(maxf(0.0, jump_t0 - 0.14), jump_t0, t))
	else:
		if flat.length() > 0.02:
			var desired_yaw := atan2(-d.x, -d.z)
			yaw = lerp_angle(yaw, desired_yaw, 1.0 - exp(-10.0 * dt))
		pitch = atan2(d.y, flat.length()) if seg_type == "ramp" else 0.0

	model.walk_rate = cur_speed * 4.4
	model.set_activity_anim("walk", clampf(cur_speed / 2.2, 0.75, 1.85))

	# Если идём на социальное взаимодействие к подруге/другу — останавливаемся прямо перед носом (1.48), не заходя внутрь!
	if goal.get("type", "") == "social":
		var peer: Rat = goal.get("partner", null)
		if peer and is_instance_valid(peer) and absf(global_position.y - peer.global_position.y) < 0.75:
			var hdist := Vector2(global_position.x - peer.global_position.x, global_position.z - peer.global_position.z).length()
			if hdist <= 1.84:
				path.clear()
				moving = false
				cur_speed = 0.0
				pitch = 0.0
				model.walk_rate = 0.0
				_arrive()
				return

	if seg_t >= 1.0:
		if path.is_empty():
			moving = false
			cur_speed = 0.0
			pitch = 0.0
			model.walk_rate = 0.0
			_arrive()
		else:
			_next_segment()

func _process_play_chase(dt: float) -> void:
	# Страховка: крыска при игре с пёрышком ВСЕГДА строго на твёрдой поверхности (1, 2 или 3 этаж), НИКОГДА в воздухе!
	if not world.is_supported_pos(global_position, area()):
		descend_for_play()
		return
	global_position.y = _play_target.y
	pitch = 0.0
	var d := _play_target - global_position
	d.y = 0.0
	var dist := d.length()
	if dist > 0.35:
		var spd := 3.6
		global_position += d.normalized() * minf(dist, spd * dt)
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-11.0 * dt))
		model.walk_rate = spd * 4.6
		model.set_activity_anim("walk", 1.5)
	else:
		model.walk_rate = 0.0
		model.set_activity_anim("stand", 1.15)

# =====================================================================
#  Utility AI — взвешенный выбор естественного поведения
# =====================================================================
func _others() -> Array:
	var out := []
	for n in get_tree().get_nodes_in_group("rats"):
		if n != self and n is Rat and n.area() == area() and bool(n.data.get("alive", true)):
			out.append(n)
	return out

func _slot_occupants(sid: String) -> int:
	var c := 0
	for o in _others():
		if o.spot == sid:
			c += 1
	return c

func _choose_utility_action() -> void:
	think_cd = Game.rng.randf_range(0.5, 1.6)
	if controlled != "":
		return

	var options: Array = [] # [{ "w": float, "fn": Callable }]
	var ar := area()
	var e := energy()
	var wave := 0.5 + 0.5 * sin(_sleep_wave)

	# 1. Сон в гамаке или домике (естественные циклы отдыха + чуть уютнее и сонливее ночью!)
	var sleep_score := 0.25
	if e < 32.0:
		sleep_score = 6.5
	elif e < 52.0:
		sleep_score = 2.4 * (0.7 + 0.6 * wave)
	if Game.is_night_now():
		sleep_score *= 1.55
	sleep_score *= (0.75 + 0.8 * float(pers.cozy))

	var hammocks := world.occupied_slots(ar, func(it): return it.kind == "cozy")
	var hides := world.occupied_slots(ar, func(it): return it.kind == "hide")
	if not hammocks.is_empty():
		options.append({"w": sleep_score * 1.45, "fn": func():
			var sid: String = hammocks[Game.rng.randi() % hammocks.size()]
			if _slot_occupants(sid) < 3:
				go_to(world.slots[sid].acc, {"type": "sleep_hammock", "slot": sid})
		})
	if not hides.is_empty():
		options.append({"w": sleep_score * 1.2, "fn": func():
			var sid: String = hides[Game.rng.randi() % hides.size()]
			if _slot_occupants(sid) < 3:
				go_to(world.slots[sid].acc, {"type": "sleep_house", "slot": sid})
		})
	else:
		options.append({"w": sleep_score * 0.7, "fn": func():
			var sc := "sleep_curl" if Game.rng.randf() < 0.58 else "sleep_loaf"
			_set_activity("sleep", Game.rng.randf_range(9.0, 16.0), {"sleep_clip": sc})
		})

	# 2. Еда из миски (держит еду передними лапками)
	var b: Dictionary = Game.state.cage.bowl
	var has_food := float(b.pellets) > 5.0 or int(b.veg) > 0 or int(b.fruit) > 0
	if ar == "cage" and has_food:
		var eat_w := (4.8 if float(data.satiety) < 55.0 else 1.25)
		options.append({"w": eat_w, "fn": func():
			go_to("bowl", {"type": "eat"})
		})

	# 3. Питьё из подвесной поилки
	if ar == "cage" and float(Game.state.cage.water.level) > 5.0:
		var drink_w := (4.0 if float(data.hydration) < 60.0 else 1.0)
		options.append({"w": drink_w, "fn": func():
			go_to("drink", {"type": "drink"})
		})

	# 4. Уход за собой: умывание мордочки, макушки и ушек двумя передними лапками
	options.append({"w": 1.85 + 0.5 * float(pers.cozy), "fn": func():
		var kind := "groom_face" if Game.rng.randf() < 0.72 else "groom_body"
		_set_activity(kind, Game.rng.randf_range(3.8, 6.4))
	})

	# 5. Стойка на задних лапках и любопытное обнюхивание воздуха
	options.append({"w": 1.6 * (0.6 + float(pers.curiosity)), "fn": func():
		var kind := "stand" if Game.rng.randf() < 0.52 else "sniff"
		face_point(global_position + Vector3(Game.rng.randf_range(-1.5, 1.5), 0, 3.0))
		_set_activity(kind, Game.rng.randf_range(2.6, 4.8))
	})

	# 6. Утаскивание сокровищ в домик (бумажки, веточки, мячик или запасы из миски — как у настоящих крыс!)
	var stash_srcs: Array = []
	for psid in world.occupied_slots(ar, func(it): return it.kind == "nest"):
		stash_srcs.append({"node": world.slots[psid].acc, "kind": "paper", "label": "бумажку для гнезда"})
	for csid in world.occupied_slots(ar, func(it): return it.kind == "chew"):
		stash_srcs.append({"node": world.slots[csid].acc, "kind": "stick", "label": "деревянную палочку"})
	for bsid in world.occupied_slots(ar, func(it): return it.kind == "ball"):
		stash_srcs.append({"node": world.slots[bsid].acc, "kind": "ball", "label": "любимый мячик"})
	if ar == "cage" and world.nodes.has("bowl") and (int(Game.state.cage.bowl.get("seeds", 0)) > 0 or float(Game.state.cage.bowl.pellets) > 25.0):
		stash_srcs.append({"node": "bowl", "kind": "seeds" if int(Game.state.cage.bowl.get("seeds", 0)) > 0 else "pellets", "label": "вкусный запас"})
	if not stash_srcs.is_empty() and not hides.is_empty() and e > 28.0:
		options.append({"w": 2.35 * (0.65 + float(pers.cozy)), "fn": func():
			var pick: Dictionary = stash_srcs[Game.rng.randi() % stash_srcs.size()]
			var hsid: String = hides[Game.rng.randi() % hides.size()]
			go_to(str(pick.node), {"type": "fetch_stash", "kind": str(pick.kind), "label": str(pick.label), "dest_slot": hsid})
		})

	# 7. Пробежка сквозь туннель
	var tunnels := world.occupied_slots(ar, func(it): return it.kind == "tunnel")
	if not tunnels.is_empty() and e > 32.0:
		options.append({"w": 1.85 * (0.6 + float(pers.curiosity)), "fn": func():
			var sid: String = tunnels[Game.rng.randi() % tunnels.size()]
			go_to(world.slots[sid].acc, {"type": "tunnel", "slot": sid, "run": true})
		})

	# 8. Игры с фуражилкой, головоломкой, колесом, палочками, мячиком
	var toys := world.occupied_slots(ar, func(it): return it.kind in ["forage", "puzzle", "chew", "wheel", "ball", "bridge"])
	if not toys.is_empty() and e > 30.0:
		options.append({"w": 2.1 * (0.5 + float(pers.puzzle) + float(pers.activity) * 0.5), "fn": func():
			var sid: String = toys[Game.rng.randi() % toys.size()]
			go_to(world.slots[sid].acc, {"type": "toy", "slot": sid})
		})

	# 9. Социальное поведение (5 живых взаимодействий: носиками, груминг, возня-бокс, догонялки и совместный сон!)
	var peers := _others().filter(func(o): return not o.is_busy_social())
	if not peers.is_empty() and e > 30.0:
		options.append({"w": 3.1 * (0.55 + float(pers.social)), "fn": func():
			var peer: Rat = peers[Game.rng.randi() % peers.size()]
			var roll := Game.rng.randf()
			var kind := "nose_greet"
			if roll < 0.26:
				kind = "nose_greet"
			elif roll < 0.56:
				kind = "groom_other"
			elif roll < 0.80:
				kind = "wrestle"
			else:
				kind = "chase_play"
			go_to(peer.cur_node, {"type": "social", "partner": peer, "kind": kind, "run": kind in ["wrestle", "chase_play"]})
		})

	# 9б. Если в комнату прилетел голубь-гость — крыска с любопытством подходит к стенке клетки и разглядывает его!
	if ar == "cage" and world.pigeon and world.pigeon.visible and e > 25.0:
		options.append({"w": 3.2 * (0.6 + float(pers.curiosity)), "fn": func():
			var pgp := world.pigeon.global_position
			var watch_node := "fw0" if pgp.x < -1.0 else ("drink" if world.nodes.has("drink") else "fw4")
			go_to(watch_node, {"type": "watch_pigeon"})
		})

	# 10. Свободное исследование клетки (включая полки, 2-й и 3-й этажи!)
	options.append({"w": 2.3 * (0.5 + float(pers.activity)), "fn": func():
		var dest := world.random_node(ar)
		if dest != "":
			go_to(dest, {"type": "explore", "run": Game.rng.randf() < 0.25 and e > 55.0})
	})

	# Взвешенный выбор
	var total := 0.0
	for o in options:
		total += float(o.w)
	var r := Game.rng.randf() * total
	for o in options:
		r -= float(o.w)
		if r <= 0.0:
			o.fn.call()
			return
	if not options.is_empty():
		options[0].fn.call()

# =====================================================================
#  Прибытие в цель и проигрывание анимаций
# =====================================================================
func _arrive() -> void:
	var gtype: String = goal.get("type", "")
	match gtype:
		"hand":
			_at_hand()
		"hand_treat_go":
			_at_hand()
			_receive_treat()
		"play_ready":
			pitch = 0.0
			controlled = "play"
			_set_activity("stand", 1.5)
		"carry_treat_eat":
			controlled = ""
			var sid_t: String = goal.get("slot", "")
			if sid_t != "" and world.slots.has(sid_t):
				spot = sid_t
				var sp_t: Vector3 = world.slots[sid_t].pos
				global_position = sp_t + Vector3(0.0, 0.02, 0.25)
			model.hold("treat", false)
			face_point(global_position + Vector3(0.0, 0.0, 2.0))
			_set_activity("hand_treat", 5.4)
			Sfx.play("crunch", 1.32)
		"call":
			face_point(hand_point())
			_set_activity("stand", 3.2)
			Sfx.play("squeak", 1.15)
		"eat":
			var kind := Game.rat_eat(data)
			if kind != "":
				model.hold(kind)
				face_point(world.nodes.get("bowl", global_position) + Vector3(0, 0, 1.5))
				_set_activity("eat", Game.rng.randf_range(4.5, 6.8))
				Sfx.play("crunch", 1.15)
			else:
				_set_activity("sniff", 2.0)
		"drink":
			Game.rat_drink(data)
			global_position = Vector3(4.56, 0.0, 0.55)
			face_point(Vector3(6.40, 0.0, 0.55))
			world.set_bottle_drinking(int(data.id), true)
			_set_activity("drink", Game.rng.randf_range(3.6, 5.4))
			Sfx.play("water", 1.18)
		"sleep_hammock":
			var sid: String = goal.get("slot", "")
			if world.slots.has(sid):
				spot = sid
				var sp: Vector3 = world.slots[sid].pos
				var occ := _slot_occupants(sid)
				var side_off := (-0.55 if occ == 0 else (0.55 if occ == 1 else 0.0))
				# Крыска уютно лежит ВНУТРИ провисшей чаши гамака (не торчит снизу и не парит!)
				global_position = sp + Vector3(side_off, -0.32, 0.0)
				model.set_blob(false)
				world.set_hammock_sag(sid, true)
				if occ > 0:
					show_heart(2.0)
			_set_activity("sleep_hammock", Game.rng.randf_range(12.0, 22.0), {"sleep_clip": "sleep_curl" if Game.rng.randf() < 0.58 else "sleep_loaf"})
		"sleep_house":
			var sid: String = goal.get("slot", "")
			if world.slots.has(sid):
				spot = sid
				var sp: Vector3 = world.slots[sid].pos
				var occ := _slot_occupants(sid)
				var side_off := (-0.58 if occ == 0 else 0.58)
				global_position = sp + Vector3(side_off, 0.02, 0.15)
				if occ > 0:
					show_heart(2.0)
			_set_activity("sleep", Game.rng.randf_range(10.0, 18.0), {"sleep_clip": "sleep_curl" if Game.rng.randf() < 0.58 else "sleep_loaf"})
		"fetch_stash", "fetch_paper":
			var st_kind: String = str(goal.get("kind", "paper"))
			var st_lbl: String = str(goal.get("label", "бумажку для гнезда"))
			model.hold(st_kind, true)
			Sfx.play("pop", 1.25)
			var dest: String = goal.get("dest_slot", "")
			if world.slots.has(dest):
				go_to(world.slots[dest].acc, {"type": "drop_stash", "kind": st_kind, "label": st_lbl, "slot": dest, "carry": true, "run": st_kind in ["seeds", "pellets"]})
			else:
				model.drop_held()
				_set_activity("sniff", 2.0)
		"drop_stash", "drop_paper":
			var dk: String = str(goal.get("kind", "paper"))
			var dl: String = str(goal.get("label", "бумажку"))
			model.drop_held()
			data.comfort = minf(100.0, float(data.comfort) + 5.0)
			Game.add_stash_item(dk)
			Game.add_diary_entry(data, "Утащил(а) %s в свой уютный домик!" % dl)
			if Game.rng.randf() < 0.55:
				say_once("%s утащил(а) %s в домик — обустраивает тайничок!" % [display_name(), dl])
				Sfx.play_voice_comment("stash_house", 65.0, false)
			_set_activity("groom_face", 3.2)
		"tunnel":
			var sid: String = goal.get("slot", "")
			if world.slots.has(sid):
				var sp: Vector3 = world.slots[sid].pos
				var rot := float(world.slots[sid].rot) + int(Game.placed_dict(area()).get(sid, {}).get("rot", 0)) * PI / 2.0
				var dir := Vector3(cos(rot), 0.0, -sin(rot))
				_set_activity("tunnel_run", 2.8, {"pts": [sp - dir * 1.45, sp, sp + dir * 1.45], "i": 0})
			else:
				_set_activity("sniff", 2.0)
		"toy":
			var sid: String = goal.get("slot", "")
			var item_id := world.slot_item(sid)
			if item_id != "":
				Game.record_toy(data, item_id)
				var kind: String = Data.ITEMS[item_id].kind
				spot = sid
				if kind == "wheel":
					_set_activity("wheel", Game.rng.randf_range(5.0, 8.5), {"slot": sid})
				elif kind in ["forage", "puzzle"]:
					_set_activity("dig", Game.rng.randf_range(4.0, 6.5))
				elif kind == "chew":
					_set_activity("gnaw", Game.rng.randf_range(4.0, 6.0))
				else:
					_set_activity("play_toy", Game.rng.randf_range(3.5, 5.5))
			else:
				_set_activity("sniff", 2.0)
		"social":
			var peer: Rat = goal.get("partner", null)
			if peer and is_instance_valid(peer) and not peer.is_busy_social():
				var skind: String = goal.get("kind", "groom_other")
				# Аккуратно разводим крысок на идеальную дистанцию нос-к-носу (1.46) БЕЗ пересечения текстур!
				var dv := Vector2(global_position.x - peer.global_position.x, global_position.z - peer.global_position.z)
				var dir2 := dv.normalized() if dv.length() > 0.01 else Vector2(1.0, 0.0)
				if dv.length() < 1.78:
					var target_p := Vector3(peer.global_position.x + dir2.x * 1.80, global_position.y, peer.global_position.z + dir2.y * 1.80)
					global_position = _clamp_cage_pos(target_p)
				_partner = peer
				peer._partner = self
				face_point(peer.global_position)
				peer.face_point(global_position)
				var dur := Game.rng.randf_range(3.8, 6.2)
				if skind == "chase_play":
					# Догонялки: одна крыска весело убегает к другой точке клетки, а вторая бежит следом!
					var dst := world.random_node(area())
					Sfx.play("squeak", 1.32)
					show_heart(1.6)
					peer.show_heart(1.6)
					model.trigger_tail_wiggle(1.8)
					peer.model.trigger_tail_wiggle(1.8)
					_partner = null
					peer._partner = null
					Game.bump_relation(data, peer.data, 4.0)
					if dst != "":
						peer.go_to(dst, {"type": "explore", "run": true})
						go_to(dst, {"type": "explore", "run": true})
					return
				elif skind == "wrestle":
					_set_activity("wrestle", dur)
					peer._set_activity("wrestle", dur)
					Sfx.play("squeak", 1.25)
				elif skind == "nose_greet":
					_set_activity("nose", dur * 0.85)
					peer._set_activity("nose", dur * 0.85)
					Sfx.play("squeak", 1.12)
				else:
					_set_activity("groom_other", dur)
					peer._set_activity("groomed", dur)
				show_heart(2.0)
				peer.show_heart(2.0)
				model.trigger_tail_wiggle(1.8)
				peer.model.trigger_tail_wiggle(1.8)
				Game.bump_relation(data, peer.data, 3.8)
			else:
				_set_activity("sniff", 2.2)
		"watch_pigeon":
			if world.pigeon and world.pigeon.visible:
				face_point(world.pigeon.global_position)
				_set_activity("stand" if Game.rng.randf() < 0.65 else "sniff", Game.rng.randf_range(3.8, 6.2))
				model.trigger_tail_wiggle(2.0)
				if Game.rng.randf() < 0.45:
					say("%s с любопытством разглядывает голубя за прутьями!" % display_name())
			else:
				_set_activity("sniff", 2.0)
		_:
			_set_activity("sniff" if Game.rng.randf() < 0.6 else "stand", Game.rng.randf_range(2.2, 4.2))
	goal = {}

func _set_activity(act: String, dur: float, extra: Dictionary = {}) -> void:
	activity = act
	act_t = 0.0
	act_dur = dur
	act_data = extra

func _finish_activity() -> void:
	if activity == "drink":
		world.set_bottle_drinking(int(data.id), false)
	if activity in ["eat", "hand_treat", "fetch"]:
		model.drop_held()
	if _partner and is_instance_valid(_partner):
		_partner._partner = null
		_partner = null
	var need_descend := false
	if spot != "" and world.slots.has(spot) and is_sleeping():
		var old_spot := spot
		var stype := str(world.slots[spot].type)
		var acc: String = world.slots[spot].acc
		if world.nodes.has(acc):
			global_position = world.nodes[acc]
			cur_node = acc
		model.set_blob(true)
		spot = ""
		if _slot_occupants(old_spot) == 0:
			world.set_hammock_sag(old_spot, false)
		if stype in ["hang", "wall"] and global_position.y > 0.25:
			need_descend = true
	spot = ""
	activity = "idle"
	model.walk_rate = 0.0
	if need_descend:
		# Сразу после пробуждения в гамаке крыска спускается по прутьям вниз на полку/пол, а не висит в воздухе!
		var safe_n := world.nearest_node(Vector3(global_position.x, 0.0, global_position.z), area())
		if safe_n != "":
			go_to(safe_n, {"type": "explore"})

func _act_process(dt: float) -> void:
	match activity:
		"wrestle":
			if _partner and is_instance_valid(_partner):
				face_point(_partner.global_position)
			model.set_activity_anim("wrestle", 1.15)
			global_position.y = world.nodes.get(cur_node, global_position).y + absf(sin(act_t * 9.0)) * 0.22
		"nose":
			if _partner and is_instance_valid(_partner):
				face_point(_partner.global_position)
			model.set_activity_anim("sniff", 1.25)
		"groom_other":
			if _partner and is_instance_valid(_partner):
				face_point(_partner.global_position)
			model.set_activity_anim("groom_other", 1.1)
		"wheel":
			var sid: String = act_data.get("slot", "")
			world.spin(sid, dt)
			model.walk_rate = 14.0
			model.set_activity_anim("wheel", 1.75)
		"tunnel_run":
			var pts: Array = act_data.get("pts", [])
			var i := int(act_data.get("i", 0))
			if i >= pts.size():
				act_dur = act_t
				return
			var tgt: Vector3 = pts[i]
			var d := tgt - global_position
			var step := 2.7 * dt
			if d.length() <= step:
				global_position = tgt
				act_data.i = i + 1
			else:
				global_position += d.normalized() * step
				var fl := Vector2(d.x, d.z)
				if fl.length() > 0.01:
					yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-10.0 * dt))
			model.walk_rate = 11.5
			model.set_activity_anim("tunnel_run", 1.35)
			act_dur = 999.0
		"spin":
			yaw += dt * TAU * 0.95
			model.walk_rate = 11.0
			model.set_activity_anim("spin", 1.3)
		"fetch", "bridge", "come":
			model.walk_rate = 11.0
			model.set_activity_anim(activity, 1.3)
		"sleep", "sleep_hammock":
			model.set_activity_anim(str(act_data.get("sleep_clip", "sleep_curl")), 0.85)
		_:
			model.set_activity_anim(activity, 1.0)

# =====================================================================
#  Взаимодействие с игроком
# =====================================================================
func say(text: String) -> void:
	said.emit(self, text)

func say_once(text: String) -> void:
	var now_s := Time.get_ticks_msec() / 1000.0
	if now_s - float(_said_recent.get(text, -999.0)) > 120.0:
		_said_recent[text] = now_s
		said.emit(self, text)

func show_name() -> void:
	_name_t = 3.0

func select(on: bool) -> void:
	selected = on
	model.set_highlight(0.65 if on else 0.0)
	if on:
		show_name()

func focus_pos() -> Vector3:
	return global_position + Vector3(0, 0.65, 0)

func wake() -> void:
	if is_sleeping():
		_finish_activity()

func hand_point() -> Vector3:
	var a := area()
	if a == "cage" and world.nodes.has("door"):
		return world.nodes["door"] + Vector3(0, 0.15, 0.3)
	if world.nodes.has("pn11"):
		return world.nodes["pn11"] + Vector3(0, 0.15, 1.6)
	return global_position + Vector3(0, 0.15, 1.2)

func cmd_hand() -> void:
	world.show_hand(hand_point())
	wake()
	controlled = "hand"
	var near := world.nearest_node(hand_point(), area())
	go_to(near, {"type": "hand", "cautious": float(data.trust) < 25.0})

func _at_hand() -> void:
	face_point(hand_point())
	global_position = global_position.lerp(hand_point() + Vector3(0, -0.15, -1.2), 0.55)
	_set_activity("hand_sniff", 4.5)
	controlled = "hand"
	Game.change_trust(data, 2.2)
	Game.set_flag("hand_approach")
	say("%s подбегает и доверчиво обнюхивает ладонь." % display_name())
	Sfx.play("squeak", 1.18)

func near_hand() -> bool:
	return (controlled == "hand" and not moving) or activity == "relax"

func cmd_release() -> void:
	world.show_hand(Vector3.ZERO, false)
	_has_play_target = false
	if controlled in ["hand", "held", "play"]:
		controlled = ""
		_finish_activity()
		act_dur = 0.0

## Вручение лакомства: как настоящая крыса — иногда ест сразу в лапках, а иногда хватает в зубы и тащит в домик/уголок!
func _receive_treat() -> String:
	var msg := Game.hand_treat(data)
	world.show_hand(Vector3.ZERO, false)
	Sfx.play_voice_comment("treat_give", 35.0, false)
	# ~52% — утаскивает лакомство во рту в домик или укромный уголок и хрумкает там!
	var ar := area()
	var hides := world.occupied_slots(ar, func(it): return it.kind == "hide")
	var carry_away := Game.rng.randf() < 0.52
	if carry_away:
		controlled = ""
		model.hold("treat", true)
		Sfx.play("squeak", 1.25)
		var dest_node := ""
		var dest_slot := ""
		if not hides.is_empty() and Game.rng.randf() < 0.68:
			dest_slot = hides[Game.rng.randi() % hides.size()]
			dest_node = world.slots[dest_slot].acc
		else:
			dest_node = world.random_node(ar)
		if dest_node != "" and go_to(dest_node, {"type": "carry_treat_eat", "slot": dest_slot, "run": true}):
			var place_s := "в домик" if dest_slot != "" else "в укромный уголок"
			var cmsg := "%s схватил(а) вкусняшку в зубы и потащил(а) %s — там вкуснее!" % [display_name(), place_s]
			Game.add_diary_entry(data, "Утащил(а) вкусняшку %s и с удовольствием сгрыз(ла)!" % place_s)
			say(cmsg)
			return cmsg
	# Иначе ест сразу на месте, держа лакомство в передних лапках!
	model.hold("treat", false)
	_set_activity("hand_treat", 5.2)
	Sfx.play("crunch", 1.35)
	say(msg)
	return msg

func cmd_treat() -> String:
	if int(Game.state.food.get("treat", 0)) <= 0:
		return "Угощения закончились — купи вкусняшки в магазине!"
	wake()
	if near_hand():
		return _receive_treat()
	# Если далеко — крыска сразу бежит к руке за лакомством!
	world.show_hand(hand_point())
	controlled = "hand"
	go_to(world.nearest_node(hand_point(), area()), {"type": "hand_treat_go", "run": true})
	Sfx.play("squeak", 1.22)
	return "%s чует вкусняшку и бежит к тебе!" % display_name()

## Прямое поглаживание — крыска сразу тает, жмурится и поскрипывает зубками
func cmd_pet(amount: float) -> String:
	wake()
	moving = false
	path.clear()
	_set_activity("relax", 3.2)
	act_t = 0.0
	Game.change_trust(data, clampf(amount, 0.3, 1.8))
	Game.set_flag("hand_approach")
	if model:
		model.trigger_tail_wiggle(1.8)
	if amount >= 0.45 or Game.rng.randf() < 0.28:
		spawn_pet_emoji()
	data.comfort = minf(100.0, float(data.comfort) + 1.5)
	data.stress = maxf(0.0, float(data.stress) - 1.5)
	if amount >= 1.0:
		data.pets_count = int(data.pets_count) + 1
		Game.count("pets")
		Game.vibrate(18)
		Game.earn(2, "pet_" + str(data.id), 45.0)
		Sfx.play("squeak", 1.05 + Game.rng.randf() * 0.2)
		Sfx.play_voice_comment("pet_happy", 45.0, false)
		# Настоящее «бруксение и богглинг» при высоком доверии (>= 55%)!
		if float(data.trust) >= 55.0 and Game.rng.randf() < 0.35:
			spawn_pet_emoji("🎵")
			spawn_pet_emoji("♥")
			Sfx.play("chime", 1.15)
			Game.add_diary_entry(data, "От счастья громко хрустел(а) зубками (бруксение) на ручках!")
			return "%s от огромного счастья тихонько хрустит зубками — настоящее крысиное бруксение! 🎵♥" % display_name()
		var reacts := [
			"%s сладко жмурится от ласки.",
			"%s прижимается к руке и тихонько поскрипывает зубками!",
			"%s подставляет пушистую спинку.",
			"%s довольно прикрывает глазки.",
		]
		return reacts[Game.rng.randi() % reacts.size()] % display_name()
	return ""

func cmd_call() -> String:
	world.show_hand(Vector3.ZERO, false)
	Sfx.play("call")
	wake()
	var learned := float(data.tricks.get("come", 0)) >= 100.0
	var trust := float(data.trust)
	controlled = ""
	if learned or trust >= 18.0:
		go_to("door" if area() == "cage" else "pn12", {"type": "call", "run": learned or trust >= 50.0})
		Game.change_trust(data, 1.0)
		return ("%s радостно мчится на зов!" if learned else "%s услышала своё имя и бежит к дверце!") % display_name()
	_set_activity("stand", 2.8)
	face_point(hand_point())
	Game.change_trust(data, 0.8)
	return "%s повернула ушки, встала столбиком и прислушалась к твоему голосу." % display_name()

func is_climbing() -> bool:
	return (moving and seg_type == "climb") or (cur_node in World.CLIMB_ONLY_NODES)

func descend_for_play() -> void:
	wake()
	if not world.is_supported_pos(global_position, area()) or spot != "" or is_climbing():
		spot = ""
		var safe_n := world.nearest_node(Vector3(global_position.x, 0.0, global_position.z), area())
		if safe_n != "":
			if not go_to(safe_n, {"type": "play_ready", "run": true}):
				global_position = world.nodes[safe_n]
				cur_node = safe_n
				pitch = 0.0

func cmd_play_at(world_pt: Vector3) -> void:
	wake()
	# Если крыска на прутьях или в гамаке (не на горизонтальной поверхности) — сначала спускается на пол, а потом бежит за пёрышком!
	if not world.is_supported_pos(global_position, area()) or spot != "" or is_climbing():
		_play_target = world_pt
		_has_play_target = true
		if not moving or goal.get("type", "") != "play_ready":
			spot = ""
			var safe_n := world.nearest_node(Vector3(global_position.x, 0.0, global_position.z), area())
			if safe_n != "":
				if not go_to(safe_n, {"type": "play_ready", "run": true}):
					global_position = world.nodes[safe_n]
					cur_node = safe_n
					pitch = 0.0
					controlled = "play"
		return
	moving = false
	path.clear()
	pitch = 0.0
	controlled = "play"
	_play_target = world_pt
	_has_play_target = true

func can_be_held() -> bool:
	return float(data.trust) >= 40.0 and not is_sleeping()

func move_area(to_area: String) -> bool:
	if to_area == "pen" and not bool(Game.state.playpen):
		return false
	data.loc = to_area
	moving = false
	path.clear()
	spot = ""
	controlled = ""
	cur_node = "pn11" if to_area == "pen" else "door"
	if world.nodes.has(cur_node):
		global_position = world.nodes[cur_node] + offset
	_finish_activity()
	_set_activity("sniff", 3.0)
	world.show_hand(Vector3.ZERO, false)
	return true

func begin_session() -> void:
	wake()
	controlled = "training"
	moving = false
	path.clear()
	cur_node = "door" if area() == "cage" else "pn12"
	if world.nodes.has(cur_node):
		global_position = world.nodes[cur_node] + Vector3(0, 0, 0.2)
	pitch = 0.0
	yaw = 0.0
	_set_activity("train_wait", 999.0)

func end_session() -> void:
	controlled = ""
	_finish_activity()
	act_dur = 0.0

func perform(behavior: String, dur := 2.4) -> void:
	_set_activity(behavior, dur)
	if behavior == "fetch":
		model.hold("ball", true)
	if behavior in ["stand", "spin", "target", "button", "fetch", "bridge", "come"]:
		face_point(global_position + Vector3(0, 0, 5))

func state_text() -> String:
	if controlled == "play":
		return "Охотится за игрушкой!"
	if moving:
		match goal.get("type", ""):
			"eat": return "Бежит к миске"
			"drink": return "Идёт к поилке"
			"sleep_hammock", "sleep_house": return "Ищет уютное место для сна"
			"fetch_paper", "drop_paper": return "Несёт салфетку в гнездо"
			"tunnel": return "Бежит к туннелю"
			"social": return "Бежит к подружке"
			"hand", "hand_treat_go": return "Бежит к твоей руке!"
		return "Исследует клетку" if area() == "cage" else "Резвится в манеже"
	match activity:
		"sleep_hammock": return "Спит в гамаке"
		"sleep": return "Уютно спит в домике"
		"eat", "hand_treat": return "Ест, держа еду лапками"
		"drink": return "Пьёт водичку"
		"groom_face": return "Умывает мордочку"
		"groom_body": return "Вычёсывает шубку"
		"groom_other": return "Вычёсывает друга"
		"groomed": return "Наслаждается грумингом"
		"wrestle": return "Весело возится"
		"dig", "gnaw", "play_toy": return "Играет с игрушкой"
		"wheel": return "Бегает в колесе"
		"tunnel_run": return "Ползёт по туннелю"
		"stand": return "Стоит на задних лапках"
		"relax": return "Мурлычет от ласки"
		"hand_sniff": return "Обнюхивает руку"
	return "Обнюхивает окрестности"

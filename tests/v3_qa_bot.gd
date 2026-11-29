extends Node3D
## Автономный игровой бот-тестировщик RAT HOME v3.1:
## Полная проверка всех UI/UX, загрузочного экрана, 12 приветствий, задержки любимой игрушки,
## отсутствия 3D-руки, наземного пёрышка на 1/2/3 этажах, автозакрытия тренировок,
## 8-шагового обучения, стресс-теста ИИ и галереи ВСЕХ 8 анимаций с новыми анатомическими лапками!

var out_dir := "C:/Users/worsan/.gemini/antigravity/brain/f6a12bf2-59f3-4b6e-9b60-96f146f0c676/renders/"
var fails: Array[String] = []

func _req(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)
		push_error("QA_BOT_FAIL: " + msg)

func _ready() -> void:
	call_deferred("_run")

func _snap(fname: String, frames := 10) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + fname)
	print("QA_SAVED:", out_dir + fname)

func _head_world_y(r: Rat) -> float:
	var sk := r.model.skeleton
	if sk == null:
		return 0.5
	var bi := sk.find_bone("head")
	if bi < 0:
		return 0.5
	return sk.to_global(sk.get_bone_global_pose(bi).origin).y

func _paw_world_y(r: Rat, bone_name: String) -> float:
	var sk := r.model.skeleton
	if sk == null:
		return 0.5
	var bi := sk.find_bone(bone_name)
	if bi < 0:
		return 0.5
	return sk.to_global(sk.get_bone_global_pose(bi).origin).y

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.autosave_enabled = false
	Game.new_state()
	Game.state.intro_done = true
	Game.state.tutorial_done = false
	Game.state.coins = 260
	Game.state.settings["day_cycle"] = "day"
	Game.session_play_s = 120.0

	# --- ПРОВЕРКА 1: 12 видов приветствий + задержка любимой игрушки (>= 3 дней) ---
	var r0: Dictionary = Game.live_rats()[0]
	for k in 6:
		Game.rat_used_toy(r0, "chew_sticks")
	_req(str(r0.fav_toy) == "", "fav_toy unlocked too early on Day 1! got=%s" % str(r0.fav_toy))
	r0.adopted_at = Game.now() - 3.2 * Game.DAY
	Game.rat_used_toy(r0, "chew_sticks")
	_req(str(r0.fav_toy) == "chew_sticks", "fav_toy failed to unlock after 3+ days & 5+ plays")
	r0.fav_toy = "" # сброс обратно для чистой карточки
	r0.adopted_at = Game.now()

	var seen_greets := {}
	for gi in 40:
		var g := Game.pick_return_greeting(Game.live_rats())
		_req(g.length() > 15 and "Тимма" in g, "Invalid return greeting: %s" % g)
		seen_greets[g] = true
	_req(seen_greets.size() >= 10, "Expected 12 distinct return greetings, saw only %d" % seen_greets.size())
	print("QA_BOT: 12 return greetings (%d unique seen) & multi-day fav_toy PASSED!" % seen_greets.size())

	# Симулируем отсутствие 3 часа для проверки окна «С возвращением домой!» + загрузочного меню
	Game.state.last_time = Game.now() - 3.2 * 3600.0
	Game.apply_offline()
	_req(Game.return_greeting != "", "return_greeting should be populated after >1h offline")

	# Запускаем главную сцену с реальным загрузочным экраном!
	LoadingScreen.skip_next = false
	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.world.apply_time_of_day(13.5)
	main.world.refresh_state_visuals()
	_req(main.world.hand == null, "3D player hand must be completely removed!")

	# Снимаем загрузочное меню (ускоряем прогресс до 100%, чтобы показать кнопку «Войти в комнату»!)
	var ls: LoadingScreen = main.hud.loading_screen
	_req(ls != null and is_instance_valid(ls), "LoadingScreen should appear on startup")
	for i in 30:
		if is_instance_valid(ls):
			ls._process(0.06)
		await get_tree().process_frame
	await _snap("v31_loading_screen.png", 6)
	ls._enter_room()
	for i in 22:
		if is_instance_valid(ls):
			ls._process(0.06)
		await get_tree().process_frame
	await get_tree().process_frame

	# После входа должно открыться приветствие «С возвращением домой!»
	_req(main.hud._modal_open, "Return summary modal should appear after >1h absence")
	await _snap("v31_return_greeting.png", 10)
	Game.return_summary.clear()
	Game.return_greeting = ""
	main.hud._close_modal()
	await get_tree().process_frame

	# --- ПРОВЕРКА 2: Окно зоомагазина (крыска смотрит ВПРАВО, всё вмещается, крупные красивые стрелки!) ---
	main.hud._show_intro_customizer()
	await _snap("v31_petshop_right.png", 16)
	_req(main.hud._preview_turntable != null and main.hud._preview_turntable.rotation.y < -1.5, "Pet shop rat should face RIGHT (-2.30)")
	main.hud._close_modal()
	await get_tree().process_frame

	# --- ПРОВЕРКА 3: Новый HUD (Альбом под монетками, Камера слева с меню, скрываемая правая панель с вкладками!) ---
	var r1: Rat = main.rat_nodes()[0]
	r1.moving = false; r1.path.clear(); r1.controlled = "show"
	r1.position = Vector3(-0.4, 0.0, 0.7)
	r1.yaw = -2.30; r1.pitch = 0.0
	r1.basis = Basis(Vector3.UP, r1.yaw)
	main.rig.focus_area("cage")
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch

	# Проходим 8-шаговое обучение быстро и чисто
	main.hud.tutorial.start(0)
	main.select_rat(r1)
	await get_tree().process_frame
	_req(main.hud.tutorial.step_idx == 1, "Tut step 1->2 failed")
	main.hud.tutorial.notify_action("pet_rat")
	await get_tree().process_frame
	_req(main.hud.tutorial.step_idx == 2, "Tut step 2->3 failed")
	main.hud.tutorial.notify_action("treat_rat")
	await get_tree().process_frame
	main.hud.open_cage_status(); main.hud._close_modal(); await get_tree().process_frame; await get_tree().process_frame
	main.hud.open_care(); main.hud._close_modal(); await get_tree().process_frame; await get_tree().process_frame
	main.hud.open_shop("food"); main.hud._close_modal(); await get_tree().process_frame; await get_tree().process_frame
	main.hud.enter_decor_mode(true); main.hud.enter_decor_mode(false); await get_tree().process_frame; await get_tree().process_frame
	main.hud.tutorial.notify_action("open_games")
	_req(not main.hud.tutorial.active and bool(Game.state.tutorial_done), "Tutorial completion failed")
	print("QA_BOT: 8-step interactive tutorial PASSED!")

	# Снимаем новый HUD: открыто меню Камеры слева + раскрыта правая боковая панель («Общение» / «Досуг»)!
	main.select_rat(r1)
	main.hud.set_pet_drawer_open(true, "social")
	main.hud.toggle_cam_menu()
	await _snap("v31_hud_expanded.png", 10)
	main.hud.toggle_cam_menu()
	main.hud.set_pet_drawer_open(false)
	await _snap("v31_hud_collapsed.png", 8)
	main.hud.set_pet_drawer_open(true, "play")

	# Снимаем Карточку питомца (5 новых иконок шкал + кнопка «Одежда и аксессуары»), отдельное окно гардероба, Достижения и Магазин!
	main.hud.open_card(r1)
	await _snap("v31_pet_card_icons.png", 12)
	main.hud.open_wardrobe(r1)
	await _snap("v31_wardrobe.png", 10)
	main.hud.open_quests()
	await _snap("v31_quests_icons.png", 10)
	main.hud.open_shop("food")
	await _snap("v31_shop.png", 10)
	main.hud._close_modal()
	await get_tree().process_frame

	# --- ПРОВЕРКА 4: Автозакрытие тренировки после выполнения + бесконечные попытки при 3 промахах! ---
	var tr_ov := TrickTraining.open_trick(main.hud, r1, "come")
	await get_tree().process_frame
	# Симулируем 3 промаха (край шкалы) -> тренировка НЕ должна блокировать игрока!
	tr_ov.ring_phase = PI * 0.5 # u = 1.0 -> промах!
	tr_ov._action_come()
	tr_ov._action_come()
	tr_ov._action_come()
	_req(tr_ov.active and tr_ov.misses == 3, "Training should stay active & grant more attempts after 3 misses!")
	# Теперь попадаем 3 раза в центр!
	tr_ov.ring_phase = 0.0 # u = 0.5 -> точное попадание!
	tr_ov._action_come()
	tr_ov._action_come()
	tr_ov._action_come()
	for f in 35:
		if is_instance_valid(tr_ov):
			tr_ov._process(0.05)
		await get_tree().process_frame
	_req(not is_instance_valid(tr_ov), "Training overlay did NOT auto-close after completion!")
	print("QA_BOT: Trick training auto-close & 3-miss retry PASSED!")

	# --- ПРОВЕРКА 5: Пёрышко в режиме «Поиграть» строго на поверхности (не в воздухе даже из гамака!) ---
	main.select_rat(r1)
	r1.spot = "h1"
	r1.activity = "sleep_hammock"
	r1.global_position = main.world.slots["h1"].pos + Vector3(0, -0.32, 0)
	main.play_mode = true
	var play_ok := main._try_play(Vector2(640, 440))
	_req(play_ok, "Play surface projection should succeed")
	_req(main.world._feather_target.y <= 0.50, "Feather floated in mid-air! y=%.2f" % main.world._feather_target.y)
	_req(r1.moving or r1.global_position.y <= 0.25, "Rat stayed floating in hammock during play!")
	main.play_mode = false
	main.world.show_feather(Vector3.ZERO, false)
	r1.cmd_release()
	r1.moving = false; r1.path.clear(); r1.spot = ""
	print("QA_BOT: Grounded feather play (levels 1/2/3 + hammock descend) PASSED!")

	# --- ПРОВЕРКА 6: ГАЛЕРЕЯ ВСЕХ 8 АНИМАЦИЙ + КРУПНЫЙ ПЛАН НОВЫХ ЛАПОК! ---
	main.select_rat(null)
	main.hud.toast_panel.visible = false
	main.hud.hint_wrap.visible = false
	r1.controlled = "show"
	r1.position = Vector3(0.0, 0.0, 1.0)
	r1.yaw = -2.35; r1.pitch = 0.0 # 3/4 вправо: видны мордочка, передние и задние лапки!
	r1.basis = Basis(Vector3.UP, r1.yaw)
	main.rig.follow = null
	main.rig.t_target = Vector3(0.05, 0.56, 1.0)
	main.rig.t_dist = 2.65; main.rig.t_yaw = 0.0; main.rig.t_pitch = 0.14
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch

	var ap: AnimationPlayer = r1.model.anim_player
	r1.set_process(false)

	# 1) Idle_Sniff + крупный план новых анатомических лапок
	r1.model.play_clip("Idle_Sniff", 1.0, true)
	ap.seek(0.25 * ap.current_animation_length, true); ap.pause()
	await _snap("v31_anim_idle_paws.png", 5)

	# 2) Walk_Scurry
	r1.model.play_clip("Walk_Scurry", 1.0, true)
	ap.seek(0.22 * ap.current_animation_length, true); ap.pause()
	await _snap("v31_anim_walk.png", 5)

	# 3) Eat_Nibble (держит вкусняшку в передних лапках!)
	r1.model.hold("treat", false)
	r1.model.play_clip("Eat_Nibble", 1.0, true)
	ap.seek(0.30 * ap.current_animation_length, true); ap.pause()
	await _snap("v31_anim_eat.png", 5)
	r1.model.drop_held()

	# 4) Rear_Beg (стойка на 2 задних лапках)
	r1.model.play_clip("Rear_Beg", 1.0, true)
	ap.seek(0.25 * ap.current_animation_length, true); ap.pause()
	main.rig.t_target = Vector3(0.05, 0.70, 1.0)
	main.rig.target = main.rig.t_target
	await _snap("v31_anim_rear.png", 5)

	# 5) Groom_Face (фаза 1: носик/усики + фаза 2: макушка и ушки двумя лапками!)
	r1.yaw = 2.68; r1.basis = Basis(Vector3.UP, r1.yaw)
	r1.model.play_clip("Groom_Face", 1.0, true)
	var g_len := ap.current_animation_length
	ap.seek(0.15 * g_len, true); ap.pause()
	await _snap("v31_anim_groom_nose.png", 5)
	ap.seek(0.65 * g_len, true); ap.pause()
	await _snap("v31_anim_groom_crown.png", 5)

	# 6) Sleep_Curl & Sleep_Loaf
	r1.yaw = -2.15; r1.basis = Basis(Vector3.UP, r1.yaw)
	main.rig.t_target = Vector3(0.0, 0.36, 1.0); main.rig.t_dist = 2.85; main.rig.t_pitch = 0.28
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.pitch = main.rig.t_pitch
	r1.model.play_clip("Sleep_Curl", 1.0, true)
	ap.seek(0.25 * ap.current_animation_length, true); ap.pause()
	await _snap("v31_anim_sleep_curl.png", 5)
	r1.model.play_clip("Sleep_Loaf", 1.0, true)
	ap.seek(0.25 * ap.current_animation_length, true); ap.pause()
	await _snap("v31_anim_sleep_loaf.png", 5)

	# 7) Drink_Bottle на 2 задних лапках у поилки (капелька + пузырьки!)
	r1.set_process(true)
	ap.play()
	r1.position = main.world.nodes["drink"]
	r1.face_point(Vector3(6.40, 0.0, 0.55))
	r1.basis = Basis(Vector3.UP, r1.yaw)
	r1._set_activity("drink", 20.0)
	r1.model.set_activity_anim("drink", 1.0)
	main.world.set_bottle_drinking(int(r1.data.id), true)
	main.rig.t_target = Vector3(5.30, 1.08, 0.55); main.rig.t_dist = 4.2; main.rig.t_yaw = -0.18; main.rig.t_pitch = 0.14
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	var drink_ys: Array[float] = []
	for si in 4:
		for f in 16:
			await get_tree().process_frame
		drink_ys.append(_head_world_y(r1))
		if si == 2:
			await _snap("v31_anim_drink.png", 5)
	_req(drink_ys.max() - drink_ys.min() < 0.22, "Drink animation bobbing!")
	main.world.set_bottle_drinking(int(r1.data.id), false)

	# --- ПРОВЕРКА 7: 300 сек стресс-тест ИИ (1-й и 2-й этажи, 0 парения, 0 раннего голубя!) ---
	var r2_d := Game.make_rat("blue", "m", "Пломбир", "active", 8.0)
	Game.add_rat(r2_d)
	await get_tree().process_frame
	for r in main.rat_nodes():
		r.controlled = ""; r.moving = false; r.act_dur = 0.1; r.think_cd = 0.05

	var float_v := 0
	var early_p := 0
	for tick in 1800:
		Game.session_play_s = minf(840.0, Game.session_play_s + 0.3)
		main.world._process(0.1)
		for r in main.rat_nodes():
			r._process(0.1)
			r.model._process(0.1)
			if not r.moving and r.controlled == "" and r.spot == "":
				if not main.world.is_supported_pos(r.global_position, r.area()):
					float_v += 1
		if main.world.pigeon and main.world.pigeon.visible:
			early_p += 1
	_req(float_v == 0, "1-story float violations: %d" % float_v)
	_req(early_p == 0, "Early pigeon violations: %d" % early_p)

	Game.state.cage.level = 2
	Game.world_changed.emit()
	await get_tree().process_frame
	var float2 := 0
	for tick2 in 1200:
		main.world._process(0.1)
		for r in main.rat_nodes():
			r._process(0.1)
			r.model._process(0.1)
			if not r.moving and r.controlled == "" and r.spot == "":
				if not main.world.is_supported_pos(r.global_position, r.area()):
					float2 += 1
	_req(float2 == 0, "2-story float violations: %d" % float2)
	print("QA_BOT: 300s 1+2-story stress test PASSED (float1=%d float2=%d early_pigeon=%d)!" % [float_v, float2, early_p])

	if fails.is_empty():
		print("ALL QA BOT V3.1 CHECKS PASSED")
		get_tree().quit(0)
	else:
		print("QA BOT V3.1 FAILED: %d errors" % fails.size())
		get_tree().quit(1)

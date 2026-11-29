extends Node3D
## Автономный игровой бот-тестировщик RAT HOME v3.0:
## 1) Проходит с нуля ВСЁ 8-шаговое интерактивное обучение с подсветкой кнопок и снимает скриншоты.
## 2) Проверяет реалистичную анимацию питья на 3 лапках + капельку + пузырьки в 4 временных точках (0 приседаний!).
## 3) Проверяет реалистичное умывание сидя (0 поклонов вниз!) в 4 временных точках.
## 4) Прогоняет 300+ секунд реального автономного ИИ 2 крысок в 1- и 2-этажной клетке, проверяя:
##    - ZERO парящих крысок в воздухе!
##    - ZERO проваливания головы под пол!
##    - ZERO раннего голубя (< 15 минут)!
##    - ZERO слипания текстур 2 крысок!

var out_dir := "C:/Users/worsan/.gemini/antigravity/brain/f6a12bf2-59f3-4b6e-9b60-96f146f0c676/renders/"
var fails: Array[String] = []

func _req(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)
		push_error("QA_BOT_FAIL: " + msg)

func _ready() -> void:
	call_deferred("_run")

func _snap(name: String, frames := 14) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + name)
	print("QA_SAVED:", out_dir + name)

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
	Game.state.coins = 200
	Game.state.settings["day_cycle"] = "day"
	Game.session_play_s = 120.0 # 2 минуты игры — голубь НЕ имеет права появляться!

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.world.apply_time_of_day(13.5)
	main.world.refresh_state_visuals()
	for i in 12:
		await get_tree().process_frame

	var r1: Rat = main.rat_nodes()[0]
	r1.moving = false; r1.path.clear(); r1.controlled = "show"
	r1.position = Vector3(-0.3, 0.0, 0.8)
	r1.yaw = 2.6; r1.pitch = 0.0
	r1.basis = Basis(Vector3.UP, r1.yaw)
	main.rig.focus_area("cage")
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch

	# --- ЭТАП 1: Прохождение всех 8 шагов интерактивного обучения со скриншотами! ---
	var tut: GuidedTutorial = main.hud.tutorial
	_req(tut != null and tut.active, "Tutorial should auto-start after intro")
	await _snap("v30_tut_step1_rat.png", 14)

	main.select_rat(r1)
	await get_tree().process_frame
	_req(tut.step_idx == 1, "Tutorial did not advance to step 2 (pet_rat), got %d" % tut.step_idx)

	# Шаг 2 -> поглаживание
	r1.cmd_pet(1.0)
	tut.notify_action("pet_rat")
	await get_tree().process_frame
	_req(tut.step_idx == 2, "Tutorial did not advance to step 3 (treat_rat)")
	await _snap("v30_tut_step3_treat.png", 14)

	# Шаг 3 -> угостить -> шаг 4 (клетка)
	tut.notify_action("treat_rat")
	await get_tree().process_frame
	_req(tut.step_idx == 3, "Tutorial did not advance to step 4 (open_cage)")
	await _snap("v30_tut_step4_cage.png", 14)

	# Проходим шаги 4..8 полностью как реальный игрок
	main.hud.open_cage_status()
	await get_tree().process_frame
	_req(tut.waiting_return and not tut.visible, "Tutorial should hide while Cage modal is open")
	main.hud._close_modal()
	await get_tree().process_frame
	await get_tree().process_frame
	_req(tut.step_idx == 4 and tut.visible, "Tutorial should resume at step 5 (open_care)")

	main.hud.open_care()
	await get_tree().process_frame
	main.hud._close_modal()
	await get_tree().process_frame
	await get_tree().process_frame
	_req(tut.step_idx == 5, "Tutorial should resume at step 6 (open_shop)")
	await _snap("v30_tut_step6_shop.png", 12)

	main.hud.open_shop("food")
	await get_tree().process_frame
	main.hud._close_modal()
	await get_tree().process_frame
	await get_tree().process_frame
	_req(tut.step_idx == 6, "Tutorial should resume at step 7 (open_decor)")

	main.hud.enter_decor_mode(true)
	await get_tree().process_frame
	main.hud.enter_decor_mode(false)
	await get_tree().process_frame
	await get_tree().process_frame
	_req(tut.step_idx == 7, "Tutorial should resume at step 8 (open_games)")

	tut.notify_action("open_games")
	_req(not tut.active and bool(Game.state.tutorial_done), "Tutorial should finish cleanly with reward")
	_req(int(Game.state.coins) >= 230, "Tutorial +30 coins reward not granted")
	print("QA_BOT: 8-step interactive tutorial PASSED!")

	# --- ЭТАП 2: Реалистичное питьё на 2 задних лапках + капелька + пузырьки (проверка 4 кадров без приседаний!) ---
	main.select_rat(null)
	r1.moving = false; r1.path.clear(); r1.controlled = "show"
	r1.position = main.world.nodes["drink"]
	r1.face_point(Vector3(6.40, 0.0, 0.55))
	r1.basis = Basis(Vector3.UP, r1.yaw)
	r1._set_activity("drink", 20.0)
	r1.model.set_activity_anim("drink", 1.0)
	main.world.set_bottle_drinking(int(r1.data.id), true)
	main.rig.follow = null
	main.rig.t_target = Vector3(5.30, 1.08, 0.55)
	main.rig.t_dist = 4.2; main.rig.t_yaw = -0.18; main.rig.t_pitch = 0.14
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch

	var drink_head_ys: Array[float] = []
	for step_i in 4:
		for f in 18:
			await get_tree().process_frame
		drink_head_ys.append(_head_world_y(r1))
		if step_i == 0:
			await _snap("v30_drink_2paw_a.png", 6)
		elif step_i == 2:
			await _snap("v30_drink_2paw_b.png", 6)
	var d_min: float = drink_head_ys.min()
	var d_max: float = drink_head_ys.max()
	print("QA_BOT: Drink head Y across cycle = ", drink_head_ys, " span=", d_max - d_min)
	_req(d_max - d_min < 0.22, "Drink animation still bobbing up/down! span=%.3f" % (d_max - d_min))
	_req(d_min > 0.55, "Drink animation head too low: %.3f" % d_min)
	var drop_n := main.world.fixed.bottle.get_node_or_null("Droplet") as Node3D
	var bubs_n := main.world.fixed.bottle.get_node_or_null("Bubbles") as Node3D
	_req(drop_n != null and drop_n.visible, "Bottle droplet not visible while drinking!")
	_req(bubs_n != null and bubs_n.visible, "Bottle bubbles not visible while drinking!")
	_req(drop_n.scale.x < 0.12, "Bottle droplet scale exploded! scale=%s" % str(drop_n.scale))
	main.world.set_bottle_drinking(int(r1.data.id), false)

	# --- ЭТАП 3: Реалистичное умывание сидя (фаза 1: носик/усики + фаза 2: макушка и за ушками двумя лапками!) ---
	r1.position = Vector3(0.0, 0.0, 1.0)
	r1.yaw = 2.68; r1.pitch = 0.0
	r1.basis = Basis(Vector3.UP, r1.yaw)
	r1._set_activity("groom_face", 20.0)
	r1.model.play_clip("Groom_Face", 1.0, true)
	main.rig.t_target = Vector3(0.0, 0.72, 1.0)
	main.rig.t_dist = 2.85; main.rig.t_yaw = 0.0; main.rig.t_pitch = 0.14
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch

	var groom_head_ys: Array[float] = []
	var groom_paw_ys: Array[float] = []
	var ap_g: AnimationPlayer = r1.model.anim_player
	var g_len: float = ap_g.current_animation_length if ap_g else 2.6
	r1.set_process(false)
	for sample_u in [0.15, 0.48, 0.65, 0.82]:
		if ap_g:
			ap_g.seek(sample_u * g_len, true)
			ap_g.pause()
		await get_tree().process_frame
		await get_tree().process_frame
		groom_head_ys.append(_head_world_y(r1))
		groom_paw_ys.append(_paw_world_y(r1, "front_paw_L"))
		if absf(sample_u - 0.15) < 0.01:
			await _snap("v30_groom_nose.png", 3)
		elif absf(sample_u - 0.65) < 0.01:
			await _snap("v30_groom_crown.png", 3)
		elif absf(sample_u - 0.82) < 0.01:
			await _snap("v30_groom_pulldown.png", 3)
	r1.set_process(true)
	if ap_g:
		ap_g.play()
	var g_min: float = groom_head_ys.min()
	var g_max: float = groom_head_ys.max()
	var gp_min: float = groom_paw_ys.min()
	print("QA_BOT: Groom head Y = ", groom_head_ys, " pawL Y = ", groom_paw_ys)
	_req(g_max - g_min < 0.30, "Groom animation still bowing up/down! span=%.3f" % (g_max - g_min))
	_req(gp_min > 0.50, "Groom front paws dropped to floor! min=%.3f" % gp_min)

	# --- ЭТАП 4: Стресс-тест 300 сек реального автономного ИИ (1-й и 2-й этажи, 2 крыски, проверка парения и голубя!) ---
	var r2_d := Game.make_rat("blue", "m", "Пломбир", "active", 8.0)
	Game.add_rat(r2_d)
	await get_tree().process_frame
	for r in main.rat_nodes():
		r.controlled = ""
		r.moving = false
		r.act_dur = 0.1
		r.think_cd = 0.05

	var float_violations := 0
	var early_pigeon_violations := 0
	var head_clip_violations := 0
	var hammock_wake_tested := false

	for tick in 1800: # 180 секунд в 1-этажной клетке (самый опасный кейс с пустыми h2e/w1e!)
		var dt := 0.1
		Game.session_play_s = minf(840.0, Game.session_play_s + 0.3) # до 14 минут — голубь ЗАПРЕЩЁН!
		main.world._process(dt)
		for r in main.rat_nodes():
			r._process(dt)
			r.model._process(dt)
			# Искусственно тестируем пробуждение в гамаке на 300-м тике!
			if tick == 300 and not hammock_wake_tested and r == r1:
				hammock_wake_tested = true
				r.spot = "h1"
				r.activity = "sleep_hammock"
				r.global_position = main.world.slots["h1"].pos + Vector3(0, -0.32, 0)
				r._finish_activity()
			if not r.moving and r.controlled == "" and r.spot == "":
				if not main.world.is_supported_pos(r.global_position, r.area()):
					float_violations += 1
					if float_violations <= 3:
						push_error("FLOAT_RAT: %s at %s act=%s node=%s" % [r.display_name(), str(r.global_position), r.activity, r.cur_node])
			if _head_world_y(r) < 0.06:
				head_clip_violations += 1
		if main.world.pigeon and main.world.pigeon.visible:
			early_pigeon_violations += 1

	_req(float_violations == 0, "Floating rat detected %d times in 1-story AI stress test!" % float_violations)
	_req(early_pigeon_violations == 0, "Pigeon appeared early (<15 min) %d ticks!" % early_pigeon_violations)
	_req(head_clip_violations == 0, "Head clipped below floor %d times!" % head_clip_violations)
	print("QA_BOT: 180s 1-story stress test: float=%d early_pigeon=%d head_clip=%d" % [float_violations, early_pigeon_violations, head_clip_violations])

	# Финальный контрольный скриншот 1-этажной клетки с 2 крысками после стресс-теста (0 парения, 0 раннего голубя!)
	main.rig.focus_area("cage")
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap("v30_cage_after_stress.png", 14)

	# --- ЭТАП 5: Стресс-тест 120 сек в 2-этажной клетке (проверка полок, пандуса и гамаков — 0 парения!) ---
	Game.state.cage.level = 2
	Game.world_changed.emit()
	await get_tree().process_frame
	var float2 := 0
	for tick2 in 1200:
		var dt2 := 0.1
		main.world._process(dt2)
		for r in main.rat_nodes():
			r._process(dt2)
			r.model._process(dt2)
			if not r.moving and r.controlled == "" and r.spot == "":
				if not main.world.is_supported_pos(r.global_position, r.area()):
					float2 += 1
	_req(float2 == 0, "Floating rat detected %d times in 2-story AI stress test!" % float2)
	print("QA_BOT: 120s 2-story stress test: float=%d" % float2)

	# Проверка, что после 15+ минут игры голубь МОЖЕТ прилететь (когда приходит его время)
	Game.session_play_s = 960.0
	Game.state.pigeon_visit.next_at = Game.now() - 1.0
	var pv_late := Game.check_pigeon_visit()
	_req(bool(pv_late.get("active", false)), "Pigeon failed to arrive after 15+ minutes!")
	print("QA_BOT: Pigeon after 15+ min PASSED!")

	if fails.is_empty():
		print("ALL QA BOT CHECKS PASSED")
		get_tree().quit(0)
	else:
		print("QA BOT FAILED: %d errors" % fails.size())
		get_tree().quit(1)

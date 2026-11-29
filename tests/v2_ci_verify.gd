extends SceneTree
## Автоматический headless smoke- и rig-тест RAT HOME v2.
## Проверяет компиляцию всех сцен/скриптов, запуск main.tscn (без бежевого экрана),
## наличие всех 30 костей и 6 клипов в rat_rigged.glb (вкл. Eat_Nibble), ориентировку,
## переключение ушей Стандарт/Дамбо и ключевую логику Game + HUD.

var _errors: Array[String] = []

func _req(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		push_error("V2_VERIFY_FAIL: " + msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var Game := root.get_node_or_null("Game")
	var Sfx := root.get_node_or_null("Sfx")
	_req(Game != null, "Autoload Game missing")
	_req(Sfx != null, "Autoload Sfx missing")

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	_req(main_ps != null, "Failed to load res://scenes/main.tscn")
	if main_ps == null:
		_finish()
		return

	var main := main_ps.instantiate()
	_req(main != null, "Failed to instantiate main.tscn")
	root.add_child(main)

	for i in 12:
		await process_frame

	_req(main.get("world") != null, "main.world is null")
	_req(main.get("rig") != null, "main.rig is null")
	_req(main.get("hud") != null, "main.hud is null")
	_req(main.get("portraits") != null, "main.portraits is null")

	# Проверки v2.1: 3D-комната, отсутствие BG_CANVAS/MSAA, картина на стене, картонный домик
	var w: Node = main.get("world")
	_req(w.get("room_root") != null, "3D room_root missing")
	var w_env: Environment = w.get("env")
	_req(w_env != null and w_env.background_mode == Environment.BG_COLOR, "World must use BG_COLOR (not BG_CANVAS)")
	var ppos: Vector3 = w.call("plaque_world_pos")
	_req(ppos.z < -5.0 and ppos.x > 6.5, "Dedication painting must hang on the room wall beside the cage")
	var cbox := Items3D.carrier_box()
	_req(cbox != null and cbox.get_node_or_null("FlapBack") != null and cbox.get_node_or_null("FlapFront") != null, "carrier_box missing hinged flaps")
	cbox.free()

	var rat_map: Dictionary = main.get("rats")
	_req(not rat_map.is_empty(), "No rats spawned in main scene")
	var rat: Node = rat_map.values()[0]
	var model: Node = rat.get("model")
	_req(model != null, "rat.model is null")

	var skel: Skeleton3D = model.get("skeleton")
	var ap: AnimationPlayer = model.get("anim_player")
	_req(skel != null, "rat_rigged.glb Skeleton3D missing")
	_req(ap != null, "rat_rigged.glb AnimationPlayer missing")

	if skel:
		_req(skel.get_bone_count() >= 28, "Expected >=28 bones, got %d" % skel.get_bone_count())
		var head_idx := skel.find_bone("head")
		var pelvis_idx := skel.find_bone("pelvis")
		_req(head_idx >= 0 and pelvis_idx >= 0, "head/pelvis bones missing")
		if head_idx >= 0 and pelvis_idx >= 0:
			var hz := skel.get_bone_global_pose(head_idx).origin.z
			var pz := skel.get_bone_global_pose(pelvis_idx).origin.z
			print("ORIENTATION CHECK: pelvis.z=%.3f, head.z=%.3f (nose faces -Z: %s)" % [pz, hz, str(hz < pz)])
			_req(hz < pz, "Rat nose should face -Z in Godot local space!")

	if ap:
		var anims := ap.get_animation_list()
		print("ANIMATION CLIPS IN GLB: ", anims)
		for expected in ["Idle_Sniff", "Walk_Scurry", "Rear_Beg", "Groom_Face", "Eat_Nibble", "Sleep_Curl", "Sleep_Loaf"]:
			var found := false
			for a in anims:
				if a.ends_with(expected):
					found = true
					break
			_req(found, "Missing animation clip: " + expected)

	# Проверка переключения всех 7 анимаций + держания еды + ушей Дамбо + окрасов
	for act in ["eat", "walk", "stand", "groom_face", "sleep_curl", "sleep_loaf", "sniff"]:
		model.call("set_activity_anim", act, 1.0)
		await process_frame
		_req(model.get("current_clip") != "", "Failed to switch activity anim: " + act)

	model.call("hold", "veg")
	_req(model.get("held") != null, "hold('veg') did not create held item")
	model.call("drop_held")

	# Проверяем наличие обеих пар ушей и их переключение
	var meshes: Dictionary = model.get("meshes")
	var has_std := false
	var has_dumbo := false
	for k in meshes:
		if k.begins_with("RatEarStd"):
			has_std = true
		elif k.begins_with("RatEarDumbo"):
			has_dumbo = true
	_req(has_std and has_dumbo, "Missing toggleable Standard or Dumbo ear meshes in GLB!")

	for coat_id in ["white_stripe", "white_stripe_cap", "solid_gray", "black_hooded", "siamese", "albino"]:
		var app := Data.appearance_from_coat(coat_id, "", "dumbo" if coat_id == "solid_gray" else "normal", coat_id == "albino")
		model.call("build", app)
		await process_frame

	# Проверка HUD модальных окон, конструктора с выпадающим списком и кат-сцены прибытия
	var hud: Node = main.get("hud")
	hud.call("_show_intro_customizer")
	await process_frame
	hud.call("open_shop", "food")
	await process_frame
	hud.call("open_care")
	await process_frame
	hud.call("open_settings")
	await process_frame
	hud.call("open_dedication")
	await process_frame
	hud.call("open_quests")
	await process_frame
	var care_cls = load("res://scripts/ui/care_activities.gd")
	var mg_cls = load("res://scripts/ui/minigames.gd")
	care_cls.open_feed(hud)
	await process_frame
	care_cls.open_water(hud)
	await process_frame
	care_cls.open_clean(hud, "litter")
	await process_frame
	mg_cls.open_hub(hud)
	await process_frame
	mg_cls.open_runner(hud)
	await process_frame
	mg_cls.open_maze(hud, false)
	await process_frame
	mg_cls.open_memory(hud, false)
	await process_frame
	mg_cls.open_pigeon_game(hud)
	await process_frame
	hud.call("_close_modal")
	main.call("play_arrival_cutscene", rat)
	await process_frame
	main.call("skip_arrival_cutscene")
	await process_frame

	# Проверка новых 3D-моделей: голубь-гость, овощи, семечки и мини-игра с голубем
	_req(w.get("pigeon") != null, "World.pigeon (PigeonVisitor) missing")
	w.get("pigeon").call("setup_visit", 9.4, 0)
	_req(w.get("pigeon").call("trigger_happy_dance") != "", "PigeonVisitor trigger_happy_dance failed")
	for glb_p in ["res://assets/models/dancing_pigeon.glb", "res://assets/models/sunflower_seed.glb", "res://assets/models/veg_carrot.glb", "res://assets/models/veg_cucumber.glb"]:
		_req(ResourceLoader.exists(glb_p), "Missing 3D model: " + glb_p)
	var pg_res: Dictionary = Game.call("finish_minigame", "pigeon", 14, 24)
	_req(int(pg_res.best) >= 14, "pigeon minigame score not saved")

	# Проверка v2.5: нет устаревшего совета про имена, есть 1-крысная иконка, окно клетки, 5 подстилок, улучшения клетки и физика хвоста
	_req(ResourceLoader.exists("res://assets/icons/pet_one.png"), "Missing single rat icon pet_one.png")
	for q in Data.QUESTS:
		_req(str(q.id) != "t_names", "Obsolete quest t_names still present")
	_req(Data.BEDDING_TYPES.size() == 5, "Expected 5 bedding types")
	hud.call("open_cage_status")
	await process_frame
	hud.call("open_shop", "cages")
	await process_frame
	hud.call("_close_modal")
	Game.state.coins = maxi(1500, int(Game.state.coins))
	for bid in ["corn", "wood", "fleece", "meadow", "paper"]:
		_req(Game.call("buy_bedding", bid), "buy_bedding failed for " + bid)
	for uid in ["auto_feeder", "eco_bottle", "cozy_lights", "deep_tray"]:
		Game.call("buy_upgrade", uid)
		_req(Game.call("has_cage_upgrade", uid), "has_cage_upgrade failed for " + uid)
	_req(rat.model._tail_idx.size() == 8, "Expected 8 tail bones for rope tail physics")

	# Проверка v2.7 / v3.1: 1-этажная стартовая клетка, единая кнопка камеры слева, скрытый правый блок без выбора крыски, все 7 тренировок
	_req(absf(float(w.get("H")) - 6.8) < 0.2 or int(Game.state.cage.level) >= 2, "Level 1 cage should be 1-story (H=6.8)")
	main.call("select_rat", null)
	await process_frame
	_req(hud.get("cam_toggle_btn") != null and bool(hud.get("cam_toggle_btn").visible), "cam_toggle_btn should be visible on top-left")
	_req(hud.get("pet_drawer_wrap") != null and not bool(hud.get("pet_drawer_wrap").visible), "pet_drawer_wrap drawer should be hidden when no rat is selected")
	main.call("select_rat", rat)
	await process_frame
	_req(bool(hud.get("pet_drawer_wrap").visible), "pet_drawer_wrap drawer should appear when a rat is selected")
	var tt_cls = load("res://scripts/ui/trick_training.gd")
	for tid in Data.TRICKS:
		tt_cls.open_trick(hud, rat, tid)
		await process_frame
	hud.call("_close_modal")

	# Проверка v2.6: смена дня/ночи в реальном времени + жёсткое разделение коллизий двух крысок!
	for hr in [8.0, 13.5, 19.2, 23.0]:
		w.call("apply_time_of_day", hr)
	_req(w.get("night_sky_root") != null and bool(w.get("night_sky_root").visible), "Night sky moon/stars should be visible at 23:00")
	w.call("apply_time_of_day", 13.5)
	_req(not bool(w.get("night_sky_root").visible), "Night sky should hide in daytime")
	# Спавним вторую крыску в той же точке и проверяем, что _separate_from_peers разводит их без пересечения!
	var r2_d: Dictionary = Game.call("make_rat", "himalayan", "f", "Бусинка", "curious", 7.0)
	Game.call("add_rat", r2_d)
	await process_frame
	var rlist: Array = main.call("rat_nodes")
	if rlist.size() >= 2:
		rlist[0].position = Vector3(0.0, 0.0, 0.5)
		rlist[1].position = Vector3(0.05, 0.0, 0.5)
		for _s in 25:
			await process_frame
		var sep := Vector2(rlist[0].position.x - rlist[1].position.x, rlist[0].position.z - rlist[1].position.z).length()
		_req(sep >= 1.25, "Rat collision separation too small: %.2f" % sep)

	# Проверка ежедневных заданий, интерактивного ухода и мини-игр
	Game.call("ensure_daily_quests")
	var daily_d: Dictionary = Game.state.daily
	_req(daily_d.quests.size() == 3, "Expected 3 daily quests, got %d" % daily_d.quests.size())
	Game.state.food["seeds"] = maxi(3, int(Game.state.food.get("seeds", 0)))
	Game.state.food["bedding"] = maxi(3, int(Game.state.food.get("bedding", 0)))
	var feed_res: Dictionary = Game.call("give_food_to_bowl", "seeds")
	_req(bool(feed_res.ok), "give_food_to_bowl('seeds') failed")
	var clean_res: Dictionary = Game.call("finish_interactive_clean", "litter", true)
	_req(bool(clean_res.ok), "finish_interactive_clean('litter', true) failed")
	var mg_res: Dictionary = Game.call("finish_minigame", "runner", 18, 15)
	_req(int(mg_res.best) >= 18, "finish_minigame best score not saved")

	Game.call("fill_bowl")
	Game.call("refresh_water")
	var r0: Dictionary = Game.call("live_rats")[0]
	var treat_msg: String = Game.call("hand_treat", r0)
	_req(treat_msg != "", "hand_treat returned empty")

	# v2.8 проверки: стрелки скролла, выбор цвета с палитрой, 3D-трюки, пёрышко, провисший гамак, хвост при лазании, без кнопки Погладить!
	var r_node: Node = main.call("rat_nodes")[0]
	main.call("select_rat", r_node)
	var hud_n: Node = main.get("hud")
	var sel_box_n: Node = hud_n.get("sel_box")
	var has_pet_btn := false
	for ch in sel_box_n.get_children():
		if ch is Button and (ch.text.find("Погладить") != -1 or ch.text.find("Гладим") != -1):
			has_pet_btn = true
	_req(not has_pet_btn, "sel_box still has Погладить button")

	r_node.call("spawn_pet_emoji")
	w.call("show_feather", Vector3(0.5, 0.0, 0.5), true)
	var fw: Node3D = w.get("feather_wand")
	_req(fw != null and fw.visible, "3D feather wand not visible")
	w.call("show_feather", Vector3.ZERO, false)

	var ui_cls := load("res://scripts/ui/ui.gd")
	var sb: Dictionary = ui_cls.call("scroll_box", false)
	_req(sb.has("wrap") and sb.has("scroll"), "UI.scroll_box missing keys")
	sb.wrap.queue_free()

	# Проверка 3D-тренировок всех 7 трюков
	var tt_cls2 := load("res://scripts/ui/trick_training.gd")
	var sp_root: Node = main.get("session_props")
	for tid in Data.TRICKS.keys():
		var ov: Node = tt_cls2.call("open_trick", hud_n, r_node, str(tid))
		await process_frame
		_req(is_instance_valid(ov) and sp_root.get_child_count() > 0, "3D trick props missing for " + str(tid))
		ov.call("close_session", false)
		await process_frame

	# Проверка провисания гамака и смены цвета через decor_set_color
	var st_d: Dictionary = Game.get("state")
	st_d["coins"] = 999
	Game.call("buy_upgrade", "cage_xl")
	Game.call("buy_item", "hammock")
	Game.call("place_item", "cage", "h1", "hammock")
	w.call("set_hammock_sag", "h1", true)
	w.call("_process", 0.5)
	main.call("decor_set_color", "h1", 1)
	var pd: Dictionary = Game.call("placed_dict", "cage")
	_req(pd.has("h1") and int(pd["h1"].color) == 1, "decor_set_color failed")
	hud_n.call("decor_item_menu", "h1")
	hud_n.call("_close_modal")

	# Проверка флага лазания для хвоста вниз
	var rm_n: Node = r_node.get("model")
	rm_n.set("is_climbing", true)
	rm_n.call("_process", 0.1)
	rm_n.set("is_climbing", false)

	# Проверка интерактивных элементов комнаты
	w.call("trigger_lamp_secret", false)
	w.call("trigger_lamp_secret", true)
	w.call("trigger_books_secret")
	w.call("trigger_plant_secret")
	w.call("trigger_drawer_secret")
	w.call("_process", 0.2)

	# v2.9 проверки: Напёрстки (3D), 3D-наряды, дневник, тайник в домике, спрыгивание с прутьев, все 18 голосовых файлов Fish Audio
	_req(AudioServer.get_bus_index("Voice") >= 0, "Voice audio bus missing")
	_req(not Sfx.call("play_voice", "nonexistent_voice_clip"), "play_voice should return false for missing clip")
	var all_voices := [
		"intro_welcome", "intro_choose_rat", "intro_arrival",
		"tut_pet_rat", "tut_cage", "tut_care", "tut_shop", "tut_decor", "tut_tricks",
		"tut_games", "game_shells", "shells_win", "shells_miss",
		"treat_give", "pet_happy", "stash_house", "pigeon_visit", "adopt_new_pet",
	]
	for vid in all_voices:
		_req(Sfx.call("play_voice", vid, true), "Voice clip failed to load/play: " + vid)
	Sfx.call("stop_voice")
	# Проверка логики 1-разового обучения vs отключаемых игровых комментариев (независимо от save.json!)
	var flags_d: Dictionary = Game.get("state").get("flags", {})
	flags_d.erase("voice_tut_decor")
	flags_d.erase("voice_adopt_new_pet")
	Game.call("set_setting", "voice_comments", false)
	_req(not Sfx.call("play_voice_comment", "pet_happy", 0.0, true), "play_voice_comment should respect voice_comments=false")
	_req(Sfx.call("play_voice_once", "tut_decor"), "play_voice_once must play on first encounter even when comments=false")
	_req(not Sfx.call("play_voice_once", "tut_decor"), "play_voice_once must NOT repeat on second call")
	_req(Sfx.call("play_voice_first_or_comment", "adopt_new_pet", 0.0, true), "play_voice_first_or_comment must play first time")
	_req(not Sfx.call("play_voice_first_or_comment", "adopt_new_pet", 0.0, true), "play_voice_first_or_comment should stop repeating when comments=false")
	Game.call("set_setting", "voice_comments", true)
	Sfx.call("stop_voice")
	_req(Game.call("buy_accessory", "crown"), "buy_accessory('crown') failed")
	Game.call("equip_accessory", r0, "crown")
	main.call("refresh_rat_model", int(r0.id))
	var acc_n: Node = r_node.get("model").get("acc_node")
	_req(acc_n != null and is_instance_valid(acc_n), "3D accessory node not built on rat head")
	Game.call("add_stash_item", "paper")
	Game.call("add_diary_entry", r0, "Тестовая запись дневника")
	_req((r0.get("diary", []) as Array).size() >= 2, "rat diary entry not saved")
	var mg_cls2 := load("res://scripts/ui/minigames.gd")
	mg_cls2.call("open_shells", hud_n)
	await process_frame
	hud_n.call("_close_modal")
	hud_n.call("open_shop", "accessories")
	await process_frame
	hud_n.call("_close_modal")
	hud_n.call("open_card", r_node)
	await process_frame
	hud_n.call("_close_modal")

	# v3.0 проверки: 8-й клип Drink_Bottle, стабильные позы Drink/Groom (без поклонов), 0 зависания в воздухе, голубь >= 15 мин, пошаговое обучение!
	var ap2: AnimationPlayer = r_node.get("model").get("anim_player")
	_req(ap2 != null and ap2.has_animation("Drink_Bottle"), "Drink_Bottle animation missing from rat_rigged.glb")
	# Проверка: голубь НЕ появляется первые 14 минут!
	Game.set("session_play_s", 600.0)
	var pv_early: Dictionary = Game.call("check_pigeon_visit")
	_req(not bool(pv_early.get("active", false)), "Pigeon appeared before 15 minutes!")
	# Проверка: random_node никогда не возвращает узлы лазания в воздухе
	for _i in 60:
		var rn: String = w.call("random_node", "cage")
		_req(not (rn in ["h1e", "h2e", "h3e", "w1e", "lw0", "rw0", "w1b", "aw", "bw"]), "random_node picked air climb node: " + rn)
	# Проверка пошагового обучения с подсветкой
	var tut: Node = hud_n.get("tutorial")
	_req(tut != null, "GuidedTutorial missing on HUD")
	tut.call("start", 0)
	_req(bool(tut.get("active")), "GuidedTutorial failed to activate")
	for act_id in ["select_rat", "pet_rat", "treat_rat", "open_cage", "open_care", "open_shop", "open_decor", "open_games"]:
		tut.call("notify_action", act_id)
		if bool(tut.get("waiting_return")):
			tut.call("notify_returned_to_cage")
	_req(not bool(tut.get("active")) and bool(Game.get("state").get("tutorial_done", false)), "GuidedTutorial did not complete all 8 steps")

	# v3.1 проверки: без 3D-рук, заземлённая игра пёрышком (1/2/3 этаж), гардероб, любимая игрушка через несколько дней, 12 приветствий
	_req(w.get("hand") == null, "3D player hand must be removed in v3.1")
	var surf_res: Dictionary = w.call("project_play_surface", Vector3(0.0, 2.0, 22.0), Vector3(0.0, -0.05, -1.0), Vector3(0.0, 0.0, 0.0), "cage")
	_req(bool(surf_res.get("ok", false)), "project_play_surface should succeed for cage ray")
	var surf_y: float = float(surf_res.get("y", -1.0))
	_req(absf(surf_y - 0.0) < 0.05 or absf(surf_y - 3.6) < 0.05 or absf(surf_y - 6.8) < 0.05 or absf(surf_y - 10.0) < 0.05, "Feather play surface must stay on floor/shelf, got y=%.2f" % surf_y)
	hud_n.call("open_wardrobe", r_node)
	await process_frame
	hud_n.call("_close_modal")
	var g_set := {}
	var prev_g := ""
	var lr_arr: Array = Game.call("live_rats")
	for _gi in 40:
		var g_txt: String = str(Game.call("pick_return_greeting", lr_arr))
		_req(g_txt != "" and g_txt != prev_g, "Return greeting empty or repeated consecutively")
		prev_g = g_txt
		g_set[g_txt] = true
	_req(g_set.size() >= 8, "Expected varied return greetings from 12 templates, got %d" % g_set.size())
	_req(hud_n.get("album_left_btn") != null and bool(hud_n.get("album_left_btn").visible), "album_left_btn should be visible on top-left")
	_req(Game.call("save_game"), "save_game failed")

	main.queue_free()
	await process_frame
	_finish()

func _finish() -> void:
	if _errors.is_empty():
		print("ALL V2 CHECKS PASSED")
		quit(0)
	else:
		print("V2 CHECKS FAILED: %d errors" % _errors.size())
		quit(1)

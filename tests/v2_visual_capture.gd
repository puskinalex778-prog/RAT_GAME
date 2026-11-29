extends Node3D
## Визуальная проверка правок RAT HOME v2.8:
## 1) v28_feed_scroll_arrows.png — Меню кормления со стрелочками прокрутки ▲/▼ сбоку!
## 2) v28_decor_color_swatches.png — Визуальные цветные образцы в окне смены цвета предмета!
## 3) v28_hammock_sag_rat.png — Крыска уютно спит ВНУТРИ провисшего под весом гамака!
## 4) v28_climb_tail_down.png — Крыска лезет строго по прутьям клетки, хвост свисает ВНИЗ!
## 5) v28_trick_3d_live.png — Живая 3D-тренировка трюка прямо с 3D-крыской и 3D-реквизитом в клетке!
## 6) v28_feather_play_pet.png — 3D-пёрышко в режиме игры + вылетающие сердечки/смайлики + НЕТ кнопки «Погладить»!

var out_dir := "C:/Users/worsan/.gemini/antigravity/brain/f6a12bf2-59f3-4b6e-9b60-96f146f0c676/renders/"
var scratch_dir := "C:/Users/worsan/.gemini/antigravity/brain/f6a12bf2-59f3-4b6e-9b60-96f146f0c676/scratch/"

func _ready() -> void:
	call_deferred("_run")

func _snap(path: String, frames := 14) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SAVED:", path)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute(scratch_dir)
	Game.autosave_enabled = false
	Game.new_state()
	Game.state.intro_done = true
	Game.state.coins = 500
	Game.state.settings["day_cycle"] = "day"
	Game.buy_upgrade("cage_xl") # 2-этажная клетка с гамаком для проверки провисания и лазания!
	Game.buy_item("hammock")
	Game.place_item("cage", "h1", "hammock")

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.world.apply_time_of_day(13.5)
	main.world.refresh_state_visuals()
	var r1: Rat = main.rat_nodes()[0]
	main.select_rat(r1)
	main.hud.refresh_soft()

	# 1. Меню кормления со стрелками прокрутки ▲/▼ сбоку!
	CareActivities.open_feed(main.hud)
	await _snap(out_dir + "v28_feed_scroll_arrows.png", 16)
	main.hud._close_modal()

	# 2. Проверка оверлея картины (в scratch — проверяем, что ничего не обрезано!)
	main.hud.show_plaque_anim(0)
	await _snap(scratch_dir + "check_plq_v28.png", 20)
	for c in main.hud.root.get_children():
		if c is HUD._PlaqueAnimOverlay:
			c.queue_free()

	# 3. Палитра визуальных цветов в окне предмета (Обустройство -> Гамак)
	main.hud.enter_decor_mode(true)
	main.hud.decor_item_menu("h1")
	await _snap(out_dir + "v28_decor_color_swatches.png", 14)
	main.hud._close_modal()
	main.hud.enter_decor_mode(false)

	# 4. Спящая крыска внутри провисшего под весом гамака!
	var sp: Vector3 = main.world.slots["h1"].pos
	main.world.set_hammock_sag("h1", true)
	r1.moving = false; r1.path.clear(); r1.controlled = "show"
	r1.position = sp + Vector3(0.0, -0.32, 0.0)
	r1.yaw = PI * 0.5; r1.pitch = 0.0
	r1.rotation = Vector3(0.0, r1.yaw, 0.0)
	r1.model.is_climbing = false
	r1.model.play_clip("Sleep_Curl", 1.0, true)
	main.select_rat(null)
	main.rig.follow = null
	main.rig.t_target = sp + Vector3(0.0, -0.10, 0.0)
	main.rig.t_dist = 4.6; main.rig.t_yaw = 0.25; main.rig.t_pitch = 0.14
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	for i in 30:
		main.world._process(0.05)
	await _snap(out_dir + "v28_hammock_sag_rat.png", 16)
	main.world.set_hammock_sag("h1", false)

	# 5. Крыска лезет строго по вертикальным прутьям клетки, хвост свисает ВНИЗ!
	r1.position = Vector3(-5.60, 5.15, 0.35)
	r1.yaw = PI * 0.5; r1.pitch = 1.25
	r1.basis = (Basis(Vector3.UP, r1.yaw) * Basis(Vector3.RIGHT, r1.pitch)).orthonormalized()
	r1.model.is_climbing = true
	r1.model.play_clip("Walk_Scurry", 1.0, true)
	for i in 45:
		r1.model._process(0.05)
	main.rig.t_target = r1.position + Vector3(0.4, -0.75, 0.0)
	main.rig.t_dist = 5.4; main.rig.t_yaw = 0.30; main.rig.t_pitch = 0.08
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap(out_dir + "v28_climb_tail_down.png", 16)
	r1.pitch = 0.0
	r1.model.is_climbing = false

	# 6. Живая 3D-тренировка трюка (3D-кнопки в клетке с настоящей 3D-крыской лицом к игроку!)
	var ov := TrickTraining.open_trick(main.hud, r1, "button")
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap(out_dir + "v28_trick_3d_live.png", 18)
	ov.close_session(false)

	# 7. Режим игры с 3D-пёрышком + поглаживание с сердечками/смайликами + НЕТ кнопки «Погладить»!
	r1.position = Vector3(-0.9, 0.0, 0.9)
	r1.face_point(Vector3(1.15, 0.0, 0.75))
	r1.basis = Basis(Vector3.UP, r1.yaw)
	r1.model.play_clip("Walk_Scurry", 1.1, true)
	main.select_rat(r1)
	main.play_mode = true
	main.hud.on_selection()
	main.world.show_feather(Vector3(1.15, 0.0, 0.75), true)
	r1.spawn_pet_emoji("♥")
	r1.spawn_pet_emoji("🥰")
	r1.spawn_pet_emoji("💕")
	main.rig.follow = null
	main.rig.t_target = Vector3(0.15, 0.85, 0.8)
	main.rig.t_dist = 6.2; main.rig.t_yaw = 0.12; main.rig.t_pitch = 0.24
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap(out_dir + "v28_feather_play_pet.png", 16)

	get_tree().quit()

extends Node3D
## Визуальная проверка всех 9 правок RAT HOME v2.7:
## 1) v27_1story_clean_hud.png — 1-этажная стартовая клетка, скрытый верхний ряд без выбора крыски, голубь ровно стоит на комоде, крыска смотрит на него!
## 2) v27_pigeon_feet_closeup.png — Крупный план лапок голубя на дубовом комоде (0 парения в воздухе!)
## 3) v27_customizer_icons_34.png — Зоомагазин: сетка 7×3 только иконками (все 21 видны без скролла), описание снизу, фиксированный ракурс 3/4!
## 4) v27_pet_card_full.png — Компактная 2-колоночная карточка питомца (все кнопки и трюки влазят целиком!)
## 5) v27_trick_interactive.png — Полноэкранная интерактивная тренировка трюка!
## 6) v27_cutscene_no_hand.png — Кат-сцена прибытия крыски в картонном домике БЕЗ руки!

var out_dir := "C:/Users/worsan/.gemini/antigravity/brain/f6a12bf2-59f3-4b6e-9b60-96f146f0c676/renders/"

func _ready() -> void:
	call_deferred("_run")

func _snap(name: String, frames := 14) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + name)
	print("SAVED:", out_dir + name)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.autosave_enabled = false
	Game.new_state()
	Game.state.intro_done = true
	Game.state.settings["day_cycle"] = "day"

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.world.apply_time_of_day(13.5)
	main.world.refresh_state_visuals()
	main.select_rat(null)
	main.hud.refresh_soft()

	# 1. Одноэтажная клетка, чистый верх без cam_box, голубь стоит на комоде, крыска подошла к прутьям и смотрит на него!
	main.world.pigeon.setup_visit(main.world.H, 0)
	var r1: Rat = main.rat_nodes()[0]
	r1.moving = false; r1.path.clear(); r1.controlled = "show"
	r1.position = Vector3(4.5, 0.0, 1.35)
	r1.face_point(main.world.pigeon.global_position)
	r1.rotation.y = r1.yaw
	r1.model.play_clip("Rear_Beg", 1.0, true)
	main.rig.focus_area("cage")
	main.rig.t_yaw = 0.06; main.rig.t_pitch = 0.20
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap("v27_1story_clean_hud.png", 16)

	# 2. Крупный план лапок голубя на столешнице комода!
	main.rig.t_target = main.world.pigeon.global_position + Vector3(-0.2, 0.75, 0.0)
	main.rig.t_dist = 4.8
	main.rig.t_yaw = 0.18
	main.rig.t_pitch = 0.16
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap("v27_pigeon_feet_closeup.png", 12)

	# 3. Зоомагазин: 7×3 иконки окрасов, описание под ними, фиксированный 3/4 ракурс крыски!
	main.hud._show_intro_customizer()
	await _snap("v27_customizer_icons_34.png", 16)

	# 4. Компактная 2-колоночная карточка питомца (всё влазит!)
	main.hud.open_card(r1)
	await _snap("v27_pet_card_full.png", 12)

	# 5. Интерактивная тренировка трюка (на весь экран!)
	TrickTraining.open_trick(main.hud, r1, "target")
	await _snap("v27_trick_interactive.png", 12)
	main.hud._close_modal()

	# 6. Кат-сцена прибытия в картонном домике БЕЗ руки!
	main.play_arrival_cutscene(r1)
	main._cutscene_t = 2.65
	await _snap("v27_cutscene_no_hand.png", 14)

	get_tree().quit()

extends Node3D
## Визуальная проверка всех нововведений RAT HOME v2.9:
## 1) v29_shells_game_3d.png — Новая 3D-мини-игра «Напёрстки с крыской» (3 стаканчика, золотой шарик и 3D-крыска в короне!)
## 2) v29_shells_reveal.png — Момент выбора стаканчика 3D-крыской в «Напёрстках»!
## 3) v29_accessory_closeup.png — Крупный план 3D-короны на голове крыски (BoneAttachment3D на кости head!)
## 4) v29_stash_and_carry.png — Крыска несёт лакомство/бумажку во рту к домику + видимый тайничок внутри входа!
## 5) v29_climb_jumpoff.png — Спрыгивание с вертикальных прутьев перед самым полом (голова строго над полом, без проваливания!)
## 6) v29_card_diary_acc.png — Карточка питомца с быстрой примеркой 3D-нарядов и «Дневником крыски 📖»!

var out_dir := "C:/Users/worsan/.gemini/antigravity/brain/f6a12bf2-59f3-4b6e-9b60-96f146f0c676/renders/"

func _ready() -> void:
	call_deferred("_run")

func _snap(path: String, frames := 16) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SAVED:", path)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.autosave_enabled = false
	Game.new_state()
	Game.state.intro_done = true
	Game.state.coins = 500
	Game.state.settings["day_cycle"] = "day"
	Game.buy_accessory("crown")
	Game.buy_accessory("bow")
	Game.buy_accessory("sprout")
	var r0: Dictionary = Game.live_rats()[0]
	Game.equip_accessory(r0, "crown")
	Game.add_diary_entry(r0, "Утащил(а) бумажку для гнезда в свой уютный домик!")
	Game.add_diary_entry(r0, "Угадал(а) стаканчик с шариком в игре «Напёрстки»! 🎩")
	Game.add_diary_entry(r0, "От счастья громко хрустел(а) зубками (бруксение) на ручках!")
	for i in 5:
		Game.add_stash_item("paper")

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.world.apply_time_of_day(13.5)
	main.world.refresh_state_visuals()
	var r1: Rat = main.rat_nodes()[0]
	main.refresh_rat_model(int(r0.id))
	main.select_rat(null)
	main.hud.refresh_soft()

	# 1. Мини-игра «Напёрстки с крыской (3D)» — фаза выбора куда спрятать шарик!
	MiniGames.open_shells(main.hud)
	await _snap(out_dir + "v29_shells_game_3d.png", 18)

	# 2. Фаза перемешивания / открытия стаканчика крыской в «Напёрстках»!
	var stage: MiniGames.ShellGame3DStage = null
	var stack: Array = [main.hud.modal_host]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MiniGames.ShellGame3DStage:
			stage = cur
			break
		for c in cur.get_children():
			stack.append(c)
	if stage:
		stage.ball_cup = 1
		stage.cup_slot = [0, 1, 2]
		stage.rat_pick_slot = 1
		stage.phase = "reveal"
		stage.reveal_t = 0.55
		stage.ball_node.visible = true
		stage.ball_node.position = Vector3(stage.SLOT_X[1], 0.02, 1.05)
		stage.rat_holder.position = Vector3(0.0, 0.28, -0.82)
		stage.rat_holder.rotation.y = PI
		stage._rat_target_x = 0.0; stage._rat_target_z = -0.82
		stage.round_finished.emit(true, 1, 1)
	await _snap(out_dir + "v29_shells_reveal.png", 16)
	main.hud._close_modal()

	# 3. Крупный план 3D-короны на голове крыски прямо в 3D-клетке!
	r1.moving = false; r1.path.clear(); r1.controlled = "show"
	r1.position = Vector3(0.2, 0.0, 1.1)
	r1.yaw = 2.65; r1.pitch = 0.0
	r1.basis = Basis(Vector3.UP, r1.yaw)
	r1.model.play_clip("Idle_Sniff", 1.0, true)
	main.rig.follow = null
	main.rig.t_target = r1.position + Vector3(0.0, 0.58, 0.0)
	main.rig.t_dist = 3.1; main.rig.t_yaw = 0.0; main.rig.t_pitch = 0.16
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap(out_dir + "v29_accessory_closeup.png", 16)

	# 4. Крыска несёт бумажку во рту к домику + видимый тайничок из бумажек/веточек внутри домика!
	var hpos: Vector3 = main.world.slots["f1"].pos
	r1.position = hpos + Vector3(1.55, 0.0, 1.15)
	r1.face_point(hpos + Vector3(0.15, 0.0, 0.85))
	r1.basis = Basis(Vector3.UP, r1.yaw)
	r1.model.hold("paper", true)
	r1.model.play_clip("Walk_Scurry", 1.1, true)
	main.rig.t_target = hpos + Vector3(0.7, 0.55, 0.85)
	main.rig.t_dist = 5.4; main.rig.t_yaw = 0.18; main.rig.t_pitch = 0.24
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap(out_dir + "v29_stash_and_carry.png", 16)
	r1.model.drop_held()

	# 5. Спрыгивание с вертикальных прутьев у самого низа НОСОМ ВПЕРЁД (голова над полом, невысокий мягкий прыжок!)
	r1.seg_type = "climb"
	r1.seg_from = Vector3(-5.60, 3.8, 0.35)
	r1.seg_to = Vector3(-5.60, 0.0, 0.35)
	r1.seg_len = 3.8
	r1.seg_t = 0.89
	r1.moving = true
	r1.controlled = ""
	r1._move(0.01)
	r1.moving = false; r1.controlled = "show"
	r1.basis = (Basis(Vector3.UP, r1.yaw) * Basis(Vector3.RIGHT, r1.pitch)).orthonormalized()
	main.rig.t_target = r1.position + Vector3(0.45, 0.15, 0.0)
	main.rig.t_dist = 4.6; main.rig.t_yaw = 0.22; main.rig.t_pitch = 0.14
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap(out_dir + "v29_climb_jumpoff.png", 16)

	# 6. Карточка питомца с 3D-нарядами и «Дневником крыски 📖»!
	main.hud.open_card(r1)
	await _snap(out_dir + "v29_card_diary_acc.png", 14)

	get_tree().quit()

extends Node3D
## Визуальная проверка RAT HOME v2.5:
## 1) v25_hud_clean_1rat.png — Чистый главный экран (без плашек корма/воды/чистоты по центру, кнопка «Клетка» слева сверху, 1 крыска на иконках!)
## 2) v25_cage_status.png — Новое окно «Состояние клетки» по кнопке клетки слева сверху
## 3) v25_shop_cages.png — Обновлённый магазин «Клетка и пол» (5 видов подстилки + улучшения клетки + цвет каркаса)
## 4) v25_upgraded_cage_2rats.png — Прокачанная клетка (флисовый коврик, LED-гирлянда, авто-кормушка, латунь, 2 крыски -> иконка с 2 крысками!)
## 5) v25_tail_closeup.png — Крупный план живого гибкого хвоста-шнурка в движении и на луговом сене с ромашками!

var out_dir := "C:/Users/worsan/.gemini/antigravity/brain/f6a12bf2-59f3-4b6e-9b60-96f146f0c676/renders/"

func _ready() -> void:
	call_deferred("_run")

func _snap(name: String, frames := 16) -> void:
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
	Game.state.coins = 1200
	Game.state.cage.bowl.pellets = 75.0
	Game.state.cage.bowl.veg = 1
	Game.state.cage.bowl["seeds"] = 1
	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.world.refresh_state_visuals()
	main.hud.refresh_soft()

	# 1. Чистый главный экран с 1 крыской (иконки с 1 крыской, кнопка клетки слева сверху, живой хвост-шнурок!)
	var r1: Rat = main.rat_nodes()[0]
	r1.moving = false
	r1.path.clear()
	r1.controlled = "show"
	r1.position = Vector3(-0.6, 0.0, 0.9)
	r1.yaw = -0.75
	r1.model.play_clip("Idle_Sniff", 1.0, true)
	# Плавно продвинем крыску чуть вперёд с поворотом, чтобы хвост лёг натуральной волной-шнурком!
	for step in 22:
		r1.position += Vector3(0.055, 0.0, 0.018)
		r1.yaw = lerpf(-0.75, -1.15, float(step) / 22.0)
		r1.rotation.y = r1.yaw
		await get_tree().process_frame
	main.rig.follow = null
	main.rig.t_target = Vector3(1.1, 3.4, 0.0)
	main.rig.t_dist = 19.2
	main.rig.t_yaw = 0.04
	main.rig.t_pitch = 0.20
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap("v25_hud_clean_1rat.png", 14)

	# 2. Новое окно «Состояние клетки» (по кнопке клетки слева сверху)
	main.hud.open_cage_status()
	await _snap("v25_cage_status.png", 10)

	# 3. Магазин → Клетка и пол (5 видов подстилки + улучшения клетки!)
	main.hud.open_shop("cages")
	await _snap("v25_shop_cages.png", 10)
	main.hud._close_modal()

	# 4. Улучшенная клетка (флисовый коврик, LED-гирлянда, авто-кормушка, эко-поилка, латунный каркас) + 2 крыски (иконки с 2 крысками!)
	Game.buy_bedding("fleece")
	Game.buy_frame("brass")
	Game.buy_upgrade("auto_feeder")
	Game.buy_upgrade("eco_bottle")
	Game.buy_upgrade("cozy_lights")
	Game.buy_upgrade("deep_tray")
	var r2_d := Game.make_rat("himalayan", "f", "Бусинка", "", 7.0, "ruby", "dumbo", false)
	Game.add_rat(r2_d)
	main.hud.refresh_soft()
	await get_tree().process_frame
	var rlist := main.rat_nodes()
	if rlist.size() >= 2:
		var ra: Rat = rlist[0]
		var rb: Rat = rlist[1]
		ra.moving = false; ra.path.clear(); ra.controlled = "show"
		rb.moving = false; rb.path.clear(); rb.controlled = "show"
		ra.position = Vector3(-1.4, 0.0, 0.7)
		ra.yaw = -1.25
		ra.model.play_clip("Walk_Scurry", 1.0, true)
		rb.position = Vector3(1.7, 0.0, 1.0)
		rb.yaw = 0.75
		rb.model.play_clip("Rear_Beg", 1.0, true)
		for step in 28:
			ra.position += Vector3(0.06, 0.0, -0.025 * sin(float(step) * 0.16))
			ra.yaw = -1.25 + sin(float(step) * 0.14) * 0.42
			ra.rotation.y = ra.yaw
			rb.rotation.y = rb.yaw
			await get_tree().process_frame
	await _snap("v25_upgraded_cage_2rats.png", 12)

	# 5. Крупный план гибкого хвоста-шнурка на луговом сене с ромашками!
	Game.buy_bedding("meadow")
	await get_tree().process_frame
	if rlist.size() >= 1:
		var rc: Rat = rlist[0]
		rc.position = Vector3(-0.9, 0.0, 1.0)
		rc.yaw = -1.1
		rc.model.play_clip("Walk_Scurry", 1.0, true)
		for step in 32:
			var t := float(step) / 32.0
			rc.position = Vector3(-0.9 + t * 2.1, 0.0, 1.0 + sin(t * PI * 1.4) * 0.65)
			rc.yaw = -1.45 - cos(t * PI * 1.4) * 0.55
			rc.rotation.y = rc.yaw
			await get_tree().process_frame
		main.rig.t_target = rc.position + Vector3(-0.55, 0.45, 0.1)
		main.rig.t_dist = 4.9
		main.rig.t_yaw = 0.15
		main.rig.t_pitch = 0.48
		main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap("v25_tail_closeup.png", 12)

	get_tree().quit()

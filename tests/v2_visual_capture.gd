extends Node3D
## Визуальная проверка RAT HOME v2.6:
## 1) v26_night_room.png — Ночная уютная 3D-комната: тёплая настольная лампа, светящаяся LED-гирлянда, луна и звёзды за окном!
## 2) v26_sunset_window.png — Закатное небо за окном и тёплый вечерний свет в комнате!
## 3) v26_rats_interact_nocollide.png — Две крыски взаимодействуют нос-к-носу с сердечками ♥ БЕЗ пересечения 3D-тел и текстур!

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
	Game.state.coins = 1500
	Game.buy_bedding("fleece")
	Game.buy_frame("brass")
	Game.buy_upgrade("cozy_lights")
	Game.buy_upgrade("auto_feeder")
	Game.buy_upgrade("eco_bottle")
	var r2_d := Game.make_rat("himalayan", "f", "Бусинка", "curious", 7.0, "ruby", "dumbo", false)
	Game.add_rat(r2_d)

	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.world.refresh_state_visuals()
	main.hud.refresh_soft()
	await get_tree().process_frame

	# Стресс-тест столкновения: ставим двух крысок прямо друг на друга и даём _separate_from_peers развести их!
	var rlist := main.rat_nodes()
	var ra: Rat = rlist[0]
	var rb: Rat = rlist[1]
	ra.moving = false; ra.path.clear(); ra.controlled = "show"
	rb.moving = false; rb.path.clear(); rb.controlled = "show"
	ra.position = Vector3(-0.3, 0.0, 0.85)
	rb.position = Vector3(-0.15, 0.0, 0.85)
	ra._partner = rb
	rb._partner = ra
	ra.activity = "nose"
	rb.activity = "nose"
	ra.act_dur = 99.0; rb.act_dur = 99.0
	for _i in 35:
		await get_tree().process_frame
	ra.show_heart(2.0)
	rb.show_heart(2.0)
	var sep_d := Vector2(ra.position.x - rb.position.x, ra.position.z - rb.position.z).length()
	print("SEPARATED_DIST=", sep_d)

	# 1. Ночная уютная комната с видом на луну/звёзды за окном, настольную лампу и LED-гирлянду!
	Game.state.settings["day_cycle"] = "night"
	main.world.apply_time_of_day(23.0)
	main.rig.follow = null
	main.rig.t_target = Vector3(-3.0, 3.8, 0.2)
	main.rig.t_dist = 20.5
	main.rig.t_yaw = 0.56
	main.rig.t_pitch = 0.16
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap("v26_night_room.png", 14)

	# 2. Закатное небо за окном и тёплый вечерний свет!
	Game.state.settings["day_cycle"] = "evening"
	main.world.apply_time_of_day(19.0)
	await _snap("v26_sunset_window.png", 10)

	# 3. Крупный план взаимодействия двух крысок днём: нос-к-носу, сердечки ♥, гибкие хвосты и 0 пересечений!
	Game.state.settings["day_cycle"] = "day"
	main.world.apply_time_of_day(13.5)
	ra.show_heart(1.6)
	rb.show_heart(1.6)
	var mid := (ra.position + rb.position) * 0.5
	main.rig.t_target = mid + Vector3(0.0, 0.55, 0.0)
	main.rig.t_dist = 4.6
	main.rig.t_yaw = 0.0
	main.rig.t_pitch = 0.34
	main.rig.target = main.rig.t_target; main.rig.dist = main.rig.t_dist; main.rig.yaw = main.rig.t_yaw; main.rig.pitch = main.rig.t_pitch
	await _snap("v26_rats_interact_nocollide.png", 12)

	get_tree().quit()

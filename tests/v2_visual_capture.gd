extends Node3D
## Визуальная проверка RAT HOME v2.4:
## 1) v24_room_pigeon.png — Голубь-гость танцует на комоде рядом с клеткой в 3D-комнате!
## 2) v24_bowl_closeup.png — Крупный план миски с настоящими 3D-овощами и 3D-семечками + крыска с 3D-морковкой в лапках!
## 3) v24_pigeon_minigame.png — Полноэкранная 3D-мини-игра «Танцы с голубем 🐦»!
## 4) v24_games_hub.png — Меню всех 4 мини-игр!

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
	Game.state.intro_done = true
	Game.state.cage.bowl.pellets = 70.0
	Game.state.cage.bowl.veg = 1
	Game.state.cage.bowl["seeds"] = 1
	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.world.refresh_state_visuals()
	main.hud.refresh_soft()

	# 1. Голубь-гость танцует на комоде справа от клетки!
	main.world.pigeon.setup_visit(main.world.H, 0)
	main.world.pigeon.seeds_group.visible = true
	var first_rat: Rat = main.rat_nodes()[0] if not main.rat_nodes().is_empty() else null
	if first_rat:
		first_rat.moving = false
		first_rat.path.clear()
		first_rat.controlled = "show"
		first_rat.position = Vector3(1.5, 0.0, 1.15)
		first_rat.yaw = -0.8
		first_rat.model.hold("veg")
		first_rat.model.play_clip("Eat_Nibble", 1.0, true)
	main.rig.follow = null
	main.rig.t_target = Vector3(1.4, 3.2, 0.2)
	main.rig.t_dist = 18.8
	main.rig.t_yaw = 0.08
	main.rig.t_pitch = 0.20
	main.rig.target = main.rig.t_target
	main.rig.dist = main.rig.t_dist
	main.rig.yaw = main.rig.t_yaw
	main.rig.pitch = main.rig.t_pitch
	await _snap("v24_room_pigeon.png", 16)

	# 2. Крупный план миски с 3D-овощами (морковь, огурец, горошек, томат), 3D-семечками и крыской с 3D-морковкой
	main.rig.t_target = Vector3(2.8, 0.75, 1.25)
	main.rig.t_dist = 5.2
	main.rig.t_yaw = 0.25
	main.rig.t_pitch = 0.42
	main.rig.target = main.rig.t_target
	main.rig.dist = main.rig.t_dist
	main.rig.yaw = main.rig.t_yaw
	main.rig.pitch = main.rig.t_pitch
	await _snap("v24_bowl_closeup.png", 14)

	# 3. Полноэкранная 3D-мини-игра «Танцы с голубем»!
	MiniGames.open_pigeon_game(main.hud)
	await _snap("v24_pigeon_minigame.png", 20)

	# 4. Хаб со всеми 4 мини-играми
	MiniGames.open_hub(main.hud)
	await _snap("v24_games_hub.png", 12)

	get_tree().quit()

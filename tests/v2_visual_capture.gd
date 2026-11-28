extends Node3D
## Визуальная проверка RAT HOME v2.3:
## 1) v23_hud_clean.png — Главный HUD без сердечка около настроек + окно Ухода с переключателем режима
## 2) v23_clean_scoop.png — Полноэкранная уборка наполнителя с нарисованным совочком!
## 3) v23_runner_full.png — Полноэкранный «Бег за семечками»
## 4) v23_maze_full.png — Полноэкранный «Картонный лабиринт»
## 5) v23_memory_full.png — Полноэкранное «Мемори»

var out_dir := "C:/Users/worsan/.gemini/antigravity/brain/f6a12bf2-59f3-4b6e-9b60-96f146f0c676/renders/"

func _ready() -> void:
	call_deferred("_run")

func _snap(name: String, frames := 12) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir + name)
	print("SAVED:", out_dir + name)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.state.intro_done = true
	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.hud.refresh_soft()

	# 1. Окно ухода с переключателем интерактивного/быстрого режима и верхняя панель БЕЗ сердечка
	main.hud.open_care()
	await _snap("v23_hud_clean.png", 14)

	# 2. Полноэкранная уборка наполнителя совочком
	CareActivities.open_clean(main.hud, "litter")
	await _snap("v23_clean_scoop.png", 14)

	# 3. Полноэкранный «Бег за семечками»
	MiniGames.open_runner(main.hud)
	await _snap("v23_runner_full.png", 16)

	# 4. Полноэкранный «Картонный лабиринт»
	MiniGames.open_maze(main.hud, false)
	await _snap("v23_maze_full.png", 12)

	# 5. Полноэкранное «Мемори»
	MiniGames.open_memory(main.hud, false)
	await _snap("v23_memory_full.png", 12)

	get_tree().quit()

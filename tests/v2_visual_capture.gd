extends Node3D
## Визуальная проверка RAT HOME v2.2 в реальном Godot 4.3 OpenGL ES 3.0:
## 1) v22_customizer.png — Выбор крыски БЕЗ кнопок анимаций, с кубиком 🎲 и вариантами имён снизу
## 2) v22_care_feed.png — Интерактивное кормление с выбором корма из инвентаря и живой миской
## 3) v22_care_water.png — Интерактивная поилка с уровнем воды и кнопкой налива
## 4) v22_care_clean.png — Интерактивная двухэтапная уборка наполнителя
## 5) v22_daily_quests.png — Ежедневные задания + бонус дня
## 6) v22_game_runner.png — Мини-игра 1: Бег за семечками
## 7) v22_game_maze.png — Мини-игра 2: Картонный лабиринт
## 8) v22_game_memory.png — Мини-игра 3: Мемори (Запоминалка)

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
	var env_out := OS.get_environment("V2_OUT_DIR")
	if env_out != "":
		out_dir = env_out.rstrip("/") + "/"
	DirAccess.make_dir_recursive_absolute(out_dir)

	Game.state.intro_done = true
	var main_ps := load("res://scenes/main.tscn") as PackedScene
	var main := main_ps.instantiate() as Main
	get_tree().root.add_child(main)
	main.hud.refresh_soft()

	# 1. Обновлённый выбор крыски (без кнопок анимаций, с кубиком и быстрыми именами!)
	main.hud._show_intro_customizer()
	await _snap("v22_customizer.png", 16)

	# 2. Интерактивное кормление из инвентаря
	CareActivities.open_feed(main.hud)
	await _snap("v22_care_feed.png", 12)

	# 3. Интерактивная поилка
	CareActivities.open_water(main.hud)
	await _snap("v22_care_water.png", 12)

	# 4. Интерактивная уборка наполнителя
	CareActivities.open_clean(main.hud, "litter")
	await _snap("v22_care_clean.png", 12)

	# 5. Ежедневные задания
	Game.daily_progress("feed", 1)
	main.hud.open_quests()
	await _snap("v22_daily_quests.png", 12)

	# 6. Мини-игра 1: Бег за семечками
	MiniGames.open_runner(main.hud)
	await _snap("v22_game_runner.png", 22)

	# 7. Мини-игра 2: Лабиринт
	MiniGames.open_maze(main.hud, false)
	await _snap("v22_game_maze.png", 12)

	# 8. Мини-игра 3: Мемори
	MiniGames.open_memory(main.hud, false)
	await _snap("v22_game_memory.png", 12)

	get_tree().quit()

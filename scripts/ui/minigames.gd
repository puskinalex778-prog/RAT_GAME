class_name MiniGames
extends RefCounted
## Три полноценные мини-игры для RAT HOME v2:
## 1) «Бег за семечками» — раннер: крыска бежит по дороге, собирает семечки и перепрыгивает препятствия
## 2) «Лабиринт» — процедурный проходимый лабиринт с управлением стрелками/свайпом/клавиатурой
## 3) «Мемори» — запоминалка пар карточек с крысками и лакомствами

static func _rat_colors() -> Dictionary:
	var rats := Game.live_rats()
	if rats.is_empty():
		return {"body": Color(0.95, 0.93, 0.90), "mark": Color(0.45, 0.46, 0.48)}
	var app: Dictionary = rats[0].get("app", {})
	var pat := int(app.get("pattern", 2))
	var b: Color = Data.COLORS.get(app.get("base", "white"), Data.WHITE)
	var m: Color = Data.COLORS.get(app.get("mark", "gray"), Color.GRAY)
	if pat in [2, 3, 4, 6, 7, 8, 10]:
		return {"body": Data.WHITE, "mark": m}
	return {"body": b, "mark": m}

# =====================================================================
#  ХАБ МИНИ-ИГР
# =====================================================================
static func open_hub(hud: HUD) -> void:
	Sfx.play_voice_first_or_comment("tut_games", 120.0, true)
	var body := hud._open_modal("Мини-игры с крысками 🎮", Vector2(960, 590))
	body.add_child(UI.lbl("Играй вместе с питомцами — зарабатывай монеты, повышай радость и выполняй ежедневные задания!", 18, UI.SAGE_D, true, true))

	var games := [
		{
			"id": "runner",
			"title": "1. Бег за семечками",
			"desc": "Крыска бежит по дорожке, собирает семечки и перепрыгивает препятствия (двойной прыжок!).",
			"icon": "icons/pellet_food",
			"open": func(): open_runner(hud),
		},
		{
			"id": "maze",
			"title": "2. Картонный лабиринт",
			"desc": "Найди путь по лабиринту к миске с угощением, собирая по дороге вкусные семечки.",
			"icon": "icons/training_target",
			"open": func(): open_maze(hud, false),
		},
		{
			"id": "memory",
			"title": "3. Мемори (Запоминалка)",
			"desc": "Открывай карточки с крысками и лакомствами, запоминай их и найди все одинаковые пары!",
			"icon": "icons/quests",
			"open": func(): open_memory(hud, false),
		},
		{
			"id": "pigeon",
			"title": "4. Танцы с голубем (3D) 🐦",
			"desc": "Управляй весёлым 3D-голубем! Лови падающие 3D-семечки и морковки, уклоняйся от камешков!",
			"icon": "icons/fruit_treat",
			"open": func(): open_pigeon_game(hud),
		},
		{
			"id": "shells",
			"title": "5. Напёрстки с крыской (3D) 🎩",
			"desc": "Спрячь шарик под стаканчик и перемешай их — посмотрим, угадает ли твоя 3D-крыска!",
			"icon": "icons/quests",
			"open": func(): open_shells(hud),
		},
	]

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(grid)

	for g in games:
		var card := UI.card(Color(1, 1, 1, 0.86), 14)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb := UI.vb(8)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var top := UI.hb(12)
		top.add_child(UI.icon(g.icon, 52))
		var tv := UI.vb(2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl(str(g.title), 19, UI.BROWN, false, true))
		var best := Game.minigame_best(g.id)
		var rec_s := ("Рекорд: %d" % best) if best > 0 else "Сыграй первый раз!"
		tv.add_child(UI.lbl(rec_s, 14, UI.SAGE_D, false, true))
		top.add_child(tv)
		vb.add_child(top)
		var desc_lbl := UI.lbl(str(g.desc), 15, UI.BROWN.lightened(0.16))
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(desc_lbl)
		var fn: Callable = g.open
		var play_b := UI.btn("Играть →", "", fn, "primary", 46)
		play_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(play_b)
		card.add_child(vb)
		grid.add_child(card)

# =====================================================================
#  МИНИ-ИГРА 1: «БЕГ ЗА СЕМЕЧКАМИ» (ENDLESS RUNNER)
# =====================================================================
class SeedRunnerCanvas extends Control:
	signal game_over(seeds: int, dist_m: int)
	var running := true
	var body_col := Color(0.95, 0.93, 0.90)
	var mark_col := Color(0.45, 0.46, 0.48)

	var rat_y := 0.0
	var rat_vy := 0.0
	var jumps_left := 2
	var run_phase := 0.0
	var speed := 275.0
	var dist := 0.0
	var seeds := 0
	var lives := 3
	var invuln := 0.0
	var scroll_x := 0.0
	var obs_cd := 1.25
	var seed_cd := 0.45

	var obstacles: Array = []
	var pickups: Array = []
	var pops: Array = []

	func _init(cols: Dictionary) -> void:
		body_col = cols.body
		mark_col = cols.mark
		custom_minimum_size = Vector2(760, 360)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		_seed_initial_items()

	func _seed_initial_items() -> void:
		pickups.append({"x": 310.0, "y": 24.0, "berry": false})
		pickups.append({"x": 355.0, "y": 24.0, "berry": false})
		pickups.append({"x": 495.0, "y": 95.0, "berry": false})
		pickups.append({"x": 540.0, "y": 115.0, "berry": true})
		pickups.append({"x": 585.0, "y": 95.0, "berry": false})
		obstacles.append({"x": 535.0, "w": 36.0, "h": 40.0, "kind": 0})

	func reset_game() -> void:
		running = true
		rat_y = 0.0
		rat_vy = 0.0
		jumps_left = 2
		speed = 275.0
		dist = 0.0
		seeds = 0
		lives = 3
		invuln = 0.0
		obs_cd = 1.2
		seed_cd = 0.4
		obstacles.clear()
		pickups.clear()
		pops.clear()
		_seed_initial_items()
		queue_redraw()

	func jump() -> void:
		if not running:
			return
		if jumps_left > 0:
			rat_vy = 520.0 if jumps_left == 2 else 455.0
			jumps_left -= 1
			Sfx.play("pop", 1.15 if jumps_left == 1 else 1.35)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			jump()
		elif ev is InputEventScreenTouch and ev.pressed:
			jump()
		elif ev is InputEventKey and ev.pressed and (ev.keycode == KEY_SPACE or ev.keycode == KEY_UP or ev.keycode == KEY_W):
			jump()

	func _process(delta: float) -> void:
		if not running:
			return
		var dt := minf(delta, 0.05)
		var w := maxf(size.x, 700.0)
		speed = minf(520.0, speed + 8.5 * dt)
		scroll_x += speed * dt
		dist += speed * dt * 0.03
		run_phase += dt * (speed * 0.055)
		if invuln > 0.0:
			invuln = maxf(0.0, invuln - dt)

		# Физика прыжка
		rat_vy -= 1420.0 * dt
		rat_y += rat_vy * dt
		if rat_y <= 0.0:
			rat_y = 0.0
			rat_vy = 0.0
			jumps_left = 2

		# Спавн препятствий
		obs_cd -= dt
		if obs_cd <= 0.0:
			obs_cd = randf_range(1.15, 1.95) * (310.0 / speed)
			var kind := randi() % 3 # 0 = кубик, 1 = клубок, 2 = лужица
			var ow := 34.0 if kind == 0 else (38.0 if kind == 1 else 54.0)
			var oh := 42.0 if kind == 0 else (36.0 if kind == 1 else 18.0)
			obstacles.append({"x": w + 45.0, "w": ow, "h": oh, "kind": kind})

		# Спавн семечек и черники (на земле или по дуге прыжка!)
		seed_cd -= dt
		if seed_cd <= 0.0:
			seed_cd = randf_range(0.55, 1.05)
			var high := randf() < 0.45
			var n := 3 if randf() < 0.45 else 1
			for k in n:
				var arc_y := (85.0 + sin(float(k) / maxf(1.0, float(n - 1)) * PI) * 32.0) if high else 24.0
				pickups.append({"x": w + 40.0 + k * 36.0, "y": arc_y, "berry": randf() < 0.16})

		var rat_x := 115.0
		var rat_rect := Rect2(rat_x - 24.0, rat_y + 4.0, 48.0, 32.0)

		# Проверка сбора семечек
		var next_p: Array = []
		for p in pickups:
			p.x -= speed * dt
			var pr := Rect2(float(p.x) - 14.0, float(p.y) - 14.0, 28.0, 28.0)
			if rat_rect.intersects(pr):
				var val := 3 if bool(p.berry) else 1
				seeds += val
				Sfx.play("coin" if bool(p.berry) else "pop", 1.25)
				pops.append({"x": float(p.x), "y": float(p.y), "txt": "+%d" % val, "life": 0.55})
			elif float(p.x) > -40.0:
				next_p.append(p)
		pickups = next_p

		# Проверка препятствий
		var next_o: Array = []
		for o in obstacles:
			o.x -= speed * dt
			var orect := Rect2(float(o.x) - float(o.w) * 0.42, 0.0, float(o.w) * 0.84, float(o.h) * 0.82)
			if invuln <= 0.0 and rat_rect.intersects(orect):
				lives -= 1
				invuln = 1.25
				Sfx.play("squeak", 0.78)
				if lives <= 0:
					running = false
					game_over.emit(seeds, int(dist))
			if float(o.x) > -60.0:
				next_o.append(o)
		obstacles = next_o

		var next_pops: Array = []
		for pp in pops:
			pp.y += 42.0 * dt
			pp.life -= dt
			if float(pp.life) > 0.0:
				next_pops.append(pp)
		pops = next_pops
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var gy := h - 58.0

		# Уютный тёплый фон комнаты/дорожки
		draw_rect(Rect2(0, 0, w, gy), Color(0.95, 0.90, 0.80), true)
		# Плинтус и дощатый пол-дорожка
		draw_rect(Rect2(0, gy - 14, w, 14), Color(0.86, 0.79, 0.68), true)
		draw_rect(Rect2(0, gy, w, h - gy), Color(0.74, 0.58, 0.39), true)
		draw_line(Vector2(0, gy), Vector2(w, gy), Color(0.56, 0.41, 0.25), 3.0)

		# Движущиеся доски/линии для ощущения скорости
		var step := 72.0
		var off := fmod(scroll_x, step)
		for i in int(w / step) + 2:
			var lx := i * step - off
			draw_line(Vector2(lx, gy + 4), Vector2(lx - 18, h), Color(0.62, 0.46, 0.29, 0.55), 2.0)

		# Семечки и ягоды
		for p in pickups:
			var py := gy - float(p.y)
			if bool(p.berry):
				draw_circle(Vector2(float(p.x), py), 11.0, Color(0.24, 0.30, 0.72))
				draw_circle(Vector2(float(p.x) - 3, py - 3), 3.5, Color(0.65, 0.72, 1.0))
			else:
				# Золотая полосатая семечка
				draw_set_transform(Vector2(float(p.x), py), -0.4, Vector2(1.25, 0.72))
				draw_circle(Vector2.ZERO, 9.5, Color(0.28, 0.25, 0.22))
				draw_circle(Vector2(0, 0), 5.5, Color(0.93, 0.82, 0.46))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Препятствия
		for o in obstacles:
			var ox := float(o.x)
			var ow := float(o.w)
			var oh := float(o.h)
			match int(o.kind):
				0: # Деревянный кубик
					draw_rect(Rect2(ox - ow * 0.5, gy - oh, ow, oh), Color(0.76, 0.44, 0.30), true)
					draw_rect(Rect2(ox - ow * 0.5, gy - oh, ow, oh), Color(0.52, 0.28, 0.18), false, 3.0)
				1: # Плетёный клубок/мячик
					draw_circle(Vector2(ox, gy - oh * 0.5), oh * 0.5, Color(0.36, 0.56, 0.45))
					draw_arc(Vector2(ox, gy - oh * 0.5), oh * 0.32, 0.0, TAU, 16, Color(0.86, 0.90, 0.84), 2.5)
				_: # Лужица
					draw_set_transform(Vector2(ox, gy - 4), 0.0, Vector2(1.0, 0.35))
					draw_circle(Vector2.ZERO, ow * 0.55, Color(0.35, 0.68, 0.88, 0.85))
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Анимированная крыска (в окрасе питомца игрока!)
		if invuln <= 0.0 or int(invuln * 14.0) % 2 == 0:
			var rx := 115.0
			var ry := gy - rat_y
			# Тень на полу
			var sh_scale := clampf(1.0 - rat_y / 190.0, 0.35, 1.0)
			draw_set_transform(Vector2(rx, gy + 4), 0.0, Vector2(sh_scale, 0.28 * sh_scale))
			draw_circle(Vector2.ZERO, 30.0, Color(0.20, 0.14, 0.08, 0.28))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# Розовый хвост
			var tail_pts := PackedVector2Array([
				Vector2(rx - 26, ry - 14),
				Vector2(rx - 44, ry - 10 + sin(run_phase) * 5.0),
				Vector2(rx - 62, ry - 15 - sin(run_phase) * 6.0),
			])
			draw_polyline(tail_pts, Color(0.92, 0.68, 0.68), 5.0)
			# Лапки
			var leg_a := sin(run_phase * 2.0) * 8.0 if rat_y < 2.0 else 6.0
			draw_circle(Vector2(rx - 14 + leg_a, ry - 4), 6.0, Color(0.92, 0.68, 0.68))
			draw_circle(Vector2(rx + 14 - leg_a, ry - 4), 6.0, Color(0.92, 0.68, 0.68))
			# Тело + полоска/пятно + голова
			draw_set_transform(Vector2(rx - 2, ry - 20), 0.0, Vector2(1.35, 0.92))
			draw_circle(Vector2.ZERO, 20.0, body_col)
			draw_set_transform(Vector2(rx - 4, ry - 28), 0.0, Vector2(1.1, 0.35))
			draw_circle(Vector2.ZERO, 14.0, mark_col)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_circle(Vector2(rx + 22, ry - 24), 13.0, body_col)
			# Ушки, глазик, розовый носик
			draw_circle(Vector2(rx + 14, ry - 36), 8.5, Color(0.94, 0.72, 0.72))
			draw_circle(Vector2(rx + 26, ry - 27), 3.2, Color(0.08, 0.06, 0.06))
			draw_circle(Vector2(rx + 34, ry - 22), 3.6, Color(0.95, 0.62, 0.66))

		# Плавающие +1 / +3
		for pp in pops:
			draw_circle(Vector2(float(pp.x), gy - float(pp.y)), 12.0, Color(0.95, 0.80, 0.28, float(pp.life) / 0.55))

static func open_runner(hud: HUD) -> void:
	var body := hud._open_fullscreen_modal("Бег за семечками 🌻")
	var top := UI.hb(12)
	var score_lbl := UI.lbl("Семечки: 0 • Дистанция: 0 м", 20, UI.BROWN, false, true)
	score_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lives_lbl := UI.lbl("♥ ♥ ♥", 22, UI.RED, false, true)
	top.add_child(score_lbl)
	top.add_child(lives_lbl)
	body.add_child(top)

	var canvas := SeedRunnerCanvas.new(_rat_colors())
	body.add_child(canvas)

	var result_lbl := UI.lbl("Нажимай на экран, кнопку «Прыжок!» или Пробел, чтобы перепрыгивать препятствия и собирать семечки!", 18, UI.SAGE_D, true, true)
	body.add_child(result_lbl)

	var bot := UI.hb(10)
	var jump_btn := UI.btn("▲ ПРЫЖОК!", "", func(): canvas.jump(), "primary", 56)
	jump_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var again_btn := UI.btn("Сыграть ещё", "", Callable(), "accent", 58)
	again_btn.visible = false
	var back_btn := UI.btn("← К играм", "", func(): open_hub(hud), "secondary", 58)
	bot.add_child(back_btn)
	bot.add_child(jump_btn)
	bot.add_child(again_btn)
	body.add_child(bot)

	again_btn.pressed.connect(func():
		again_btn.visible = false
		jump_btn.visible = true
		result_lbl.text = "Вперёд за семечками!"
		canvas.reset_game())

	var timer := Timer.new()
	timer.wait_time = 0.08
	timer.autostart = true
	timer.timeout.connect(func():
		if is_instance_valid(score_lbl) and is_instance_valid(canvas):
			score_lbl.text = "Семечки: %d • Дистанция: %d м" % [canvas.seeds, int(canvas.dist)]
			var h_str := ""
			for i in canvas.lives:
				h_str += "♥ "
			lives_lbl.text = h_str.strip_edges() if h_str != "" else "—"
	)
	body.add_child(timer)

	canvas.game_over.connect(func(sc: int, dm: int):
		var coins := clampi(8 + int(sc / 2) + int(dm / 25), 10, 55)
		var res := Game.finish_minigame("runner", sc, coins)
		var rec_t := " 🏆 НОВЫЙ РЕКОРД!" if bool(res.is_record) else ""
		result_lbl.text = "Финиш! Собрано семечек: %d (%d м) • Награда: +%d монет!%s" % [sc, dm, coins, rec_t]
		hud.toast("Бег за семечками: +%d монет!" % coins)
		jump_btn.visible = false
		again_btn.visible = true)

# =====================================================================
#  МИНИ-ИГРА 2: «КАРТОННЫЙ ЛАБИРИНТ»
# =====================================================================
class MazeGameCanvas extends Control:
	signal maze_won(seeds_got: int, steps: int)
	var cols := 11
	var rows := 7
	var grid: Array = [] # 0 = проход, 1 = стена
	var rat_cell := Vector2i(1, 1)
	var goal_cell := Vector2i(9, 5)
	var seed_cells: Array = []
	var seeds_got := 0
	var steps := 0
	var won := false
	var body_col := Color(0.95, 0.93, 0.90)
	var mark_col := Color(0.45, 0.46, 0.48)
	var _swipe_start := Vector2.ZERO
	var _swiping := false

	func _init(rat_cols: Dictionary, hard := false) -> void:
		body_col = rat_cols.body
		mark_col = rat_cols.mark
		cols = 13 if hard else 11
		rows = 9 if hard else 7
		custom_minimum_size = Vector2(640, 380)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		generate()

	func generate() -> void:
		won = false
		steps = 0
		seeds_got = 0
		grid.clear()
		for y in rows:
			var row: Array = []
			for x in cols:
				row.append(1)
			grid.append(row)
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var stack: Array = [Vector2i(1, 1)]
		grid[1][1] = 0
		while not stack.is_empty():
			var cur: Vector2i = stack.back()
			var dirs: Array = [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]
			dirs.shuffle()
			var moved := false
			for d in dirs:
				var nxt: Vector2i = cur + d
				if nxt.x > 0 and nxt.x < cols - 1 and nxt.y > 0 and nxt.y < rows - 1 and int(grid[nxt.y][nxt.x]) == 1:
					var mid: Vector2i = cur + d / 2
					grid[mid.y][mid.x] = 0
					grid[nxt.y][nxt.x] = 0
					stack.append(nxt)
					moved = true
					break
			if not moved:
				stack.pop_back()
		rat_cell = Vector2i(1, 1)
		goal_cell = Vector2i(cols - 2, rows - 2)
		grid[goal_cell.y][goal_cell.x] = 0
		# Раскладываем 6 бонусных семечек в проходах
		seed_cells.clear()
		var open_cells: Array = []
		for y in rows:
			for x in cols:
				var p := Vector2i(x, y)
				if int(grid[y][x]) == 0 and p != rat_cell and p != goal_cell:
					open_cells.append(p)
		open_cells.shuffle()
		for i in mini(6, open_cells.size()):
			seed_cells.append(open_cells[i])
		queue_redraw()

	func move(dir: Vector2i) -> void:
		if won:
			return
		var nxt := rat_cell + dir
		if nxt.x < 0 or nxt.x >= cols or nxt.y < 0 or nxt.y >= rows:
			return
		if int(grid[nxt.y][nxt.x]) != 0:
			Sfx.play("click", 0.65)
			return
		rat_cell = nxt
		steps += 1
		Sfx.play("click", 1.1)
		if nxt in seed_cells:
			seed_cells.erase(nxt)
			seeds_got += 1
			Sfx.play("pop", 1.25)
		if rat_cell == goal_cell:
			won = true
			Sfx.play("chime")
			maze_won.emit(seeds_got, steps)
		queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventKey and ev.pressed:
			if ev.keycode in [KEY_UP, KEY_W]: move(Vector2i(0, -1))
			elif ev.keycode in [KEY_DOWN, KEY_S]: move(Vector2i(0, 1))
			elif ev.keycode in [KEY_LEFT, KEY_A]: move(Vector2i(-1, 0))
			elif ev.keycode in [KEY_RIGHT, KEY_D]: move(Vector2i(1, 0))
		elif ev is InputEventScreenTouch:
			if ev.pressed:
				_swipe_start = ev.position
				_swiping = true
			elif _swiping:
				_swiping = false
				_handle_swipe(ev.position)
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_swipe_start = ev.position
				_swiping = true
			elif _swiping:
				_swiping = false
				_handle_swipe(ev.position)

	func _handle_swipe(end_pos: Vector2) -> void:
		var delta := end_pos - _swipe_start
		if delta.length() > 26.0:
			if absf(delta.x) > absf(delta.y):
				move(Vector2i(1 if delta.x > 0 else -1, 0))
			else:
				move(Vector2i(0, 1 if delta.y > 0 else -1))
		else:
			# Тап по соседней клетке
			var cell := _pos_to_cell(end_pos)
			var diff := cell - rat_cell
			if abs(diff.x) + abs(diff.y) == 1:
				move(diff)

	func _cell_metrics() -> Dictionary:
		var cw := minf(size.x / float(cols), size.y / float(rows))
		var ox := (size.x - cw * cols) * 0.5
		var oy := (size.y - cw * rows) * 0.5
		return {"cw": cw, "ox": ox, "oy": oy}

	func _pos_to_cell(p: Vector2) -> Vector2i:
		var m := _cell_metrics()
		return Vector2i(int(floor((p.x - float(m.ox)) / float(m.cw))), int(floor((p.y - float(m.oy)) / float(m.cw))))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.94, 0.89, 0.79), true)
		var m := _cell_metrics()
		var cw := float(m.cw)
		var ox := float(m.ox)
		var oy := float(m.oy)
		for y in rows:
			for x in cols:
				var rc := Rect2(ox + x * cw, oy + y * cw, cw, cw)
				if int(grid[y][x]) == 1:
					draw_rect(rc, Color(0.68, 0.51, 0.33), true)
					draw_rect(rc.grow(-1.5), Color(0.56, 0.40, 0.24), false, 2.0)
				else:
					draw_rect(rc, Color(0.97, 0.94, 0.87), true)
		# Семечки
		for sc in seed_cells:
			var cp := Vector2(ox + (sc.x + 0.5) * cw, oy + (sc.y + 0.5) * cw)
			draw_circle(cp, cw * 0.22, Color(0.92, 0.76, 0.30))
			draw_circle(cp, cw * 0.11, Color(0.32, 0.26, 0.20))
		# Финиш — миска с угощением!
		var gp := Vector2(ox + (goal_cell.x + 0.5) * cw, oy + (goal_cell.y + 0.5) * cw)
		draw_circle(gp, cw * 0.38, Color(0.28, 0.56, 0.46))
		draw_circle(gp, cw * 0.24, Color(0.96, 0.78, 0.24))
		# Крыска
		var rp := Vector2(ox + (rat_cell.x + 0.5) * cw, oy + (rat_cell.y + 0.5) * cw)
		draw_circle(rp, cw * 0.34, body_col)
		draw_circle(rp + Vector2(0, -cw * 0.06), cw * 0.16, mark_col)
		draw_circle(rp + Vector2(-cw * 0.24, -cw * 0.22), cw * 0.14, Color(0.94, 0.72, 0.72))
		draw_circle(rp + Vector2(cw * 0.24, -cw * 0.22), cw * 0.14, Color(0.94, 0.72, 0.72))
		draw_circle(rp + Vector2(-cw * 0.10, cw * 0.05), cw * 0.06, Color(0.08, 0.06, 0.06))
		draw_circle(rp + Vector2(cw * 0.10, cw * 0.05), cw * 0.06, Color(0.08, 0.06, 0.06))
		draw_circle(rp + Vector2(0, cw * 0.20), cw * 0.07, Color(0.95, 0.62, 0.66))

static func open_maze(hud: HUD, hard := false) -> void:
	var body := hud._open_fullscreen_modal("Картонный лабиринт 🧀")
	var hdr := UI.hb(8)
	var status := UI.lbl("Доведи крыску к миске с угощением! Управление: стрелки, свайп или клик по соседней клетке.", 18, UI.BROWN, true, true)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(status)
	hdr.add_child(UI.btn("Лёгкий", "", func(): open_maze(hud, false), "primary" if not hard else "secondary", 44))
	hdr.add_child(UI.btn("Средний", "", func(): open_maze(hud, true), "primary" if hard else "secondary", 44))
	body.add_child(hdr)

	var split := UI.hb(16)
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var maze := MazeGameCanvas.new(_rat_colors(), hard)
	split.add_child(maze)

	# Удобный детский пульт стрелок справа
	var pad := UI.vb(8)
	pad.custom_minimum_size = Vector2(180, 0)
	pad.alignment = BoxContainer.ALIGNMENT_CENTER
	var r1 := UI.hb(8); r1.alignment = BoxContainer.ALIGNMENT_CENTER
	var bu := UI.btn("▲", "", func(): maze.move(Vector2i(0, -1)), "primary", 58); bu.custom_minimum_size = Vector2(64, 58)
	r1.add_child(bu)
	var r2 := UI.hb(12); r2.alignment = BoxContainer.ALIGNMENT_CENTER
	var bl := UI.btn("◀", "", func(): maze.move(Vector2i(-1, 0)), "primary", 58); bl.custom_minimum_size = Vector2(64, 58)
	var br := UI.btn("▶", "", func(): maze.move(Vector2i(1, 0)), "primary", 58); br.custom_minimum_size = Vector2(64, 58)
	r2.add_child(bl); r2.add_child(br)
	var r3 := UI.hb(8); r3.alignment = BoxContainer.ALIGNMENT_CENTER
	var bd := UI.btn("▼", "", func(): maze.move(Vector2i(0, 1)), "primary", 58); bd.custom_minimum_size = Vector2(64, 58)
	r3.add_child(bd)
	pad.add_child(r1); pad.add_child(r2); pad.add_child(r3)
	split.add_child(pad)
	body.add_child(split)

	var bot := UI.hb(10)
	bot.add_child(UI.btn("← К играм", "", func(): open_hub(hud), "secondary", 52))
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bot.add_child(sp)
	bot.add_child(UI.btn("Новый лабиринт", "", func():
		status.text = "Новый лабиринт готов! Вперёд к угощению!"
		maze.generate(), "accent", 52))
	body.add_child(bot)

	maze.maze_won.connect(func(sg: int, st: int):
		var coins := (30 if hard else 22) + sg * 3
		var score := (150 if hard else 100) + sg * 20 - mini(60, st)
		Game.finish_minigame("maze", maxi(10, score), coins)
		status.text = "🎉 Ура! Лабиринт пройден за %d шагов (семечек: %d) • Награда: +%d монет!" % [st, sg, coins]
		hud.toast("Лабиринт пройден! +%d монет" % coins))

# =====================================================================
#  МИНИ-ИГРА 3: «МЕМОРИ» (ЗАПОМИНАЛКА)
# =====================================================================
static func open_memory(hud: HUD, hard := false) -> void:
	var pairs := 8 if hard else 6
	var cols := 4
	var body := hud._open_fullscreen_modal("Мемори — найди пары 🃏")

	var hdr := UI.hb(8)
	var info := UI.lbl("Найдено пар: 0 / %d • Ходов: 0" % pairs, 20, UI.BROWN, false, true)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(info)
	hdr.add_child(UI.btn("6 пар (4×3)", "", func(): open_memory(hud, false), "primary" if not hard else "secondary", 42))
	hdr.add_child(UI.btn("8 пар (4×4)", "", func(): open_memory(hud, true), "primary" if hard else "secondary", 42))
	body.add_child(hdr)

	var icon_pool := [
		["rats/white_gray_back_stripe", "Полосатая"],
		["rats/siamese", "Сиамская"],
		["rats/black_hooded", "Капюшон"],
		["rats/dumbo_gray", "Дамбо"],
		["icons/fruit_treat", "Ягоды"],
		["icons/pellet_food", "Корм"],
		["items/hammock", "Гамак"],
		["items/wood_house", "Домик"],
	]
	var deck: Array = []
	for i in pairs:
		deck.append({"id": i, "icon": icon_pool[i][0], "label": icon_pool[i][1], "matched": false, "open": false})
		deck.append({"id": i, "icon": icon_pool[i][0], "label": icon_pool[i][1], "matched": false, "open": false})
	deck.shuffle()

	var grid := GridContainer.new()
	grid.columns = cols
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	var st := {"first": -1, "locked": false, "moves": 0, "matched": 0, "btns": []}

	var refresh_card := func(idx: int):
		var b: Button = st.btns[idx]
		var card: Dictionary = deck[idx]
		if bool(card.matched):
			b.icon = UI.tex(str(card.icon))
			b.text = ""
			b.disabled = true
			b.add_theme_stylebox_override("disabled", UI.sb(Color(0.84, 0.94, 0.86), 16, UI.SAGE, 2, 0, 8))
		elif bool(card.open):
			b.icon = UI.tex(str(card.icon))
			b.text = ""
			b.add_theme_stylebox_override("normal", UI.sb(Color.WHITE, 16, UI.ACCENT, 3, 2, 8))
		else:
			b.icon = null
			b.text = "🐾"
			b.add_theme_stylebox_override("normal", UI.sb(UI.CREAM2, 16, Color(0.76, 0.68, 0.58), 2, 2, 8))

	for i in deck.size():
		var idx: int = i
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 108 if hard else 142)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.add_theme_font_size_override("font_size", 32)
		b.add_theme_color_override("font_color", UI.BROWN)
		b.pressed.connect(func():
			if bool(st.locked) or bool(deck[idx].open) or bool(deck[idx].matched):
				return
			Sfx.play("click", 1.15)
			deck[idx].open = true
			refresh_card.call(idx)
			if int(st.first) < 0:
				st.first = idx
			else:
				var a: int = int(st.first)
				st.first = -1
				st.moves = int(st.moves) + 1
				if int(deck[a].id) == int(deck[idx].id):
					deck[a].matched = true
					deck[idx].matched = true
					st.matched = int(st.matched) + 1
					Sfx.play("coin")
					refresh_card.call(a)
					refresh_card.call(idx)
					info.text = "Найдено пар: %d / %d • Ходов: %d" % [int(st.matched), pairs, int(st.moves)]
					if int(st.matched) >= pairs:
						var coins := maxi(18, (42 if hard else 30) - maxi(0, int(st.moves) - pairs) * 2)
						var score := maxi(20, 200 - int(st.moves) * 8)
						Game.finish_minigame("memory", score, coins)
						info.text = "🎉 Все пары найдены за %d ходов! Награда: +%d монет!" % [int(st.moves), coins]
						hud.toast("Мемори пройдено! +%d монет" % coins)
				else:
					info.text = "Найдено пар: %d / %d • Ходов: %d" % [int(st.matched), pairs, int(st.moves)]
					st.locked = true
					var t := body.get_tree().create_timer(0.65)
					t.timeout.connect(func():
						if not is_instance_valid(grid):
							return
						deck[a].open = false
						deck[idx].open = false
						refresh_card.call(a)
						refresh_card.call(idx)
						st.locked = false))
		st.btns.append(b)
		grid.add_child(b)
		refresh_card.call(idx)

	var bot := UI.hb(10)
	bot.add_child(UI.btn("← К играм", "", func(): open_hub(hud), "secondary", 50))
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bot.add_child(sp)
	bot.add_child(UI.btn("Перемешать заново", "", func(): open_memory(hud, hard), "accent", 50))
	body.add_child(bot)

# =====================================================================
#  МИНИ-ИГРА 4: «ТАНЦЫ С ГОЛУБЕМ» (ПОЛНОЭКРАННАЯ 3D-ИГРА С GLB-МОДЕЛЯМИ!)
# =====================================================================
class Pigeon3DStage extends SubViewportContainer:
	signal game_finished(score: int, caught: int)
	const LANES := [-2.2, 0.0, 2.2]
	var vp: SubViewport
	var pigeon_holder: Node3D
	var pigeon_ap: AnimationPlayer
	var drops_root: Node3D
	var running := true
	var lane := 1
	var target_x := 0.0
	var score := 0
	var caught := 0
	var lives := 3
	var time_left := 40.0
	var combo := 0
	var dance_boost := 0.0
	var hit_flash := 0.0
	var spawn_cd := 0.55
	var drops: Array = []

	func _init() -> void:
		stretch = true
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(760, 380)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL

	func _ready() -> void:
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.size = Vector2i(960, 480)
		add_child(vp)
		_build_scene()
		_spawn_initial_drops()

	func _build_scene() -> void:
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.68, 0.84, 0.94)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(1.0, 0.96, 0.88)
		env.ambient_light_energy = 0.58
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 0.92
		we.environment = env
		vp.add_child(we)

		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.72, 0.45, 0)
		sun.light_energy = 0.72
		sun.light_color = Color(1.0, 0.96, 0.88)
		vp.add_child(sun)

		# Солнечный балкончик с 3 уютными дорожками
		var stage := Node3D.new()
		vp.add_child(stage)
		Items3D.box(stage, Vector3(11.0, 0.4, 7.0), Items3D.mat(Color(0.70, 0.54, 0.36), 0.78, "wood"), Vector3(0, -0.2, 0))
		# Подсветка 3 дорожек
		for lx in LANES:
			Items3D.box(stage, Vector3(1.85, 0.04, 4.6), Items3D.mat(Color(0.84, 0.76, 0.62), 0.88), Vector3(lx, 0.02, 0))
		# Перила балкона и горшочки с зеленью на заднем плане
		var rail_m := Items3D.mat(Color(0.92, 0.89, 0.82), 0.65)
		Items3D.box(stage, Vector3(11.0, 0.16, 0.16), rail_m, Vector3(0, 1.55, -2.9))
		for rx in [-4.5, -2.25, 0.0, 2.25, 4.5]:
			Items3D.box(stage, Vector3(0.14, 1.6, 0.14), rail_m, Vector3(rx, 0.8, -2.9))
		for px in [-4.2, 4.2]:
			Items3D.cyl(stage, 0.42, 0.32, 0.65, Items3D.mat(Color(0.76, 0.47, 0.34), 0.75), Vector3(px, 0.32, -2.1), Vector3.ZERO, 14)
			Items3D.sph(stage, Vector3(0.55, 0.48, 0.55), Items3D.mat(Color(0.32, 0.56, 0.34), 0.78), Vector3(px, 0.92, -2.1))

		# Живой 3D-голубь (dancing_pigeon.glb)!
		pigeon_holder = Node3D.new()
		pigeon_holder.position = Vector3(0.0, 0.0, 0.45)
		vp.add_child(pigeon_holder)
		var pg := Items3D._load_glb("res://assets/models/dancing_pigeon.glb")
		if pg:
			pg.scale = Vector3.ONE * 1.38
			pg.position = Vector3(0.0, 0.27, 0.0)
			pigeon_holder.add_child(pg)
			var stack: Array = [pg]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				if n is AnimationPlayer:
					pigeon_ap = n
				elif n is MeshInstance3D:
					n.extra_cull_margin = 8.0
				for ch in n.get_children():
					stack.append(ch)
			if pigeon_ap:
				for lib_name in pigeon_ap.get_animation_library_list():
					var orig := pigeon_ap.get_animation_library(lib_name)
					var dup := orig.duplicate(true) as AnimationLibrary
					pigeon_ap.remove_animation_library(lib_name)
					pigeon_ap.add_animation_library(lib_name, dup)
					for an in dup.get_animation_list():
						var a := dup.get_animation(an)
						if a:
							a.loop_mode = Animation.LOOP_LINEAR
				var al := pigeon_ap.get_animation_list()
				if not al.is_empty():
					pigeon_ap.play(al[0])

		drops_root = Node3D.new()
		vp.add_child(drops_root)

		var cam := Camera3D.new()
		cam.fov = 40.0
		vp.add_child(cam)
		cam.look_at_from_position(Vector3(0.0, 3.65, 8.6), Vector3(0.0, 1.95, 0.0), Vector3.UP)
		cam.current = true

	func _spawn_initial_drops() -> void:
		_spawn_drop(0, "seed", 3.4)
		_spawn_drop(2, "carrot", 4.6)
		_spawn_drop(1, "seed", 5.6)

	func _spawn_drop(lane_idx: int, kind: String, y_start := 5.8) -> void:
		var node := Node3D.new()
		node.position = Vector3(LANES[lane_idx], y_start, 0.45)
		if kind == "seed":
			var m := Items3D._load_glb("res://assets/models/sunflower_seed.glb")
			if m:
				m.scale = Vector3.ONE * 0.15
				node.add_child(m)
			else:
				Items3D.sph(node, Vector3(0.25, 0.35, 0.2), Items3D.mat(Color(0.24, 0.22, 0.20)), Vector3.ZERO)
		elif kind == "carrot":
			var c := Items3D._load_glb("res://assets/models/veg_carrot.glb")
			if c:
				c.scale = Vector3.ONE * 1.45
				c.rotation = Vector3(0.95, 0.25, 0.35)
				node.add_child(c)
			else:
				Items3D.cyl(node, 0.14, 0.24, 0.65, Items3D.mat(Color(0.94, 0.50, 0.14)), Vector3.ZERO)
		else:
			# Камешек (нужно уклониться!)
			Items3D.sph(node, Vector3(0.36, 0.28, 0.34), Items3D.mat(Color(0.42, 0.42, 0.45), 0.92), Vector3.ZERO)
		drops_root.add_child(node)
		drops.append({"node": node, "lane": lane_idx, "kind": kind, "vy": randf_range(2.2, 3.1)})

	func set_lane(idx: int) -> void:
		if not running:
			return
		lane = clampi(idx, 0, 2)
		target_x = LANES[lane]
		Sfx.play("click", 1.15)

	func step_lane(dir: int) -> void:
		set_lane(lane + dir)

	func reset_game() -> void:
		running = true
		lane = 1
		target_x = 0.0
		score = 0
		caught = 0
		lives = 3
		time_left = 40.0
		combo = 0
		dance_boost = 0.0
		hit_flash = 0.0
		spawn_cd = 0.5
		for d in drops:
			if is_instance_valid(d.node):
				d.node.queue_free()
		drops.clear()
		_spawn_initial_drops()

	func _gui_input(ev: InputEvent) -> void:
		if not running:
			return
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_pick_lane_from_x(ev.position.x)
		elif ev is InputEventScreenTouch and ev.pressed:
			_pick_lane_from_x(ev.position.x)
		elif ev is InputEventScreenDrag:
			_pick_lane_from_x(ev.position.x)
		elif ev is InputEventKey and ev.pressed:
			if ev.keycode in [KEY_LEFT, KEY_A]: step_lane(-1)
			elif ev.keycode in [KEY_RIGHT, KEY_D]: step_lane(1)

	func _pick_lane_from_x(px: float) -> void:
		var u := clampf(px / maxf(1.0, size.x), 0.0, 1.0)
		set_lane(0 if u < 0.34 else (2 if u > 0.66 else 1))

	func _process(delta: float) -> void:
		var dt := minf(delta, 0.05)
		if pigeon_holder:
			pigeon_holder.position.x = lerpf(pigeon_holder.position.x, target_x, 1.0 - exp(-12.0 * dt))
			if dance_boost > 0.0:
				dance_boost = maxf(0.0, dance_boost - dt)
				pigeon_holder.position.y = absf(sin(dance_boost * 14.0)) * 0.42
				pigeon_holder.rotation.y = dance_boost * TAU
				if pigeon_ap:
					pigeon_ap.speed_scale = 1.75
			else:
				pigeon_holder.position.y = lerpf(pigeon_holder.position.y, 0.0, 1.0 - exp(-10.0 * dt))
				pigeon_holder.rotation.y = lerpf(pigeon_holder.rotation.y, 0.0, 1.0 - exp(-8.0 * dt))
				if pigeon_ap:
					pigeon_ap.speed_scale = 1.05
			if hit_flash > 0.0:
				hit_flash = maxf(0.0, hit_flash - dt)
				pigeon_holder.rotation.z = sin(hit_flash * 26.0) * 0.32
			else:
				pigeon_holder.rotation.z = 0.0

		if not running:
			return
		time_left = maxf(0.0, time_left - dt)
		if time_left <= 0.0:
			running = false
			game_finished.emit(score, caught)
			return

		spawn_cd -= dt
		if spawn_cd <= 0.0:
			spawn_cd = randf_range(0.62, 1.05)
			var roll := randf()
			var kind := "pebble" if roll < 0.22 else ("carrot" if roll < 0.42 else "seed")
			_spawn_drop(randi() % 3, kind)

		var alive: Array = []
		for d in drops:
			var n: Node3D = d.node
			if not is_instance_valid(n):
				continue
			n.position.y -= float(d.vy) * dt
			n.rotation.y += 2.6 * dt
			var hit_pigeon := n.position.y <= 1.35 and n.position.y >= 0.15 and absf(n.position.x - pigeon_holder.position.x) < 0.95
			if hit_pigeon:
				if str(d.kind) == "pebble":
					lives -= 1
					combo = 0
					hit_flash = 0.85
					Sfx.play("squeak", 0.75)
					n.queue_free()
					if lives <= 0:
						running = false
						game_finished.emit(score, caught)
						return
				else:
					var pts := 3 if str(d.kind) == "carrot" else 1
					combo += 1
					score += pts + (1 if combo >= 5 else 0)
					caught += 1
					dance_boost = 0.65
					Sfx.play("coin" if pts >= 3 else "pop", 1.15 + minf(0.35, combo * 0.04))
					n.queue_free()
			elif n.position.y < -0.5:
				n.queue_free()
			else:
				alive.append(d)
		drops = alive

static func open_pigeon_game(hud: HUD) -> void:
	var body := hud._open_fullscreen_modal("Танцы с голубем 🐦")
	var top := UI.hb(14)
	var score_lbl := UI.lbl("Очки: 0 • Поймано: 0 • Время: 40 с", 20, UI.BROWN, false, true)
	score_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lives_lbl := UI.lbl("♥ ♥ ♥", 22, UI.RED, false, true)
	top.add_child(score_lbl)
	top.add_child(lives_lbl)
	body.add_child(top)

	var stage := Pigeon3DStage.new()
	body.add_child(stage)

	var hint := UI.lbl("Лови 3D-семечки (+1) и морковки (+3) — уклоняйся от камешков! Нажимай на дорожки или кнопки ниже.", 18, UI.SAGE_D, true, true)
	body.add_child(hint)

	var bot := UI.hb(10)
	var back_btn := UI.btn("← К играм", "", func(): open_hub(hud), "secondary", 58)
	var b_left := UI.btn("◀ Влево", "", func(): stage.set_lane(0), "primary", 58)
	b_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_mid := UI.btn("● Центр", "", func(): stage.set_lane(1), "primary", 58)
	b_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_right := UI.btn("▶ Вправо", "", func(): stage.set_lane(2), "primary", 58)
	b_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var again_btn := UI.btn("Сыграть ещё!", "", Callable(), "accent", 58)
	again_btn.visible = false
	again_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(back_btn)
	bot.add_child(b_left)
	bot.add_child(b_mid)
	bot.add_child(b_right)
	bot.add_child(again_btn)
	body.add_child(bot)

	again_btn.pressed.connect(func():
		again_btn.visible = false
		b_left.visible = true; b_mid.visible = true; b_right.visible = true
		hint.text = "Новый раунд! Лови семечки и морковки!"
		stage.reset_game())

	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	timer.timeout.connect(func():
		if is_instance_valid(score_lbl) and is_instance_valid(stage):
			var c_str := (" • Серия ×%d!" % stage.combo) if stage.combo >= 3 else ""
			score_lbl.text = "Очки: %d • Поймано: %d • Время: %d с%s" % [stage.score, stage.caught, int(ceil(stage.time_left)), c_str]
			var hs := ""
			for i in stage.lives:
				hs += "♥ "
			lives_lbl.text = hs.strip_edges() if hs != "" else "—")
	body.add_child(timer)

	stage.game_finished.connect(func(sc: int, ct: int):
		var coins := clampi(12 + sc * 2, 12, 60)
		var res := Game.finish_minigame("pigeon", sc, coins)
		var rec_t := " 🏆 НОВЫЙ РЕКОРД!" if bool(res.is_record) else ""
		hint.text = "🎉 Голубь станцевал на бис! Очки: %d (поймано %d) • Награда: +%d монет!%s" % [sc, ct, coins, rec_t]
		hud.toast("Танцы с голубем: +%d монет!" % coins)
		b_left.visible = false; b_mid.visible = false; b_right.visible = false
		again_btn.visible = true)

# =====================================================================
#  МИНИ-ИГРА 5: «НАПЁРСТКИ С КРЫСКОЙ (3D)»
#  Игрок прячет шарик под 1 из 3 стаканчиков и перемешивает их,
#  а настоящая 3D-крыска нюхает и РАНДОМНО выбирает стаканчик!
# =====================================================================
class ShellGame3DStage extends SubViewportContainer:
	signal phase_changed(phase: String, info: String)
	signal round_finished(rat_won: bool, rat_pick: int, ball_slot: int)

	const SLOT_X := [-1.65, 0.0, 1.65]
	var vp: SubViewport
	var cam: Camera3D
	var rat_holder: Node3D
	var rat_model: RatModel
	var cups: Array = []          # 3 Node3D стаканчика
	var cup_slot := [0, 1, 2]     # cup_slot[cup_id] = slot (0..2)
	var ball_node: Node3D
	var ball_cup := 1             # под каким cup_id лежит шарик
	var phase := "hide"           # hide / covering / shuffle / rat_think / reveal
	var swaps_done := 0
	var selected_slot := -1       # для ручного клика по 2 стаканчикам
	var swap_queue: Array = []    # [[slot_a, slot_b], ...]
	var active_swap := {}         # {ca, cb, sa, sb, t}
	var cover_t := 0.0
	var think_t := 0.0
	var think_waypoints: Array = []
	var rat_pick_slot := 1
	var reveal_t := 0.0
	var rat_name := "Крыска"
	var _rat_target_x := 0.0
	var _rat_target_z := -1.35
	var _rat_target_yaw := PI
	var _t := 0.0

	func _init() -> void:
		stretch = true
		custom_minimum_size = Vector2(720, 390)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		_build_scene()

	func _build_scene() -> void:
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.size = Vector2i(960, 520)
		add_child(vp)

		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.76, 0.67, 0.56)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.96, 0.90, 0.80)
		env.ambient_light_energy = 0.48
		we.environment = env
		vp.add_child(we)

		var dl := DirectionalLight3D.new()
		dl.light_energy = 0.72
		dl.rotation = Vector3(-0.78, 0.42, 0.0)
		dl.shadow_enabled = true
		vp.add_child(dl)

		# Уютный деревянный столик + мягкий коврик + невысокая подушечка-подиум для крыски (чтобы её всегда было отлично видно!)
		var table := Node3D.new()
		vp.add_child(table)
		var wood_m := Items3D.mat(Color(0.58, 0.42, 0.27), 0.72, "wood")
		var mat_m := Items3D.mat(Color(0.28, 0.48, 0.37), 0.90, "fabric")
		var cush_m := Items3D.mat(Color(0.92, 0.85, 0.73), 0.92, "fabric")
		Items3D.box(table, Vector3(12.0, 0.35, 8.0), wood_m, Vector3(0.0, -0.175, -0.2))
		Items3D.box(table, Vector3(6.4, 0.03, 2.4), mat_m, Vector3(0.0, 0.015, 0.95))
		Items3D.box(table, Vector3(5.6, 0.28, 1.8), cush_m, Vector3(0.0, 0.14, -1.25))
		var back_w := Items3D.box(table, Vector3(16.0, 8.0, 0.2), Items3D.mat(Color(0.72, 0.63, 0.52), 0.96), Vector3(0.0, 3.2, -3.6))
		back_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Настоящая 3D-крыска игрока (с её окрасом, ушками, глазками и нарядом!)
		var rats := Game.live_rats()
		var app: Dictionary = rats[0].get("app", Data.appearance_from_coat("white_stripe")) if not rats.is_empty() else Data.appearance_from_coat("white_stripe")
		rat_name = str(rats[0].get("name", "Тимма")) if not rats.is_empty() else "Тимма"
		rat_holder = Node3D.new()
		rat_holder.position = Vector3(0.0, 0.28, -1.25)
		rat_holder.rotation.y = PI
		vp.add_child(rat_holder)
		rat_model = RatModel.new()
		rat_holder.add_child(rat_model)
		rat_model.build(app)
		rat_model.scale = Vector3.ONE * 1.32
		rat_model.play_clip("Idle_Sniff", 1.0, true)

		# Золотистый сияющий 3D-шарик
		ball_node = Node3D.new()
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.98, 0.76, 0.22)
		gold.metallic = 0.40
		gold.roughness = 0.25
		gold.emission_enabled = true
		gold.emission = Color(0.98, 0.74, 0.20)
		gold.emission_energy_multiplier = 0.35
		Items3D.sph(ball_node, Vector3.ONE * 0.22, gold, Vector3(0.0, 0.22, 0.0))
		vp.add_child(ball_node)

		# 3 аккуратных 3D-стаканчика (невысокие, чтобы НЕ загораживать крыску позади них!)
		var cup_cols := [Color(0.84, 0.38, 0.30), Color(0.24, 0.56, 0.44), Color(0.88, 0.66, 0.22)]
		var cream_trim := Items3D.mat(Color(0.96, 0.93, 0.85), 0.50)
		cups.clear()
		for i in 3:
			var cup := Node3D.new()
			var cm := Items3D.mat(cup_cols[i], 0.42)
			Items3D.cyl(cup, 0.33, 0.46, 0.68, cm, Vector3(0.0, 0.34, 0.0), Vector3.ZERO, 24)
			Items3D.torus(cup, 0.43, 0.48, cream_trim, Vector3(0.0, 0.03, 0.0), Vector3.ZERO)
			Items3D.torus(cup, 0.31, 0.35, cream_trim, Vector3(0.0, 0.67, 0.0), Vector3.ZERO)
			Items3D.sph(cup, Vector3(0.09, 0.055, 0.09), cream_trim, Vector3(0.0, 0.70, 0.0))
			cup.position = Vector3(SLOT_X[i], 0.62, 1.05)
			vp.add_child(cup)
			cups.append(cup)

		cam = Camera3D.new()
		cam.fov = 38.0
		vp.add_child(cam)
		cam.look_at_from_position(Vector3(0.0, 4.15, 6.25), Vector3(0.0, 0.55, -0.05), Vector3.UP)
		cam.current = true
		reset_round()

	func _cup_in_slot(sl: int) -> int:
		for ci in 3:
			if cup_slot[ci] == sl:
				return ci
		return 0

	func reset_round() -> void:
		cup_slot = [0, 1, 2]
		ball_cup = 1
		phase = "hide"
		swaps_done = 0
		selected_slot = -1
		swap_queue.clear()
		active_swap.clear()
		ball_node.visible = true
		ball_node.position = Vector3(SLOT_X[1], 0.02, 1.05)
		for ci in 3:
			cups[ci].position = Vector3(SLOT_X[ci], 0.62, 1.05)
		_rat_target_x = 0.0
		_rat_target_z = -1.25
		_rat_target_yaw = PI
		if rat_model:
			rat_model.play_clip("Idle_Sniff", 1.0, true)
		phase_changed.emit("hide", "Шаг 1: Выбери, под какой стаканчик спрятать шарик (нажми на стаканчик или кнопку 1–3)!")

	func place_ball_in_slot(sl: int) -> void:
		if phase != "hide":
			return
		var s := clampi(sl, 0, 2)
		ball_cup = _cup_in_slot(s)
		ball_node.position = Vector3(SLOT_X[s], 0.02, 1.05)
		phase = "covering"
		cover_t = 0.0
		Sfx.play("pop", 1.15)
		phase_changed.emit("covering", "Накрываем шарик стаканчиками...")

	func queue_swap(sa: int, sb: int) -> void:
		if phase != "shuffle" or sa == sb:
			return
		swap_queue.append([clampi(sa, 0, 2), clampi(sb, 0, 2)])
		swaps_done += 1
		Sfx.play("swish", 1.0 + randf() * 0.15)

	func auto_shuffle(n := 4) -> void:
		if phase != "shuffle":
			return
		var pairs := [[0, 1], [1, 2], [0, 2]]
		var last := -1
		for i in n:
			var idx := randi() % 3
			if idx == last:
				idx = (idx + 1) % 3
			last = idx
			queue_swap(pairs[idx][0], pairs[idx][1])

	func start_rat_guess() -> void:
		if phase != "shuffle":
			return
		if not active_swap.is_empty() or not swap_queue.is_empty():
			return
		phase = "rat_think"
		think_t = 0.0
		# Абсолютно РАНДОМНЫЙ выбор стаканчика крыской (0, 1 или 2)!
		rat_pick_slot = randi() % 3
		var other1 := (rat_pick_slot + 1) % 3
		var other2 := (rat_pick_slot + 2) % 3
		if randf() < 0.5:
			think_waypoints = [other1, other2, rat_pick_slot]
		else:
			think_waypoints = [other2, other1, rat_pick_slot]
		Sfx.play("squeak", 1.18)
		phase_changed.emit("rat_think", "%s внимательно принюхивается к стаканчикам и выбирает..." % rat_name)

	func _gui_input(ev: InputEvent) -> void:
		var pressed := false
		var pos := Vector2.ZERO
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			pressed = true; pos = ev.position
		elif ev is InputEventScreenTouch and ev.pressed:
			pressed = true; pos = ev.position
		if not pressed:
			return
		var u := clampf(pos.x / maxf(1.0, size.x), 0.0, 1.0)
		var sl := 0 if u < 0.35 else (2 if u > 0.65 else 1)
		if phase == "hide":
			place_ball_in_slot(sl)
		elif phase == "shuffle":
			if selected_slot < 0:
				selected_slot = sl
				Sfx.play("click", 1.2)
				phase_changed.emit("shuffle", "Выбран стакан %d — нажми на другой стаканчик, чтобы поменять их местами!" % (sl + 1))
			elif selected_slot == sl:
				selected_slot = -1
			else:
				queue_swap(selected_slot, sl)
				selected_slot = -1
				phase_changed.emit("shuffle", "Перемешано: %d раз(а)! Мешай ещё или жми «Пусть крыска угадает!»" % swaps_done)

	func _process(delta: float) -> void:
		var dt := minf(delta, 0.05)
		_t += dt

		# Плавное движение и анимация 3D-крыски
		if rat_holder:
			var dx := _rat_target_x - rat_holder.position.x
			var dz := _rat_target_z - rat_holder.position.z
			var dist := Vector2(dx, dz).length()
			if dist > 0.04:
				var spd := 3.6
				var step := minf(dist, spd * dt)
				rat_holder.position.x += (dx / dist) * step
				rat_holder.position.z += (dz / dist) * step
				var move_yaw := atan2(-dx, -dz)
				rat_holder.rotation.y = lerp_angle(rat_holder.rotation.y, move_yaw, minf(1.0, dt * 10.0))
				rat_model.play_clip("Walk_Scurry", 1.2)
			else:
				rat_holder.rotation.y = lerp_angle(rat_holder.rotation.y, _rat_target_yaw, minf(1.0, dt * 8.0))
				if phase == "reveal":
					rat_model.play_clip("Rear_Beg", 1.05)
				else:
					rat_model.play_clip("Idle_Sniff", 1.0)

		match phase:
			"hide":
				ball_node.position.y = 0.05 + sin(_t * 4.5) * 0.04
				for ci in 3:
					cups[ci].position.y = 0.62 + sin(_t * 3.0 + ci) * 0.03
			"covering":
				cover_t += dt * 2.2
				var u := clampf(cover_t, 0.0, 1.0)
				for ci in 3:
					cups[ci].position.y = lerpf(0.62, 0.02, smoothstep(0.0, 1.0, u))
				if u >= 1.0:
					ball_node.visible = false
					phase = "shuffle"
					phase_changed.emit("shuffle", "Шаг 2: Перемешай стаканчики (кнопками ниже или нажатием по 2 стаканчикам), затем дай крыске угадать!")
			"shuffle":
				# Выполнение очереди плавных дуговых обменов стаканчиков
				if active_swap.is_empty() and not swap_queue.is_empty():
					var pair: Array = swap_queue.pop_front()
					var sa: int = pair[0]
					var sb: int = pair[1]
					var ca := _cup_in_slot(sa)
					var cb := _cup_in_slot(sb)
					active_swap = {"ca": ca, "cb": cb, "sa": sa, "sb": sb, "t": 0.0}
				if not active_swap.is_empty():
					active_swap.t = minf(1.0, float(active_swap.t) + dt * 3.1)
					var u := smoothstep(0.0, 1.0, float(active_swap.t))
					var xa: float = SLOT_X[int(active_swap.sa)]
					var xb: float = SLOT_X[int(active_swap.sb)]
					var ca: int = int(active_swap.ca)
					var cb: int = int(active_swap.cb)
					cups[ca].position = Vector3(lerpf(xa, xb, u), 0.02, 1.05 + sin(u * PI) * 0.50)
					cups[cb].position = Vector3(lerpf(xb, xa, u), 0.02, 1.05 - sin(u * PI) * 0.50)
					# Крыска с интересом следит взглядом за движущимися стаканчиками!
					_rat_target_yaw = PI + (cups[ca].position.x * 0.18)
					if float(active_swap.t) >= 1.0:
						cup_slot[ca] = int(active_swap.sb)
						cup_slot[cb] = int(active_swap.sa)
						cups[ca].position = Vector3(SLOT_X[cup_slot[ca]], 0.02, 1.05)
						cups[cb].position = Vector3(SLOT_X[cup_slot[cb]], 0.02, 1.05)
						active_swap.clear()
				# Подсветка выбранного стаканчика лёгким приподнятием
				for ci in 3:
					if active_swap.is_empty():
						var want_y := 0.20 if cup_slot[ci] == selected_slot else 0.02
						cups[ci].position.y = lerpf(cups[ci].position.y, want_y, minf(1.0, dt * 12.0))
			"rat_think":
				think_t += dt
				var step_i := clampi(int(floor(think_t / 0.85)), 0, 2)
				var wp_slot: int = think_waypoints[step_i]
				_rat_target_x = SLOT_X[wp_slot]
				_rat_target_z = -0.82 if step_i == 2 else -1.18
				_rat_target_yaw = PI
				if think_t >= 2.55:
					phase = "reveal"
					reveal_t = 0.0
					var ball_sl: int = cup_slot[ball_cup]
					ball_node.position = Vector3(SLOT_X[ball_sl], 0.02, 1.05)
					ball_node.visible = true
					var won := (rat_pick_slot == ball_sl)
					if won:
						Sfx.play("sparkle")
					else:
						Sfx.play("pop", 0.92)
					round_finished.emit(won, rat_pick_slot, ball_sl)
			"reveal":
				reveal_t = minf(1.6, reveal_t + dt)
				var pick_ci := _cup_in_slot(rat_pick_slot)
				cups[pick_ci].position.y = lerpf(0.02, 0.78, smoothstep(0.0, 0.45, reveal_t))
				if reveal_t > 0.65 and pick_ci != ball_cup:
					cups[ball_cup].position.y = lerpf(0.02, 0.78, smoothstep(0.65, 1.10, reveal_t))

static func open_shells(hud: HUD) -> void:
	Sfx.play_voice_first_or_comment("game_shells", 90.0, true)
	var body := hud._open_fullscreen_modal("Напёрстки с крыской (3D) 🎩")
	var stats := {"rounds": 0, "rat_wins": 0, "player_wins": 0}
	var top := UI.hb(14)
	var score_lbl := UI.lbl("Раундов: 0 • Крыска угадала: 0 • Перехитрил(а): 0", 20, UI.BROWN, false, true)
	score_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(score_lbl)
	body.add_child(top)

	var stage := ShellGame3DStage.new()
	body.add_child(stage)

	var hint := UI.lbl("Шаг 1: Выбери, под какой стаканчик спрятать золотой шарик!", 18, UI.SAGE_D, true, true)
	body.add_child(hint)

	var bot := UI.hb(8)
	bot.add_child(UI.btn("← К играм", "", func(): open_hub(hud), "secondary", 56))
	var hide_btns := UI.hb(8)
	hide_btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in 3:
		var si: int = i
		var hb := UI.btn("Спрятать в %d" % (i + 1), "", func(): stage.place_ball_in_slot(si), "primary", 56)
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hide_btns.add_child(hb)
	bot.add_child(hide_btns)

	var shuf_btns := UI.hb(6)
	shuf_btns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shuf_btns.visible = false
	for pair_info in [["↔ 1–2", 0, 1], ["↔ 2–3", 1, 2], ["↔ 1–3", 0, 2]]:
		var sa: int = pair_info[1]
		var sb: int = pair_info[2]
		var b := UI.btn(str(pair_info[0]), "", func():
			stage.queue_swap(sa, sb)
			hint.text = "Перемешано: %d раз(а)! Мешай ещё или жми «Угадывай!»" % stage.swaps_done, "secondary", 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shuf_btns.add_child(b)
	var auto_b := UI.btn("🎲 Мешать", "", func():
		stage.auto_shuffle(4)
		hint.text = "Стаканчики кружатся! Когда остановятся — жми «Угадывай!»", "secondary", 56)
	auto_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shuf_btns.add_child(auto_b)
	var guess_b := UI.btn("Пусть угадает! →", "", func():
		if stage.swaps_done == 0:
			stage.auto_shuffle(3)
			hint.text = "Чуть перемешаем и сразу дадим крыске выбрать!"
			return
		stage.start_rat_guess(), "primary", 56)
	guess_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shuf_btns.add_child(guess_b)
	bot.add_child(shuf_btns)

	var again_btn := UI.btn("Сыграть ещё раунд!", "", func():
		stage.reset_round(), "accent", 56)
	again_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again_btn.visible = false
	bot.add_child(again_btn)
	body.add_child(bot)

	stage.phase_changed.connect(func(ph: String, info: String):
		hint.text = info
		hide_btns.visible = (ph == "hide")
		shuf_btns.visible = (ph == "shuffle")
		again_btn.visible = (ph == "reveal"))

	stage.round_finished.connect(func(rat_won: bool, pick_sl: int, ball_sl: int):
		stats.rounds = int(stats.rounds) + 1
		if rat_won:
			stats.rat_wins = int(stats.rat_wins) + 1
		else:
			stats.player_wins = int(stats.player_wins) + 1
		var coins := 10 if rat_won else 6
		var res := Game.finish_minigame("shells", int(stats.rounds), coins)
		if not Game.live_rats().is_empty():
			var r0: Dictionary = Game.live_rats()[0]
			Game.change_trust(r0, 2.5 if rat_won else 1.2)
			if rat_won:
				Game.add_diary_entry(r0, "Угадал(а) стаканчик с шариком в игре «Напёрстки»! 🎩")
		score_lbl.text = "Раундов: %d • Крыска угадала: %d • Перехитрил(а): %d" % [int(stats.rounds), int(stats.rat_wins), int(stats.player_wins)]
		if rat_won:
			hint.text = "🎉 %s выбрал(а) стакан %d и НАШЁЛ(ЛА) шарик! Умница! +%d монет и +доверие!" % [stage.rat_name, pick_sl + 1, coins]
			Sfx.play_voice_comment("shells_win", 3.0, true)
		else:
			hint.text = "😄 %s выбрал(а) стакан %d (пусто!), а шарик был под %d! Ты перехитрил(а) питомца! +%d монет!" % [stage.rat_name, pick_sl + 1, ball_sl + 1, coins]
			Sfx.play_voice_comment("shells_miss", 3.0, true)
		again_btn.visible = true
		shuf_btns.visible = false
		hide_btns.visible = false
		hud.refresh_soft())

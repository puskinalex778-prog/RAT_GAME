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
	var body := hud._open_modal("Мини-игры с крысками 🎮", Vector2(820, 560))
	body.add_child(UI.lbl("Играй вместе с питомцами — зарабатывай монеты, повышай радость крысок и выполняй ежедневные задания!", 19, UI.SAGE_D, true, true))

	var games := [
		{
			"id": "runner",
			"title": "1. Бег за семечками",
			"desc": "Крыска бежит по уютной дорожке, собирает золотые семечки и перепрыгивает препятствия (поддерживается двойной прыжок!).",
			"icon": "icons/pellet_food",
			"open": func(): open_runner(hud),
		},
		{
			"id": "maze",
			"title": "2. Картонный лабиринт",
			"desc": "Помоги крыске найти путь по лабиринту к заветной миске с угощением, собирая по дороге вкусные семечки.",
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
	]

	for g in games:
		var card := UI.card(Color(1, 1, 1, 0.84), 14)
		var row := UI.hb(14)
		row.add_child(UI.icon(g.icon, 66))
		var vb := UI.vb(4)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var best := Game.minigame_best(g.id)
		var rec_s := (" • Рекорд: %d" % best) if best > 0 else ""
		vb.add_child(UI.lbl(str(g.title) + rec_s, 21, UI.BROWN, true, true))
		vb.add_child(UI.lbl(str(g.desc), 16, UI.BROWN.lightened(0.18)))
		row.add_child(vb)
		var fn: Callable = g.open
		row.add_child(UI.btn("Играть →", "", fn, "primary", 56))
		card.add_child(row)
		body.add_child(card)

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

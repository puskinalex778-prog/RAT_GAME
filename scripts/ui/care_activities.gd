class_name CareActivities
extends RefCounted
## Интерактивный уход за крысками:
## 1) Кормление с выбором корма из инвентаря и живой миской
## 2) Долив воды нажатием/удержанием прямо по поилке
## 3) Двухэтапная уборка (выгрести старый наполнитель → насыпать свежий из инвентаря) + мытьё губкой

# =====================================================================
#  1. ИНТЕРАКТИВНОЕ КОРМЛЕНИЕ ИЗ ИНВЕНТАРЯ
# =====================================================================
class BowlCanvas extends Control:
	var particles: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(320, 175)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS

	func spawn_drop(col: Color) -> void:
		for i in 12:
			particles.append({
				"x": size.x * 0.5 + randf_range(-52.0, 52.0),
				"y": 12.0 + randf_range(-8.0, 18.0),
				"vy": randf_range(95.0, 175.0),
				"col": col,
				"r": randf_range(5.0, 9.0),
				"life": 0.65,
			})
		queue_redraw()

	func _process(delta: float) -> void:
		if particles.is_empty():
			return
		var alive: Array = []
		for p in particles:
			p.y += float(p.vy) * delta
			p.vy += 320.0 * delta
			p.life -= delta
			if float(p.life) > 0.0 and float(p.y) < size.y * 0.72:
				alive.append(p)
		particles = alive
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var cy := h * 0.64
		# Тёплая подстилка
		draw_rect(Rect2(0, 0, w, h), Color(0.95, 0.90, 0.80), true)
		draw_rect(Rect2(4, 4, w - 8, h - 8), Color(0.84, 0.76, 0.63), false, 3.0)
		# Тень миски
		draw_set_transform(Vector2(cx, cy + 16), 0.0, Vector2(1.0, 0.38))
		draw_circle(Vector2.ZERO, 108.0, Color(0.25, 0.18, 0.12, 0.22))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Керамический корпус миски
		draw_rect(Rect2(cx - 94, cy - 10, 188, 36), Color(0.26, 0.50, 0.44), true)
		draw_set_transform(Vector2(cx, cy + 24), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 94.0, Color(0.22, 0.44, 0.38))
		draw_set_transform(Vector2(cx, cy - 10), 0.0, Vector2(1.0, 0.38))
		draw_circle(Vector2.ZERO, 98.0, Color(0.32, 0.58, 0.51))
		draw_circle(Vector2.ZERO, 84.0, Color(0.88, 0.84, 0.78))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var b: Dictionary = Game.state.cage.bowl
		var pellets := float(b.pellets)
		var count_p := int(round(pellets / 100.0 * 24.0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 42
		for i in count_p:
			var ang := rng.randf() * TAU
			var rad := sqrt(rng.randf()) * 64.0
			var px := cx + cos(ang) * rad
			var py := cy - 12.0 + sin(ang) * rad * 0.32 - (1.0 - rad / 70.0) * 10.0
			var col := Color(0.52, 0.35, 0.21) if i % 2 == 0 else Color(0.42, 0.28, 0.17)
			draw_circle(Vector2(px, py), 7.5, col)
		if int(b.veg) > 0:
			draw_rect(Rect2(cx - 42, cy - 26, 26, 11), Color(0.94, 0.50, 0.15), true)
			draw_circle(Vector2(cx + 26, cy - 22), 10.0, Color(0.26, 0.54, 0.25))
			draw_circle(Vector2(cx + 38, cy - 18), 8.0, Color(0.64, 0.82, 0.48))
		if int(b.fruit) > 0:
			draw_circle(Vector2(cx - 10, cy - 22), 8.0, Color(0.26, 0.30, 0.68))
			draw_circle(Vector2(cx + 6, cy - 25), 8.0, Color(0.26, 0.30, 0.68))
			draw_rect(Rect2(cx - 24, cy - 16, 22, 9), Color(0.95, 0.88, 0.66), true)
		# Падающие частицы корма
		for p in particles:
			draw_circle(Vector2(float(p.x), float(p.y)), float(p.r), p.col)

static func open_feed(hud: HUD) -> void:
	var body := hud._open_modal("Покормить питомцев (инвентарь)", Vector2(820, 580))
	var bowl_vis := BowlCanvas.new()
	body.add_child(bowl_vis)

	var b: Dictionary = Game.state.cage.bowl
	var status_lbl := UI.lbl("В миске: корм %d%% • овощи: %d • фрукты: %d" % [int(b.pellets), int(b.veg), int(b.fruit)], 19, UI.SAGE_D, true, true)
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(status_lbl)

	body.add_child(UI.lbl("Выбери, чем наполнить миску из твоего инвентаря:", 19, UI.BROWN, false, true))

	var list_box := UI.vb(8)
	body.add_child(list_box)

	var rebuild_list := Callable()
	rebuild_list = func():
		UI.clear(list_box)
		var cb: Dictionary = Game.state.cage.bowl
		status_lbl.text = "В миске: корм %d%% • овощи: %d • фрукты: %d" % [int(cb.pellets), int(cb.veg), int(cb.fruit)]
		bowl_vis.queue_redraw()
		var drop_cols := {
			"pellets": Color(0.52, 0.35, 0.21), "veg": Color(0.92, 0.50, 0.16),
			"fruit": Color(0.28, 0.32, 0.72), "seeds": Color(0.84, 0.72, 0.42),
			"drops": Color(0.98, 0.92, 0.82), "treat": Color(0.90, 0.60, 0.26),
		}
		for fid in ["pellets", "veg", "fruit", "seeds", "drops", "treat"]:
			var f: Dictionary = Data.FOODS[fid]
			var have := int(Game.state.food.get(fid, 0))
			var card := UI.card(Color(1, 1, 1, 0.82) if have > 0 else Color(0.94, 0.90, 0.85, 0.75), 10)
			var row := UI.hb(12)
			row.add_child(UI.icon(f.icon, 52))
			var info := UI.vb(2)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_child(UI.lbl("%s (в инвентаре: %d)" % [f.name, have], 19, UI.BROWN, true, true))
			info.add_child(UI.lbl(f.desc, 15, UI.BROWN.lightened(0.2)))
			row.add_child(info)
			var key: String = fid
			if have > 0:
				row.add_child(UI.btn("Насыпать", "", func():
					var res := Game.give_food_to_bowl(key)
					hud.toast(str(res.msg))
					if bool(res.ok):
						bowl_vis.spawn_drop(drop_cols.get(key, Color.ORANGE))
					rebuild_list.call(), "primary", 48))
			else:
				row.add_child(UI.btn("Купить →", "", func():
					hud.open_shop("food"), "accent", 48))
			card.add_child(row)
			list_box.add_child(card)

	rebuild_list.call()

	var foot := UI.hb(10)
	foot.add_child(UI.btn("В магазин за кормом", "icons/shop", func(): hud.open_shop("food"), "secondary", 50))
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot.add_child(sp)
	foot.add_child(UI.btn("Готово", "", func(): hud._close_modal(), "primary", 50))
	body.add_child(foot)

# =====================================================================
#  2. ИНТЕРАКТИВНАЯ ПОИЛКА (НАЖИМАЙ / ДЕРЖИ, ЧТОБЫ НАЛИТЬ ВОДУ!)
# =====================================================================
class WaterBottleCanvas extends Control:
	signal finished(perfect: bool)
	var pouring := false
	var done := false
	var wave_t := 0.0
	var bubbles: Array = []
	var _sfx_cd := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(540, 320)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP

	func start_pour() -> void:
		if done:
			return
		pouring = true
		Sfx.play("water")

	func stop_pour() -> void:
		if not pouring:
			return
		pouring = false
		var lvl := float(Game.state.cage.water.level)
		if lvl >= 90.0 and not done:
			done = true
			finished.emit(lvl >= 94.0)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				start_pour()
			else:
				stop_pour()
		elif ev is InputEventScreenTouch:
			if ev.pressed:
				start_pour()
			else:
				stop_pour()

	func _process(delta: float) -> void:
		wave_t += delta * 5.0
		if pouring and not done:
			_sfx_cd -= delta
			if _sfx_cd <= 0.0:
				_sfx_cd = 0.55
				Sfx.play("water", 1.0 + float(Game.state.cage.water.level) * 0.003)
			var lvl := Game.pour_water_step(34.0 * delta)
			if randf() < 0.45:
				bubbles.append({"x": size.x * 0.5 + randf_range(-34.0, 34.0), "y": size.y * 0.72, "r": randf_range(3.0, 7.0), "vy": randf_range(55.0, 110.0)})
			if lvl >= 99.5:
				pouring = false
				done = true
				finished.emit(true)
		var next_b: Array = []
		for b in bubbles:
			b.y -= float(b.vy) * delta
			if float(b.y) > size.y * 0.22:
				next_b.append(b)
		bubbles = next_b
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		# Фон карточки
		draw_rect(Rect2(0, 0, w, h), Color(0.93, 0.96, 0.97), true)
		draw_rect(Rect2(4, 4, w - 8, h - 8), Color(0.55, 0.72, 0.78), false, 3.0)

		var bh := clampf(h - 110.0, 160.0, 320.0)
		var bw := bh * 0.56
		var bx := cx - bw * 0.5
		var by := (h - bh) * 0.44
		var lvl := clampf(float(Game.state.cage.water.level) / 100.0, 0.0, 1.0)

		# Струя воды сверху, когда игрок льёт воду!
		if pouring:
			draw_rect(Rect2(cx - 7, 6, 14, by + bh * (1.0 - lvl) + 8), Color(0.32, 0.68, 0.92, 0.85), true)
			draw_circle(Vector2(cx, by + bh * (1.0 - lvl)), 10.0 + sin(wave_t * 2.0) * 3.0, Color(0.65, 0.88, 0.98, 0.75))

		# Зелёная зона «идеальный уровень»
		var ideal_y := by + bh * 0.06
		draw_rect(Rect2(bx - 18, ideal_y, bw + 36, bh * 0.10), Color(0.32, 0.68, 0.42, 0.25), true)
		draw_line(Vector2(bx - 22, ideal_y), Vector2(bx + bw + 22, ideal_y), Color(0.24, 0.58, 0.34), 2.5)

		# Прозрачная колба поилки
		draw_rect(Rect2(bx, by, bw, bh), Color(0.88, 0.95, 0.98, 0.75), true)
		# Вода внутри колбы
		var wh := bh * lvl
		if wh > 2.0:
			var wy := by + bh - wh
			draw_rect(Rect2(bx + 4, wy, bw - 8, wh - 2), Color(0.34, 0.70, 0.90, 0.82), true)
			# Блик на поверхности воды
			var pts := PackedVector2Array()
			for i in 12:
				var u := float(i) / 11.0
				pts.append(Vector2(bx + 4 + u * (bw - 8), wy + sin(wave_t + u * 6.0) * (3.5 if pouring else 1.2)))
			draw_polyline(pts, Color(0.85, 0.96, 1.0), 3.0)

		# Пузырьки
		for b in bubbles:
			draw_circle(Vector2(float(b.x), float(b.y)), float(b.r), Color(0.90, 0.98, 1.0, 0.8))

		# Контур колбы и деления
		draw_rect(Rect2(bx, by, bw, bh), Color(0.35, 0.52, 0.58), false, 3.5)
		for m in 4:
			var my := by + (m + 1) * bh * 0.2
			draw_line(Vector2(bx + bw - 18, my), Vector2(bx + bw - 4, my), Color(0.35, 0.52, 0.58), 2.0)

		# Крышка и носик
		draw_rect(Rect2(bx - 6, by - 22, bw + 12, 24), Color(0.28, 0.52, 0.39), true)
		draw_rect(Rect2(bx - 4, by + bh, bw + 8, 22), Color(0.28, 0.52, 0.39), true)
		draw_line(Vector2(cx, by + bh + 22), Vector2(cx - 28, by + bh + 52), Color(0.62, 0.65, 0.68), 8.0)
		draw_circle(Vector2(cx - 28, by + bh + 52), 5.0, Color(0.82, 0.85, 0.88))

static func open_water(hud: HUD) -> void:
	var body := hud._open_fullscreen_modal("Поилка — налей свежую воду 💧")
	var info := UI.lbl("Нажми и удерживай прямо на поилку (или кнопку ниже), чтобы налить свежей воды до зелёной отметки!", 20, UI.BROWN, true, false)
	body.add_child(info)

	var canvas := WaterBottleCanvas.new()
	body.add_child(canvas)

	var pct_lbl := UI.lbl("Вода: %d%%" % int(Game.state.cage.water.level), 22, UI.SAGE_D, false, true)
	pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(pct_lbl)

	var bot := UI.hb(12)
	var pour_btn := UI.btn("💧 Удерживай, чтобы лить воду", "", Callable(), "primary", 64)
	pour_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pour_btn.button_down.connect(func(): canvas.start_pour())
	pour_btn.button_up.connect(func(): canvas.stop_pour())
	bot.add_child(pour_btn)
	bot.add_child(UI.btn("Наполнить сразу", "", func():
		var msg := Game.finish_water_pour(false)
		hud.toast(msg)
		hud._close_modal(), "secondary", 64))
	body.add_child(bot)

	# Обновляем процент на экране пока открыто окно
	var updater := Timer.new()
	updater.wait_time = 0.08
	updater.autostart = true
	updater.timeout.connect(func():
		if is_instance_valid(pct_lbl):
			pct_lbl.text = "Уровень воды: %d%% • Свежесть: %d%%" % [int(Game.state.cage.water.level), int(Game.state.cage.water.fresh)])
	body.add_child(updater)

	canvas.finished.connect(func(perfect: bool):
		var msg := Game.finish_water_pour(perfect)
		hud.toast(msg)
		if is_instance_valid(pour_btn):
			pour_btn.text = "✓ Поилка полная! Готово"
			pour_btn.disabled = true
		if is_instance_valid(info):
			info.text = msg)

# =====================================================================
#  3. ИНТЕРАКТИВНАЯ УБОРКА И ЗАМЕНА НАПОЛНИТЕЛЯ (2 ЭТАПА!)
# =====================================================================
class CleanTrayCanvas extends Control:
	signal stage_complete(stage: int)
	var area_id := "litter"
	var two_stage := true
	var stage := 1 # 1 = выгрести грязь/старый наполнитель, 2 = насыпать свежий наполнитель
	var spots: Array = []
	var fill_cells: Array = []
	var sparkles: Array = []
	var pointer_pos := Vector2(-200, -200)
	var active_drag := false
	var tool_bob := 0.0
	var scooped_flash := 0.0

	func _init(p_area := "litter") -> void:
		area_id = p_area
		two_stage = p_area in ["litter", "tray"]
		custom_minimum_size = Vector2(640, 320)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _ready() -> void:
		call_deferred("_init_spots")

	func _init_spots() -> void:
		spots.clear()
		var w := maxf(size.x, 520.0)
		var h := maxf(size.y, 250.0)
		var n := 9 if two_stage else 8
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in n:
			var col := i % 3
			var row := i / 3
			var x := lerpf(78.0, w - 78.0, (col + 0.5) / 3.0) + rng.randf_range(-28.0, 28.0)
			var y := lerpf(56.0, h - 56.0, (row + 0.5) / 3.0) + rng.randf_range(-18.0, 18.0)
			spots.append({"pos": Vector2(x, y), "r": rng.randf_range(22.0, 30.0), "clean": false})
		fill_cells.clear()
		for gx in 5:
			for gy in 2:
				fill_cells.append({
					"rect": Rect2(32.0 + gx * ((w - 64.0) / 5.0), 30.0 + gy * ((h - 60.0) / 2.0), (w - 64.0) / 5.0, (h - 60.0) / 2.0),
					"filled": false,
				})
		queue_redraw()

	func start_stage_2() -> void:
		stage = 2
		queue_redraw()

	func progress_ratio() -> float:
		if stage == 1:
			if spots.is_empty():
				return 0.0
			var c := 0
			for s in spots:
				if bool(s.clean):
					c += 1
			return float(c) / float(spots.size())
		else:
			if fill_cells.is_empty():
				return 0.0
			var f := 0
			for fc in fill_cells:
				if bool(fc.filled):
					f += 1
			return float(f) / float(fill_cells.size())

	func _touch_at(pos: Vector2) -> void:
		pointer_pos = pos
		if stage == 1:
			var cleaned_now := false
			for s in spots:
				if not bool(s.clean) and pos.distance_to(s.pos) <= float(s.r) + 28.0:
					s.clean = true
					cleaned_now = true
					_pop(s.pos, Color(0.95, 0.96, 1.0) if not two_stage else Color(0.75, 0.62, 0.44))
			if cleaned_now:
				scooped_flash = 0.35
				Sfx.play("pop", randf_range(0.95, 1.2))
				if progress_ratio() >= 0.999:
					stage_complete.emit(1)
		elif stage == 2:
			var filled_now := false
			for fc in fill_cells:
				if not bool(fc.filled) and (fc.rect as Rect2).grow(14.0).has_point(pos):
					fc.filled = true
					filled_now = true
					_pop((fc.rect as Rect2).get_center(), Color(0.86, 0.72, 0.46))
			if filled_now:
				Sfx.play("crunch", randf_range(0.95, 1.15))
				if progress_ratio() >= 0.999:
					stage_complete.emit(2)
		queue_redraw()

	func pour_next_batch() -> void:
		if stage != 2:
			return
		var did := 0
		for fc in fill_cells:
			if not bool(fc.filled):
				fc.filled = true
				_pop((fc.rect as Rect2).get_center(), Color(0.86, 0.72, 0.46))
				did += 1
				if did >= 2:
					break
		if did > 0:
			Sfx.play("crunch")
			queue_redraw()
			if progress_ratio() >= 0.999:
				stage_complete.emit(2)

	func _pop(p: Vector2, col: Color) -> void:
		for i in 6:
			var a := randf() * TAU
			sparkles.append({"pos": p, "vel": Vector2(cos(a), sin(a)) * randf_range(35.0, 95.0), "col": col, "life": 0.45})

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			active_drag = ev.pressed
			if ev.pressed:
				_touch_at(ev.position)
		elif ev is InputEventMouseMotion and active_drag:
			_touch_at(ev.position)
		elif ev is InputEventScreenTouch:
			active_drag = ev.pressed
			if ev.pressed:
				_touch_at(ev.position)
		elif ev is InputEventScreenDrag:
			_touch_at(ev.position)

	func _process(delta: float) -> void:
		tool_bob += delta * 3.5
		if scooped_flash > 0.0:
			scooped_flash = maxf(0.0, scooped_flash - delta)
		var alive: Array = []
		for sp in sparkles:
			sp.pos += sp.vel * delta
			sp.life -= delta
			if float(sp.life) > 0.0:
				alive.append(sp)
		sparkles = alive
		queue_redraw()

	func _draw_scoop(pos: Vector2, tilted: bool) -> void:
		# Рисуем наглядный совочек (деревянная ручка + зелёный совок с прорезями!)
		var ang := -0.45 if tilted else -0.25
		draw_set_transform(pos, ang, Vector2.ONE)
		# Тень под совком
		draw_circle(Vector2(6, 10), 28.0, Color(0.18, 0.13, 0.08, 0.20))
		# Деревянная ручка
		draw_rect(Rect2(14, -9, 54, 18), Color(0.72, 0.50, 0.28), true)
		draw_rect(Rect2(14, -9, 54, 18), Color(0.46, 0.30, 0.16), false, 2.5)
		draw_circle(Vector2(68, 0), 9.0, Color(0.72, 0.50, 0.28))
		# Лопатка-совок
		var poly := PackedVector2Array([
			Vector2(-38, -24), Vector2(18, -18), Vector2(18, 18), Vector2(-38, 24), Vector2(-46, 0)
		])
		draw_colored_polygon(poly, Color(0.32, 0.56, 0.43))
		draw_polyline(poly + PackedVector2Array([poly[0]]), Color(0.20, 0.38, 0.28), 3.0)
		# Прорези-решётка совочка
		for sy in [-11.0, 0.0, 11.0]:
			draw_line(Vector2(-30, sy), Vector2(6, sy), Color(0.86, 0.92, 0.88), 3.0)
		# Комочки внутри совочка в момент уборки!
		if scooped_flash > 0.0:
			draw_circle(Vector2(-16, -4), 8.0, Color(0.48, 0.38, 0.26))
			draw_circle(Vector2(-4, 6), 6.5, Color(0.56, 0.46, 0.32))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_bag(pos: Vector2) -> void:
		# Пакет со свежим золотистым наполнителем
		draw_set_transform(pos, -0.55, Vector2.ONE)
		draw_rect(Rect2(-26, -34, 52, 64), Color(0.84, 0.70, 0.46), true)
		draw_rect(Rect2(-26, -34, 52, 64), Color(0.56, 0.42, 0.24), false, 3.0)
		draw_rect(Rect2(-22, -10, 44, 18), Color(0.32, 0.54, 0.40), true)
		# Сыплющиеся золотистые опилки
		for i in 5:
			draw_circle(Vector2(-34 - i * 4, 24 + (i % 3) * 7), 4.5, Color(0.92, 0.80, 0.52))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_sponge(pos: Vector2) -> void:
		draw_set_transform(pos, -0.18, Vector2.ONE)
		draw_rect(Rect2(-32, -20, 64, 40), Color(0.96, 0.82, 0.28), true)
		draw_rect(Rect2(-32, -20, 64, 11), Color(0.28, 0.58, 0.46), true)
		draw_rect(Rect2(-32, -20, 64, 40), Color(0.62, 0.48, 0.16), false, 2.5)
		draw_circle(Vector2(-14, 6), 5.0, Color(0.95, 0.98, 1.0, 0.85))
		draw_circle(Vector2(18, -14), 6.5, Color(0.95, 0.98, 1.0, 0.85))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# Бортик поддона/лотка
		draw_rect(Rect2(0, 0, w, h), Color(0.45, 0.56, 0.47), true)
		var base_bg := Color(0.76, 0.67, 0.53) if (two_stage and stage == 1) else (Color(0.88, 0.85, 0.78) if two_stage else Color(0.84, 0.72, 0.54))
		draw_rect(Rect2(16, 16, w - 32, h - 32), base_bg, true)

		if stage == 1:
			for s in spots:
				if bool(s.clean):
					continue
				var p: Vector2 = s.pos
				var r := float(s.r)
				if two_stage:
					draw_circle(p, r, Color(0.48, 0.38, 0.26, 0.90))
					draw_circle(p + Vector2(-7, -5), r * 0.55, Color(0.38, 0.29, 0.20, 0.90))
					draw_circle(p + Vector2(8, 5), r * 0.48, Color(0.56, 0.46, 0.32, 0.85))
				else:
					draw_circle(p, r * 0.85, Color(0.52, 0.42, 0.30, 0.72))
					draw_circle(p + Vector2(6, -4), r * 0.42, Color(0.62, 0.52, 0.38, 0.75))
		elif stage == 2:
			for fc in fill_cells:
				var rc: Rect2 = fc.rect
				if bool(fc.filled):
					draw_rect(rc.grow(-2.0), Color(0.82, 0.69, 0.46), true)
					draw_circle(rc.get_center() + Vector2(-18, -10), 8.0, Color(0.89, 0.78, 0.56))
					draw_circle(rc.get_center() + Vector2(16, 12), 7.0, Color(0.76, 0.62, 0.40))
				else:
					draw_rect(rc.grow(-4.0), Color(0.75, 0.72, 0.66, 0.40), false, 2.5)

		for sp in sparkles:
			draw_circle(sp.pos, 7.0 * (float(sp.life) / 0.45), sp.col)

		# Инструмент (совочек / пакет / губка) ВСЕГДА виден и следует за пальцем/мышкой!
		var tpos := pointer_pos if (pointer_pos.x > 0.0 and pointer_pos.y > 0.0) else Vector2(w - 115.0, h - 74.0 + sin(tool_bob) * 6.0)
		if two_stage and stage == 1:
			_draw_scoop(tpos, active_drag)
		elif two_stage and stage == 2:
			_draw_bag(tpos)
		else:
			_draw_sponge(tpos)

static func open_clean(hud: HUD, area: String) -> void:
	var title: String = Game.CLEAN_AREAS.get(area, "Уборка")
	var two_stage := area in ["litter", "tray"]
	var body := hud._open_fullscreen_modal("Уборка: " + title)

	var step_lbl := UI.lbl(
		"Шаг 1 из 2: Веди совочек пальцем (или нажимай) по грязным комочкам, чтобы выгрести старый наполнитель!" if two_stage
		else "Веди губку пальцем (или нажимай) по пятнам и крошкам, чтобы навести чистоту!",
		20, UI.BROWN, true, true)
	body.add_child(step_lbl)

	var bar := UI.bar(0.0, UI.SAGE, 22, 420)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(bar)

	var canvas := CleanTrayCanvas.new(area)
	body.add_child(canvas)

	var action_row := UI.hb(12)
	var pour_btn := UI.btn("Насыпать свежий наполнитель", "icons/sponge", func(): canvas.pour_next_batch(), "primary", 58)
	pour_btn.visible = false
	pour_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shop_btn := UI.btn("Купить наполнитель в магазине →", "icons/shop", func(): hud.open_shop("food"), "accent", 58)
	shop_btn.visible = false
	shop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var quick_btn := UI.btn("Завершить сразу", "", func():
		var res := Game.finish_interactive_clean(area, two_stage)
		hud.toast(str(res.msg))
		if bool(res.get("need_shop", false)):
			hud.open_shop("food")
		else:
			hud._close_modal(), "secondary", 58)
	var done_btn := UI.btn("Отлично! Вернуться в комнату", "", func(): hud._close_modal(), "primary", 58)
	done_btn.visible = false
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_child(pour_btn)
	action_row.add_child(shop_btn)
	action_row.add_child(quick_btn)
	action_row.add_child(done_btn)
	body.add_child(action_row)

	var updater := Timer.new()
	updater.wait_time = 0.08
	updater.autostart = true
	updater.timeout.connect(func():
		if is_instance_valid(bar) and is_instance_valid(canvas):
			bar.value = canvas.progress_ratio() * 100.0)
	body.add_child(updater)

	canvas.stage_complete.connect(func(st: int):
		if st == 1 and two_stage:
			var have_bed := int(Game.state.food.get("bedding", 0))
			if have_bed <= 0:
				step_lbl.text = "Старый наполнитель убран! Но пачки «Свежего наполнителя» закончились — купи их в магазине."
				shop_btn.visible = true
			else:
				step_lbl.text = "Шаг 2 из 2: Води пальцем по поддону или жми кнопку, чтобы насыпать свежий наполнитель (в запасе: %d)!" % have_bed
				canvas.start_stage_2()
				pour_btn.visible = true
		else:
			pour_btn.visible = false
			quick_btn.visible = false
			var res := Game.finish_interactive_clean(area, two_stage)
			step_lbl.text = "✓ " + str(res.msg)
			bar.value = 100.0
			hud.toast(str(res.msg))
			done_btn.visible = true)

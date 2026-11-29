class_name TrickTraining
extends RefCounted
## Интерактивные мини-тренировки для ВСЕХ 7 трюков крыски (RAT HOME v2.7):
## come (поймай волну зова), target (коснись мишени носом), spin (проведи круги лакомством),
## stand (удержи лакомство на высоте для стойки), button (нажимай светящуюся кнопку),
## fetch (брось мячик и позови обратно), bridge (проведи шагами по мостику).

static func _rat_cols(r: Rat) -> Dictionary:
	var app: Dictionary = r.data.get("app", {})
	var pat := int(app.get("pattern", 2))
	var b: Color = Data.COLORS.get(app.get("base", "white"), Data.WHITE)
	var m: Color = Data.COLORS.get(app.get("mark", "gray"), Color.GRAY)
	if pat in [2, 3, 4, 6, 7, 8, 10]:
		return {"body": Data.WHITE, "mark": m}
	return {"body": b, "mark": m}

class TrickCanvas extends Control:
	signal finished(perfect: bool)
	var trick_id := "come"
	var body_col := Color(0.95, 0.93, 0.90)
	var mark_col := Color(0.45, 0.46, 0.48)
	var active := true
	var t := 0.0
	var hits := 0
	var need := 4
	var rat_pos := Vector2(0.5, 0.62)
	var rat_facing := 1.0
	var rat_angle := 0.0
	var rat_rear := 0.0
	var msg := ""
	var flash_t := 0.0
	var flash_col := Color(0.32, 0.56, 0.40)

	# Переменные под конкретные трюки
	var ring_phase := 0.0          # come
	var target_pt := Vector2(0.7, 0.45) # target
	var spin_progress := 0.0       # spin (радианы)
	var spin_prev_ang := 0.0
	var spin_dragging := false
	var stand_hold := false        # stand
	var stand_y := 0.72
	var stand_zone_y := 0.34
	var stand_fill := 0.0
	var btn_active := 0            # button (0..2)
	var ball_pos := Vector2(0.25, 0.68) # fetch
	var ball_state := "ready"      # ready / tossed / carrying
	var bridge_step := 0           # bridge (0..7)
	var bridge_side := 0           # 0=лево, 1=право

	func _init(tid: String, cols: Dictionary) -> void:
		trick_id = tid
		body_col = cols.body
		mark_col = cols.mark
		custom_minimum_size = Vector2(720, 380)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		_setup_trick()

	func _setup_trick() -> void:
		hits = 0
		active = true
		rat_rear = 0.0
		rat_angle = 0.0
		match trick_id:
			"come":
				need = 3
				rat_pos = Vector2(0.18, 0.64)
				msg = "Нажимай на экран, когда золотое кольцо попадает в зелёную зону!"
			"target":
				need = 5
				rat_pos = Vector2(0.5, 0.64)
				target_pt = Vector2(0.74, 0.42)
				msg = "Нажимай на мятный шарик-мишень, чтобы крыска коснулась его носиком!"
			"spin":
				need = 2
				rat_pos = Vector2(0.5, 0.54)
				spin_progress = 0.0
				msg = "Веди пальцем (или мышкой) по кругу вокруг крыски — сделай 2 полных круга!"
			"stand":
				need = 1
				rat_pos = Vector2(0.5, 0.72)
				stand_y = 0.72
				stand_zone_y = 0.34
				stand_fill = 0.0
				msg = "Удерживай палец на экране, чтобы поднять вкусняшку в зелёную зону и удержать стойку!"
			"button":
				need = 5
				rat_pos = Vector2(0.5, 0.46)
				btn_active = randi() % 3
				msg = "Нажимай на кнопку со звёздочкой — крыска повторит за тобой!"
			"fetch":
				need = 3
				rat_pos = Vector2(0.22, 0.66)
				ball_pos = Vector2(0.32, 0.68)
				ball_state = "ready"
				msg = "Нажми на правую часть поля, чтобы бросить мячик крыске!"
			"bridge":
				need = 8
				bridge_step = 0
				bridge_side = 0
				rat_pos = Vector2(0.14, 0.68)
				msg = "Поочерёдно нажимай ЛЕВУЮ и ПРАВУЮ стороны (как шаги лапок), чтобы пройти мостик!"

	func _ok_hit(text := "") -> void:
		hits += 1
		flash_t = 0.35
		flash_col = Color(0.32, 0.62, 0.42)
		if text != "":
			msg = text
		Sfx.play("pop", 1.05 + hits * 0.08)
		if hits >= need:
			active = false
			Sfx.play("sparkle")
			finished.emit(true)

	func _miss_hit(text := "") -> void:
		flash_t = 0.35
		flash_col = Color(0.84, 0.42, 0.32)
		if text != "":
			msg = text
		Sfx.play("click", 0.72)

	func _gui_input(ev: InputEvent) -> void:
		if not active:
			return
		var pos := Vector2.ZERO
		var pressed := false
		var released := false
		var dragging := false
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			pos = ev.position
			pressed = ev.pressed
			released = not ev.pressed
		elif ev is InputEventScreenTouch:
			pos = ev.position
			pressed = ev.pressed
			released = not ev.pressed
		elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			pos = ev.position
			dragging = true
		elif ev is InputEventScreenDrag:
			pos = ev.position
			dragging = true
		else:
			return

		var np := Vector2(pos.x / maxf(1.0, size.x), pos.y / maxf(1.0, size.y))
		match trick_id:
			"come":
				if pressed:
					var dist_zone := absf(ring_phase - 0.5)
					if dist_zone < 0.16:
						rat_pos.x = lerpf(0.18, 0.80, float(hits + 1) / float(need))
						_ok_hit("Отлично! Крыска подбегает ближе! (%d/%d)" % [hits + 1, need])
					else:
						_miss_hit("Чуть-чуть рано или поздно — поймай момент в зелёном кольце!")
			"target":
				if pressed:
					var tp := Vector2(target_pt.x * size.x, target_pt.y * size.y)
					if pos.distance_to(tp) < 74.0:
						rat_pos = target_pt + Vector2(0.0, 0.09)
						rat_facing = 1.0 if target_pt.x >= 0.5 else -1.0
						target_pt = Vector2(randf_range(0.18, 0.82), randf_range(0.24, 0.68))
						_ok_hit("Буп носиком! (%d/%d)" % [hits + 1, need])
					else:
						_miss_hit("Нажми прямо на мятный шарик-мишень!")
			"spin":
				var c := Vector2(size.x * 0.5, size.y * 0.54)
				var ang := (pos - c).angle()
				if pressed:
					spin_dragging = true
					spin_prev_ang = ang
				elif released:
					spin_dragging = false
				elif dragging and spin_dragging and pos.distance_to(c) > 22.0:
					var da := absf(wrapf(ang - spin_prev_ang, -PI, PI))
					spin_prev_ang = ang
					spin_progress += minf(da, 0.65)
					rat_angle += minf(da, 0.65)
					var turns := int(floor(spin_progress / TAU))
					if turns > hits:
						_ok_hit("Круг выполнен! (%d/%d)" % [turns, need])
			"stand":
				if pressed:
					stand_hold = true
				elif released:
					stand_hold = false
			"button":
				if pressed:
					var picked := 0 if np.x < 0.36 else (2 if np.x > 0.64 else 1)
					if picked == btn_active:
						var bx_list: Array[float] = [0.24, 0.50, 0.76]
						rat_pos.x = bx_list[picked]
						btn_active = (btn_active + 1 + (randi() % 2)) % 3
						_ok_hit("Кнопка нажата лапкой! (%d/%d)" % [hits + 1, need])
					else:
						_miss_hit("Нажми на кнопку со звёздочкой ★!")
			"fetch":
				if pressed:
					if ball_state == "ready":
						ball_state = "tossed"
						ball_pos = Vector2(clampf(np.x, 0.62, 0.86), 0.66)
						msg = "Крыска бежит за мячиком! Нажми «Ко мне!», когда она добежит!"
						Sfx.play("swish")
					elif ball_state == "carrying":
						ball_state = "ready"
						rat_pos = Vector2(0.22, 0.66)
						ball_pos = Vector2(0.32, 0.68)
						_ok_hit("Умничка! Мячик принесён! (%d/%d)" % [hits + 1, need])
			"bridge":
				if pressed:
					var side := 0 if np.x < 0.5 else 1
					if side == bridge_side:
						bridge_step += 1
						bridge_side = 1 - bridge_side
						var u := float(bridge_step) / float(need)
						rat_pos = Vector2(lerpf(0.14, 0.86, u), 0.68 - sin(u * PI) * 0.24)
						_ok_hit("Уверенный шаг! (%d/%d)" % [bridge_step, need])
					else:
						_miss_hit("Теперь нажми на %s сторону!" % ("ЛЕВУЮ ◀" if bridge_side == 0 else "ПРАВУЮ ▶"))

	func _process(delta: float) -> void:
		var dt := minf(delta, 0.05)
		t += dt
		if flash_t > 0.0:
			flash_t = maxf(0.0, flash_t - dt)
		if not active:
			queue_redraw()
			return
		match trick_id:
			"come":
				ring_phase = fposmod(ring_phase + dt * 0.72, 1.0)
			"stand":
				if stand_hold:
					stand_y = maxf(0.18, stand_y - dt * 0.52)
				else:
					stand_y = minf(0.74, stand_y + dt * 0.34)
				rat_rear = clampf((0.72 - stand_y) / 0.42, 0.0, 1.0)
				if absf(stand_y - stand_zone_y) < 0.10:
					stand_fill = minf(1.0, stand_fill + dt * 0.42)
					msg = "Отлично держит стойку «Столбик»! %d%%" % int(stand_fill * 100.0)
					if stand_fill >= 1.0:
						_ok_hit("Браво! Идеальная стойка «Столбик»!")
			"fetch":
				if ball_state == "tossed":
					rat_pos.x = move_toward(rat_pos.x, ball_pos.x - 0.05, dt * 0.48)
					rat_facing = 1.0
					if absf(rat_pos.x - (ball_pos.x - 0.05)) < 0.02:
						ball_state = "carrying"
						rat_facing = -1.0
						msg = "Схватила мячик! Нажми на экран, чтобы позвать её обратно!"
						Sfx.play("squeak", 1.2)
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# Уютный коврик для занятий
		draw_rect(Rect2(0, 0, w, h), Color(0.95, 0.91, 0.83))
		draw_rect(Rect2(14, 14, w - 28, h - 28), Color(0.90, 0.85, 0.75))
		draw_rect(Rect2(14, 14, w - 28, h - 28), Color(0.75, 0.67, 0.55), false, 3.0)
		if flash_t > 0.0:
			draw_rect(Rect2(14, 14, w - 28, h - 28), Color(flash_col.r, flash_col.g, flash_col.b, flash_t * 0.45))

		# Элементы конкретного трюка
		match trick_id:
			"come":
				var c := Vector2(w * 0.82, h * 0.58)
				draw_arc(c, 58.0, 0, TAU, 36, Color(0.32, 0.62, 0.42, 0.45), 18.0)
				var rr := lerpf(118.0, 12.0, ring_phase)
				draw_arc(c, rr, 0, TAU, 36, Color(0.88, 0.64, 0.22), 6.0)
				draw_circle(c, 22.0, Color(0.80, 0.42, 0.25))
			"target":
				var tp := Vector2(target_pt.x * w, target_pt.y * h)
				draw_line(tp + Vector2(90, -110), tp, Color(0.66, 0.50, 0.32), 6.0)
				draw_circle(tp, 28.0 + sin(t * 7.0) * 3.0, Color(0.28, 0.62, 0.54))
				draw_circle(tp + Vector2(-7, -7), 8.0, Color(0.76, 0.94, 0.88))
			"spin":
				var c := Vector2(w * 0.5, h * 0.54)
				draw_arc(c, 110.0, 0, TAU, 48, Color(0.32, 0.52, 0.39, 0.35), 10.0)
				var prog_ang := minf(spin_progress, TAU * float(need))
				draw_arc(c, 110.0, -PI * 0.5, -PI * 0.5 + fposmod(prog_ang, TAU), 40, Color(0.88, 0.64, 0.22), 10.0)
				var dot := c + Vector2(cos(rat_angle), sin(rat_angle)) * 110.0
				draw_circle(dot, 16.0, Color(0.88, 0.50, 0.24))
			"stand":
				var zy := stand_zone_y * h
				draw_rect(Rect2(w * 0.28, zy - 32, w * 0.44, 64), Color(0.32, 0.62, 0.42, 0.28))
				draw_rect(Rect2(w * 0.28, zy - 32, w * 0.44, 64), Color(0.32, 0.62, 0.42), false, 3.0)
				var ty := stand_y * h
				draw_circle(Vector2(w * 0.5, ty), 18.0, Color(0.92, 0.56, 0.20))
				# Шкала удержания
				draw_rect(Rect2(w * 0.78, h * 0.22, 26, h * 0.56), Color(0.82, 0.76, 0.66))
				var fh := h * 0.56 * stand_fill
				draw_rect(Rect2(w * 0.78, h * 0.78 - fh, 26, fh), Color(0.32, 0.62, 0.42))
			"button":
				var bcols := [Color(0.84, 0.42, 0.34), Color(0.34, 0.62, 0.44), Color(0.38, 0.54, 0.78)]
				var bxs: Array[float] = [0.24, 0.50, 0.76]
				for i in 3:
					var bx: float = w * bxs[i]
					var by := h * 0.74
					var act := i == btn_active
					draw_circle(Vector2(bx, by), 46.0 if act else 38.0, bcols[i].lightened(0.18) if act else bcols[i].darkened(0.15))
					draw_arc(Vector2(bx, by), 50.0 if act else 38.0, 0, TAU, 32, Color(1, 0.94, 0.5) if act else Color(0.25, 0.2, 0.15), 5.0 if act else 2.0)
					if act:
						draw_circle(Vector2(bx, by), 14.0, Color(1.0, 0.95, 0.65))
			"fetch":
				var bp := Vector2(ball_pos.x * w, ball_pos.y * h)
				draw_circle(bp, 18.0, Color(0.86, 0.62, 0.32))
				draw_arc(bp, 18.0, 0, TAU, 24, Color(0.56, 0.38, 0.20), 3.0)
			"bridge":
				for i in 12:
					var u := float(i) / 11.0
					var px := lerpf(w * 0.12, w * 0.88, u)
					var py := h * (0.72 - sin(u * PI) * 0.24)
					draw_rect(Rect2(px - 20, py, 40, 14), Color(0.68, 0.50, 0.31) if i % 2 == 0 else Color(0.58, 0.42, 0.25))
				# Подсказка стороны следующего шага
				var sx := w * (0.20 if bridge_side == 0 else 0.80)
				draw_circle(Vector2(sx, h * 0.26), 28.0 + sin(t * 8.0) * 3.0, Color(0.32, 0.62, 0.42, 0.8))

		# Рисуем милую крыску!
		_draw_rat(Vector2(rat_pos.x * w, rat_pos.y * h))

	func _draw_rat(p: Vector2) -> void:
		var dir := rat_facing
		var rear_off := -rat_rear * 26.0
		# Хвост-шнурок
		var pts := PackedVector2Array()
		for i in 6:
			var u := float(i) / 5.0
			pts.append(p + Vector2(-dir * (24.0 + u * 52.0), 12.0 + sin(t * 5.0 + u * 3.0) * 6.0 * u))
		draw_polyline(pts, Color(0.92, 0.72, 0.72), 5.0, true)
		# Тельце
		draw_circle(p + Vector2(0, rear_off * 0.4), 26.0, body_col)
		draw_circle(p + Vector2(-dir * 4.0, -4.0 + rear_off * 0.4), 16.0, mark_col)
		# Голова и ушки
		var head := p + Vector2(dir * (22.0 - rat_rear * 10.0), -6.0 + rear_off)
		draw_circle(head + Vector2(-dir * 6.0, -14.0), 10.0, Color(0.94, 0.74, 0.76))
		draw_circle(head, 16.0, body_col)
		draw_circle(head + Vector2(dir * 6.0, -3.0), 3.2, Color(0.10, 0.08, 0.08))
		draw_circle(head + Vector2(dir * 16.0, 1.0), 4.0, Color(0.96, 0.66, 0.70))

static func open_trick(hud: HUD, r: Rat, trick_id: String) -> void:
	var tinfo: Dictionary = Data.TRICKS[trick_id]
	var body := hud._open_fullscreen_modal("Тренировка: %s • %s" % [tinfo.name, r.display_name()])
	var canvas := TrickCanvas.new(trick_id, _rat_cols(r))
	var status_lbl := UI.lbl(canvas.msg, 20, UI.SAGE_D, true, true)
	body.add_child(status_lbl)
	body.add_child(canvas)

	var bot := UI.hb(12)
	bot.add_child(UI.btn("← К списку трюков", "", func(): hud.open_training(r), "secondary", 54))
	var prog_lbl := UI.lbl("Прогресс: 0 / %d" % canvas.need, 20, UI.BROWN, false, true)
	prog_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bot.add_child(prog_lbl)
	var done_btn := UI.btn("Отлично! Продолжить →", "", func(): hud.open_training(r), "accent", 54)
	done_btn.visible = false
	bot.add_child(done_btn)
	body.add_child(bot)

	var tm := Timer.new()
	tm.wait_time = 0.1
	tm.autostart = true
	tm.timeout.connect(func():
		if is_instance_valid(canvas) and is_instance_valid(status_lbl):
			status_lbl.text = canvas.msg
			if trick_id == "stand":
				prog_lbl.text = "Стойка: %d%%" % int(canvas.stand_fill * 100.0)
			else:
				prog_lbl.text = "Этап: %d / %d" % [canvas.hits, canvas.need])
	body.add_child(tm)

	canvas.finished.connect(func(_ok: bool):
		hud.main.session_prop(tinfo.anim, r)
		r.perform(tinfo.anim, 3.0)
		var res := Game.train_trick(r.data, trick_id, true)
		var res2 := Game.train_trick(r.data, trick_id, false) # Интерактивная тренировка даёт двойной прогресс!
		var pct := int(res2.progress)
		status_lbl.text = "🎉 %s отлично выполнил(а) «%s»! Навык теперь: %d%% (+доверие!)" % [r.display_name(), tinfo.name, pct]
		hud.toast("Трюк «%s»: %d%%!" % [tinfo.name, pct])
		done_btn.visible = true)

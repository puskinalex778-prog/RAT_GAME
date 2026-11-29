class_name TrickTraining
extends RefCounted
## Визуальные интерактивные 3D-тренировки прямо в клетке с настоящей 3D-крыской (RAT HOME v2.8):
## без 2D-мини-игр — игрок взаимодействует с живой 3D-крыской и 3D-реквизитом в клетке!

class LiveTrick3DOverlay extends Control:
	var hud: HUD
	var main: Main
	var rat: Rat
	var trick_id := "come"
	var base_pos := Vector3.ZERO
	var props_root: Node3D

	var active := true
	var t := 0.0
	var hits := 0
	var misses := 0
	var need := 3
	var _done_delay := -1.0

	# HUD элементы (компактные, сверху и снизу — вся 3D-клетка полностью открыта!)
	var title_lbl: Label
	var prog_lbl: Label
	var hint_lbl: Label
	var progress_bar: ProgressBar
	var bottom_bar: HBoxContainer
	var rhythm_fill: ColorRect
	var rhythm_cursor: ColorRect
	var btn_controls: Array = []

	# 3D-реквизит и анимация трюка
	var prop_target: Node3D = null
	var prop_treat: Node3D = null
	var prop_ball: Node3D = null
	var prop_basket: Node3D = null
	var prop_bridge: Node3D = null
	var prop_buttons: Array = [] # [{root, cap, halo, pos, col}]

	# Внутреннее состояние по каждому трюку
	var rat_target_pos := Vector3.ZERO
	var rat_target_yaw := 0.0
	var rat_move_speed := 4.2
	var rat_pose_t := 0.0
	var rat_pose_clip := "Idle_Sniff"

	var ring_phase := 0.0       # come
	var target_pts: Array = []  # target
	var target_idx := 0
	var spin_ang := 0.0         # spin
	var spin_accum := 0.0
	var spin_drag := false
	var spin_prev_x := 0.0
	var stand_hold := false     # stand
	var stand_h := 0.55
	var stand_fill := 0.0
	var btn_active := 0         # button
	var ball_state := "ready"   # fetch: ready / flying / chase / carrying / returning
	var ball_flight_t := 0.0
	var ball_from := Vector3.ZERO
	var ball_to := Vector3.ZERO
	var bridge_step := 0        # bridge
	var bridge_side := 0

	func _init(p_hud: HUD, p_rat: Rat, tid: String) -> void:
		hud = p_hud
		main = p_hud.main
		rat = p_rat
		trick_id = tid
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_PASS
		z_index = 180

	func _ready() -> void:
		if not is_instance_valid(rat) or not is_instance_valid(main):
			queue_free()
			return
		# Выбираем удобную открытую площадку в текущей зоне крыски (клетка или манеж)
		if rat.area() == "pen":
			base_pos = World.PEN_C + Vector3(0.0, 0.0, 0.2)
		else:
			base_pos = Vector3(0.0, 0.0, 0.65)
		main.begin_session(rat)
		rat.position = base_pos
		rat.yaw = PI
		rat.pitch = 0.0
		rat.moving = false
		rat.path.clear()
		rat.model.drop_held()
		rat.model.is_climbing = false
		rat_target_pos = base_pos
		rat_target_yaw = PI

		# Ставим 3D-камеру крупным планом на крыску и 3D-реквизит!
		main.rig.follow = null
		main.rig.pet_level = true
		main.rig.t_target = base_pos + Vector3(0.0, 0.72, 0.0)
		main.rig.t_dist = 5.4
		main.rig.t_pitch = 0.30
		main.rig.t_yaw = 0.08

		if hud.hud_box:
			hud.hud_box.visible = false

		props_root = Node3D.new()
		main.session_props.add_child(props_root)
		_build_ui()
		_setup_3d_trick()

	func _build_ui() -> void:
		var outer := MarginContainer.new()
		outer.set_anchors_preset(Control.PRESET_FULL_RECT)
		outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outer.add_theme_constant_override("margin_left", 18)
		outer.add_theme_constant_override("margin_right", 18)
		outer.add_theme_constant_override("margin_top", 14)
		outer.add_theme_constant_override("margin_bottom", 18)
		add_child(outer)

		var vb := UI.vb(10)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outer.add_child(vb)

		# Верхняя компактная карточка тренировки (3D-клетка по центру полностью свободна!)
		var top_card := PanelContainer.new()
		top_card.add_theme_stylebox_override("panel", UI.sb(Color(0.995, 0.968, 0.915, 0.92), 20, UI.SAGE, 2, 6, 10))
		var top_hb := UI.hb(12)
		var info_vb := UI.vb(4)
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tinfo: Dictionary = Data.TRICKS.get(trick_id, {"name": "Трюк"})
		var head_row := UI.hb(10)
		title_lbl = UI.lbl("Тренировка: %s — %s" % [rat.display_name(), str(tinfo.name)], 22, UI.BROWN, false, true)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prog_lbl = UI.lbl("0 / 3", 20, UI.SAGE_D, false, true)
		head_row.add_child(title_lbl)
		head_row.add_child(prog_lbl)
		info_vb.add_child(head_row)
		hint_lbl = UI.lbl("", 17, UI.BROWN, true, true)
		info_vb.add_child(hint_lbl)
		progress_bar = UI.bar(0.0, UI.SAGE, 12, 260)
		progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_child(progress_bar)
		top_hb.add_child(info_vb)
		top_hb.add_child(UI.btn("✕ Назад", "", func(): close_session(false), "secondary", 48))
		top_card.add_child(top_hb)
		vb.add_child(top_card)

		# Прозрачный центр для живого 3D-просмотра крыски и кликов по 3D-реквизиту!
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sp)

		# Нижняя панель интерактивного управления трюком
		var bot_card := PanelContainer.new()
		bot_card.add_theme_stylebox_override("panel", UI.sb(Color(0.995, 0.968, 0.915, 0.92), 22, UI.CREAM2, 2, 6, 10))
		bot_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bottom_bar = UI.hb(10)
		bottom_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		bot_card.add_child(bottom_bar)
		vb.add_child(bot_card)

	func _make_treat_prop() -> Node3D:
		var n := Node3D.new()
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.96, 0.78, 0.30)
		gold.emission_enabled = true
		gold.emission = Color(0.96, 0.76, 0.28)
		gold.emission_energy_multiplier = 0.55
		Items3D.sph(n, Vector3(0.20, 0.14, 0.24), gold, Vector3.ZERO)
		Items3D.sph(n, Vector3(0.26, 0.04, 0.26), Items3D.mat(Color(1.0, 0.94, 0.72), 0.4), Vector3(0, -0.02, 0))
		props_root.add_child(n)
		return n

	func _setup_3d_trick() -> void:
		UI.clear(bottom_bar)
		btn_controls.clear()
		hits = 0
		active = true

		match trick_id:
			"come":
				need = 3
				rat.position = base_pos + Vector3(-2.4, 0.0, -0.7)
				rat_target_pos = rat.position
				rat.yaw = atan2(-4.4, -1.25)
				rat_target_yaw = rat.yaw
				# Мисочка-лакомство в точке зова
				prop_treat = _make_treat_prop()
				prop_treat.position = base_pos + Vector3(2.0, 0.26, 0.55)
				Items3D.cyl(props_root, 0.45, 0.40, 0.12, Items3D.mat(Color(0.32, 0.56, 0.46), 0.45), base_pos + Vector3(2.0, 0.06, 0.55), Vector3.ZERO, 18)
				hint_lbl.text = "Нажми «Позвать!», когда золотой маркер попадёт в зелёную зону — крыска подбежит к тебе!"
				_build_rhythm_bar()
				bottom_bar.add_child(UI.btn("Позвать %s!" % rat.display_name(), "icons/fruit_treat", func(): _action_come(), "primary", 54))

			"target":
				need = 4
				target_pts = [
					base_pos + Vector3(1.55, 0.0, 0.35),
					base_pos + Vector3(-1.45, 0.0, 0.55),
					base_pos + Vector3(1.25, 0.0, -0.85),
					base_pos + Vector3(-1.20, 0.0, -0.65),
				]
				target_idx = 0
				prop_target = Node3D.new()
				var stick_m := Items3D.mat(Color(0.80, 0.64, 0.42), 0.65, "wood")
				var ball_m := StandardMaterial3D.new()
				ball_m.albedo_color = Color(0.28, 0.72, 0.58)
				ball_m.emission_enabled = true
				ball_m.emission = Color(0.28, 0.72, 0.58)
				ball_m.emission_energy_multiplier = 0.45
				Items3D.cyl(prop_target, 0.045, 0.045, 2.2, stick_m, Vector3(0.0, 1.55, 0.0), Vector3(0.0, 0.0, -0.22), 10)
				Items3D.sph(prop_target, Vector3.ONE * 0.26, ball_m, Vector3(0.0, 0.46, 0.0))
				prop_target.position = target_pts[0]
				props_root.add_child(prop_target)
				hint_lbl.text = "Нажми прямо на мятный шарик в клетке (или кнопку ниже), чтобы крыска коснулась его носиком!"
				bottom_bar.add_child(UI.btn("Коснуться мишени!", "icons/training_target", func(): _action_target(), "primary", 54))

			"spin":
				need = 3
				spin_ang = 0.0
				spin_accum = 0.0
				prop_treat = _make_treat_prop()
				prop_treat.position = base_pos + Vector3(0.95, 0.62, 0.0)
				hint_lbl.text = "Веди пальцем по экрану (или нажимай кнопку) — крыска закружится за лакомством!"
				bottom_bar.add_child(UI.btn("↻ Крутить лакомство вокруг крыски", "icons/fruit_treat", func(): _action_spin_step(), "primary", 54))

			"stand":
				need = 1
				stand_h = 0.55
				stand_fill = 0.0
				prop_treat = _make_treat_prop()
				prop_treat.position = base_pos + Vector3(0.0, 0.65, 0.55)
				rat.yaw = PI
				rat_target_yaw = PI
				hint_lbl.text = "Удерживай кнопку (или экран), чтобы поднять лакомство вверх — крыска встанет в стойку «Столбик»!"
				var hold_b := UI.btn("↑ Удерживай: поднять лакомство!", "icons/fruit_treat", func(): pass, "primary", 56)
				hold_b.button_down.connect(func(): stand_hold = true)
				hold_b.button_up.connect(func(): stand_hold = false)
				bottom_bar.add_child(hold_b)

			"button":
				need = 4
				prop_buttons.clear()
				var bcols := [Color(0.30, 0.66, 0.52), Color(0.86, 0.44, 0.34), Color(0.90, 0.72, 0.26)]
				var bnames := ["1 • Мятная", "2 • Коралловая", "3 • Золотая"]
				var bpos := [
					base_pos + Vector3(-1.55, 0.0, 0.65),
					base_pos + Vector3(0.0, 0.0, 1.05),
					base_pos + Vector3(1.55, 0.0, 0.65),
				]
				for i in 3:
					var bn := Node3D.new()
					bn.position = bpos[i]
					Items3D.cyl(bn, 0.44, 0.50, 0.14, Items3D.mat(Color(0.92, 0.89, 0.84), 0.65), Vector3(0, 0.07, 0), Vector3.ZERO, 18)
					var cap_m := StandardMaterial3D.new()
					cap_m.albedo_color = bcols[i]
					cap_m.roughness = 0.38
					var cap := Items3D.cyl(bn, 0.30, 0.32, 0.12, cap_m, Vector3(0, 0.18, 0), Vector3.ZERO, 18)
					var halo_m := StandardMaterial3D.new()
					halo_m.albedo_color = Color(1.0, 0.88, 0.36, 0.82)
					halo_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					halo_m.emission_enabled = true
					halo_m.emission = Color(1.0, 0.86, 0.32)
					halo_m.emission_energy_multiplier = 1.4
					var halo := Items3D.cyl(bn, 0.56, 0.56, 0.04, halo_m, Vector3(0, 0.04, 0), Vector3.ZERO, 20)
					props_root.add_child(bn)
					prop_buttons.append({"root": bn, "cap": cap, "cap_m": cap_m, "halo": halo, "pos": bpos[i]})
					var bi: int = i
					var bb := UI.btn(bnames[i], "", func(): _action_button(bi), "secondary", 52)
					bottom_bar.add_child(bb)
					btn_controls.append(bb)
				btn_active = randi() % 3
				_sync_3d_buttons()
				hint_lbl.text = "Нажми на светящуюся кнопку в клетке (или кнопку снизу) — крыска нажмёт её лапкой!"

			"fetch":
				need = 2
				ball_state = "ready"
				rat.position = base_pos + Vector3(-1.4, 0.0, 0.3)
				rat_target_pos = rat.position
				rat.yaw = -PI * 0.5
				rat_target_yaw = -PI * 0.5
				prop_basket = Node3D.new()
				prop_basket.position = base_pos + Vector3(-1.85, 0.0, 0.55)
				Items3D.cyl(prop_basket, 0.56, 0.44, 0.28, Items3D.mat(Color(0.84, 0.68, 0.46), 0.75, "wood"), Vector3(0, 0.14, 0), Vector3.ZERO, 16)
				props_root.add_child(prop_basket)
				prop_ball = Node3D.new()
				Items3D.sph(prop_ball, Vector3.ONE * 0.24, Items3D.mat(Color(0.86, 0.50, 0.28), 0.55), Vector3(0, 0.24, 0))
				prop_ball.position = base_pos + Vector3(-1.1, 0.0, 0.45)
				props_root.add_child(prop_ball)
				hint_lbl.text = "Нажми «Бросить мячик!» — крыска догонит его и принесёт в корзинку!"
				var fb := UI.btn("Бросить мячик!", "icons/training_target", func(): _action_fetch(), "primary", 54)
				bottom_bar.add_child(fb)
				btn_controls.append(fb)

			"bridge":
				need = 6
				bridge_step = 0
				bridge_side = 0
				prop_bridge = Items3D.make("bridge")
				prop_bridge.position = base_pos + Vector3(0.0, 0.0, 0.15)
				prop_bridge.rotation.y = 0.0
				prop_bridge.scale = Vector3(1.15, 1.0, 1.05)
				props_root.add_child(prop_bridge)
				rat.position = _bridge_point(0.0)
				rat_target_pos = rat.position
				rat.yaw = -PI * 0.5
				rat_target_yaw = -PI * 0.5
				main.rig.t_dist = 6.2
				hint_lbl.text = "Поочерёдно нажимай «◀ Левая лапка» и «Правая лапка ▶», чтобы крыска прошла по мостику!"
				var bl := UI.btn("◀ Левая лапка", "", func(): _action_bridge(0), "primary", 54)
				var br := UI.btn("Правая лапка ▶", "", func(): _action_bridge(1), "secondary", 54)
				bottom_bar.add_child(bl)
				bottom_bar.add_child(br)
				btn_controls.append(bl)
				btn_controls.append(br)

		_sync_progress()

	func _build_rhythm_bar() -> void:
		var bar_bg := Panel.new()
		bar_bg.custom_minimum_size = Vector2(260, 34)
		bar_bg.add_theme_stylebox_override("panel", UI.sb(Color(0.90, 0.86, 0.78), 14, UI.CREAM2, 2, 0, 0))
		rhythm_fill = ColorRect.new()
		rhythm_fill.color = Color(0.32, 0.64, 0.44, 0.65)
		rhythm_fill.position = Vector2(90, 4)
		rhythm_fill.size = Vector2(80, 26)
		bar_bg.add_child(rhythm_fill)
		rhythm_cursor = ColorRect.new()
		rhythm_cursor.color = UI.GOLD
		rhythm_cursor.position = Vector2(10, 2)
		rhythm_cursor.size = Vector2(14, 30)
		bar_bg.add_child(rhythm_cursor)
		bottom_bar.add_child(bar_bg)

	func _bridge_point(u: float) -> Vector3:
		var x := lerpf(-2.15, 2.15, clampf(u, 0.0, 1.0))
		var y := sin(clampf(u, 0.0, 1.0) * PI) * 0.78
		return base_pos + Vector3(x, y, 0.15)

	func _sync_3d_buttons() -> void:
		for i in prop_buttons.size():
			var bd: Dictionary = prop_buttons[i]
			var on: bool = (i == btn_active)
			bd.halo.visible = on
			bd.cap_m.emission_enabled = on
			if on:
				bd.cap_m.emission = bd.cap_m.albedo_color
				bd.cap_m.emission_energy_multiplier = 0.75
			if i < btn_controls.size():
				hud._set_btn_style(btn_controls[i], "accent" if on else "secondary")

	func _sync_progress() -> void:
		if trick_id == "stand":
			prog_lbl.text = "%d%%" % int(stand_fill * 100.0)
			progress_bar.value = stand_fill * 100.0
		else:
			prog_lbl.text = "%d / %d" % [hits, need]
			progress_bar.value = float(hits) / float(maxi(1, need)) * 100.0

	func _ok_step(msg: String) -> void:
		hits += 1
		hint_lbl.text = msg
		_sync_progress()
		if is_instance_valid(rat):
			rat.spawn_pet_emoji()
		Sfx.play("pop", 1.05 + hits * 0.09)
		if hits >= need:
			active = false
			Sfx.play("sparkle")
			if is_instance_valid(rat):
				rat.model.play_clip("Rear_Beg", 1.15)
				rat.spawn_pet_emoji()
				rat.spawn_pet_emoji()
			var verb := "выполнила" if str(rat.data.get("sex", "m")) == "f" else "выполнил"
			hint_lbl.text = "Браво! %s блестяще %s трюк! ♥" % [rat.display_name(), verb]
			_done_delay = 0.95

	func _action_come() -> void:
		if not active:
			return
		var u := 0.5 + 0.5 * sin(ring_phase)
		var tol := 0.28 if misses >= 3 else 0.22
		if absf(u - 0.5) <= tol:
			misses = 0
			var frac := float(hits + 1) / float(need)
			rat_target_pos = base_pos + Vector3(lerpf(-2.4, 1.35, frac), 0.0, lerpf(-0.7, 0.45, frac))
			rat_target_yaw = atan2(-(rat_target_pos.x - rat.position.x), -(rat_target_pos.z - rat.position.z))
			rat_pose_clip = "Rear_Beg"
			rat_pose_t = 0.75
			_ok_step("Отлично! %s радостно бежит на зов! (%d/%d)" % [rat.display_name(), hits + 1, need])
		else:
			misses += 1
			Sfx.play("click", 0.72)
			if misses >= 3:
				hint_lbl.text = "Ничего страшного — держи ещё попытки! Лови зелёную зону!"
			else:
				hint_lbl.text = "Подожди, пока золотой маркер войдёт в зелёную зону!"

	func _action_target() -> void:
		if not active or prop_target == null:
			return
		var tp: Vector3 = prop_target.position
		var dir := (tp - rat.position)
		dir.y = 0.0
		var stop_p := tp - (dir.normalized() * 0.58 if dir.length() > 0.1 else Vector3(0, 0, 0.58))
		rat_target_pos = Vector3(stop_p.x, base_pos.y, stop_p.z)
		rat_target_yaw = atan2(-(tp.x - rat.position.x), -(tp.z - rat.position.z))
		rat_pose_clip = "Rear_Beg"
		rat_pose_t = 0.65
		target_idx = (target_idx + 1) % target_pts.size()
		_ok_step("Буп носиком по шарику! (%d/%d)" % [hits + 1, need])
		if active:
			prop_target.position = target_pts[target_idx]

	func _action_spin_step() -> void:
		if not active:
			return
		spin_accum += TAU
		rat_pose_clip = "Walk_Scurry"
		rat_pose_t = 0.9
		_ok_step("Красивый поворот вокруг себя! (%d/%d)" % [hits + 1, need])

	func _action_button(idx: int) -> void:
		if not active:
			return
		if idx == btn_active:
			var bd: Dictionary = prop_buttons[idx]
			var bp: Vector3 = bd.pos
			rat_target_pos = bp + Vector3(0.0, 0.0, -0.45)
			rat_target_yaw = atan2(-(bp.x - rat.position.x), -(bp.z - rat.position.z))
			# Визуально нажимаем 3D-кнопку вниз
			bd.cap.position.y = 0.12
			var tw := create_tween()
			tw.tween_property(bd.cap, "position:y", 0.18, 0.35).set_delay(0.18)
			btn_active = (btn_active + 1 + (randi() % 2)) % 3
			_sync_3d_buttons()
			rat_pose_clip = "Rear_Beg"
			rat_pose_t = 0.55
			_ok_step("Кнопка нажата лапкой! (%d/%d)" % [hits + 1, need])
		else:
			Sfx.play("click", 0.72)
			hint_lbl.text = "Нажми именно на светящуюся кнопку!"

	func _action_fetch() -> void:
		if not active:
			return
		if ball_state == "ready":
			ball_state = "flying"
			ball_flight_t = 0.0
			ball_from = prop_ball.position
			ball_to = base_pos + Vector3(2.2, 0.0, randf_range(-0.55, 0.55))
			Sfx.play("swish")
			hint_lbl.text = "Мячик полетел! %s уже мчится за ним!" % rat.display_name()
			if not btn_controls.is_empty():
				btn_controls[0].text = "Ловим мячик..."
		elif ball_state == "carrying":
			ball_state = "returning"
			rat_target_pos = prop_basket.position + Vector3(0.45, 0.0, 0.0)
			rat_target_yaw = atan2(-(rat_target_pos.x - rat.position.x), -(rat_target_pos.z - rat.position.z))
			Sfx.play("squeak", 1.2)
			hint_lbl.text = "%s несёт мячик обратно в корзинку!" % rat.display_name()

	func _action_bridge(side: int) -> void:
		if not active:
			return
		if side == bridge_side:
			bridge_step += 1
			bridge_side = 1 - bridge_side
			var u := float(bridge_step) / float(need)
			rat_target_pos = _bridge_point(u)
			rat_target_yaw = -PI * 0.5
			if btn_controls.size() >= 2:
				hud._set_btn_style(btn_controls[0], "primary" if bridge_side == 0 else "secondary")
				hud._set_btn_style(btn_controls[1], "primary" if bridge_side == 1 else "secondary")
			_ok_step("Уверенный шаг по мостику! (%d/%d)" % [bridge_step, need])
		else:
			Sfx.play("click", 0.72)
			hint_lbl.text = "Теперь нажми: %s!" % ("◀ Левая лапка" if bridge_side == 0 else "Правая лапка ▶")

	func _gui_input(ev: InputEvent) -> void:
		if not active:
			return
		var pos := Vector2.ZERO
		var pressed := false
		var released := false
		var dragging := false
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			pos = ev.position; pressed = ev.pressed; released = not ev.pressed
		elif ev is InputEventScreenTouch:
			pos = ev.position; pressed = ev.pressed; released = not ev.pressed
		elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			pos = ev.position; dragging = true
		elif ev is InputEventScreenDrag:
			pos = ev.position; dragging = true
		else:
			return

		match trick_id:
			"target":
				if pressed and prop_target:
					var sp := main.rig.cam.unproject_position(prop_target.position + Vector3(0, 0.46, 0))
					if sp.distance_to(pos) < 130.0:
						_action_target()
			"spin":
				if pressed:
					spin_drag = true
					spin_prev_x = pos.x
				elif released:
					spin_drag = false
				elif dragging and spin_drag:
					var dx := absf(pos.x - spin_prev_x)
					spin_prev_x = pos.x
					spin_accum += dx * 0.022
					var turns := int(floor(spin_accum / TAU))
					if turns > hits:
						_ok_step("Поворот выполнен! (%d/%d)" % [turns, need])
			"stand":
				if pressed:
					stand_hold = true
				elif released:
					stand_hold = false
			"button":
				if pressed:
					for i in prop_buttons.size():
						var bp: Vector3 = prop_buttons[i].pos + Vector3(0, 0.2, 0)
						if not main.rig.cam.is_position_behind(bp) and main.rig.cam.unproject_position(bp).distance_to(pos) < 110.0:
							_action_button(i)
							break
			"fetch":
				if pressed and (ball_state == "ready" or ball_state == "carrying"):
					_action_fetch()

	func _process(delta: float) -> void:
		var dt := minf(delta, 0.05)
		t += dt
		if not is_instance_valid(rat):
			queue_free()
			return

		if _done_delay > 0.0:
			_done_delay -= dt
			if _done_delay <= 0.0:
				_complete_reward()
				return

		# Плавное движение 3D-крыски к целевой точке трюка
		var to_t := rat_target_pos - rat.position
		var dist := to_t.length()
		if dist > 0.06:
			var step := minf(dist, rat_move_speed * dt)
			rat.position += to_t.normalized() * step
			var move_yaw := atan2(-to_t.x, -to_t.z)
			rat.yaw = lerp_angle(rat.yaw, move_yaw, minf(1.0, dt * 10.0))
			rat.model.play_clip("Walk_Scurry", 1.25)
		else:
			rat.yaw = lerp_angle(rat.yaw, rat_target_yaw, minf(1.0, dt * 8.0))
			if rat_pose_t > 0.0:
				rat_pose_t -= dt
				rat.model.play_clip(rat_pose_clip, 1.05)
			elif trick_id == "stand" and stand_h > 0.92:
				rat.model.play_clip("Rear_Beg", 1.0)
			else:
				rat.model.play_clip("Idle_Sniff", 1.0)

		# Обновляем 3D-реквизит под текущий трюк
		match trick_id:
			"come":
				ring_phase += dt * 3.1
				if rhythm_cursor:
					var u := 0.5 + 0.5 * sin(ring_phase)
					rhythm_cursor.position.x = lerpf(8.0, 238.0, u)
				if prop_treat:
					prop_treat.position.y = 0.28 + sin(t * 4.5) * 0.06
					prop_treat.rotation.y += dt * 1.8
			"target":
				if prop_target:
					prop_target.rotation.z = sin(t * 3.6) * 0.06
			"spin":
				spin_ang = lerpf(spin_ang, spin_accum, minf(1.0, dt * 7.5))
				if prop_treat:
					prop_treat.position = base_pos + Vector3(cos(spin_ang) * 0.95, 0.62 + sin(t * 4.0) * 0.05, sin(spin_ang) * 0.95)
					prop_treat.rotation.y = -spin_ang
				rat_target_yaw = atan2(-cos(spin_ang), -sin(spin_ang))
				if absf(spin_accum - spin_ang) > 0.15:
					rat.model.play_clip("Walk_Scurry", 1.3)
			"stand":
				if active:
					if stand_hold:
						stand_h = minf(1.55, stand_h + dt * 0.95)
					else:
						stand_h = maxf(0.55, stand_h - dt * 0.65)
					if stand_h >= 1.10:
						stand_fill = minf(1.0, stand_fill + dt * 0.48)
						_sync_progress()
						if stand_fill >= 1.0:
							_ok_step("Идеальная стойка «Столбик»!")
				if prop_treat:
					prop_treat.position = base_pos + Vector3(0.0, stand_h, 0.45)
					prop_treat.rotation.y += dt * 2.4
			"button":
				for i in prop_buttons.size():
					var bd: Dictionary = prop_buttons[i]
					if i == btn_active:
						var s := 1.0 + sin(t * 7.0) * 0.10
						bd.halo.scale = Vector3(s, 1.0, s)
			"fetch":
				if ball_state == "flying" and prop_ball:
					ball_flight_t += dt * 1.8
					var u := minf(1.0, ball_flight_t)
					var bp := ball_from.lerp(ball_to, u)
					bp.y = sin(u * PI) * 1.35
					prop_ball.position = bp
					if u >= 1.0:
						ball_state = "chase"
						rat_target_pos = ball_to + Vector3(-0.35, 0.0, 0.0)
				elif ball_state == "chase":
					if rat.position.distance_to(rat_target_pos) < 0.25:
						ball_state = "carrying"
						prop_ball.visible = false
						rat.model.hold("ball", true)
						Sfx.play("squeak", 1.18)
						hint_lbl.text = "%s схватила мячик! Нажми «Ко мне!» чтобы она принесла его в корзинку!" % rat.display_name()
						if not btn_controls.is_empty():
							btn_controls[0].text = "Ко мне! (принести мячик)"
				elif ball_state == "returning":
					if rat.position.distance_to(rat_target_pos) < 0.25:
						rat.model.drop_held()
						prop_ball.visible = true
						prop_ball.position = prop_basket.position + Vector3(0.0, 0.14, 0.0)
						ball_state = "ready"
						if not btn_controls.is_empty():
							btn_controls[0].text = "Бросить мячик!"
						_ok_step("Умничка! Мячик в корзинке! (%d/%d)" % [hits + 1, need])

	func _complete_reward() -> void:
		var use_t := int(Game.state.food.get("treat", 0)) > 0
		var r1 := Game.train_trick(rat.data, trick_id, use_t)
		var r2 := Game.train_trick(rat.data, trick_id, false)
		var prog := int(r2.get("progress", r1.get("progress", 0.0)))
		var learned := bool(r1.get("learned_now", false)) or bool(r2.get("learned_now", false))
		var tname := str(Data.TRICKS.get(trick_id, {}).get("name", trick_id))
		var out_msg := ""
		if learned:
			out_msg = "Достижение! %s полностью освоил(а) трюк «%s»! (+20 монет)" % [rat.display_name(), tname]
		else:
			out_msg = "Тренировка «%s» выполнена! Прогресс %s: %d%%" % [tname, rat.display_name(), prog]
		if is_instance_valid(rat):
			rat.model.drop_held()
		# Автоматически закрываем тренировку и возвращаем игрока в комнату с уведомлением!
		close_session(false, out_msg)

	func close_session(reopen_list := false, toast_msg := "") -> void:
		if is_instance_valid(rat):
			rat.model.drop_held()
		if is_instance_valid(main):
			main.end_session(rat)
		if is_instance_valid(hud):
			if hud.hud_box:
				hud.hud_box.visible = true
			if toast_msg != "":
				hud.toast(toast_msg, "rat")
			hud.refresh_soft()
			if reopen_list and is_instance_valid(rat):
				hud.open_training(rat)
		queue_free()

static func open_trick(hud: HUD, r: Rat, tid: String) -> LiveTrick3DOverlay:
	hud._close_modal()
	# Удаляем предыдущую 3D-сессию, если осталась
	for c in hud.root.get_children():
		if c is LiveTrick3DOverlay:
			c.close_session(false)
	var ov := LiveTrick3DOverlay.new(hud, r, tid)
	hud.root.add_child(ov)
	return ov

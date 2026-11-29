class_name GuidedTutorial
extends Control
## Полноценное интерактивное пошаговое обучение с подсветкой (spotlight) нужной кнопки / 3D-крыски!
## Игрок нажимает на выделенный элемент, пробует действие (модалка открывается свободно без затемнения),
## а после закрытия окна обучение плавно переходит к следующему шагу.

const STEPS := [
	{
		"id": "select_rat",
		"title": "Шаг 1 из 8: Знакомство с крыской",
		"desc": "Нажми прямо на свою крыску в клетке, чтобы выбрать её и открыть панель действий!",
		"pointer": "👇 Нажми на крыску!",
		"kind": "rat",
	},
	{
		"id": "pet_rat",
		"title": "Шаг 2 из 8: Нежные ласки",
		"desc": "Проведи пальцем прямо по крыске — она любит, когда её гладят, и сразу полетят сердечки!",
		"pointer": "👆 Погладь пальцем!",
		"kind": "rat",
		"voice": "tut_pet_rat",
	},
	{
		"id": "treat_rat",
		"title": "Шаг 3 из 8: Угости лакомством",
		"desc": "Нажми на выделенную кнопку «Угостить» — крыска прибежит и с радостью возьмёт вкусняшку!",
		"pointer": "👇 Нажми «Угостить»!",
		"kind": "btn",
		"btn": "treat",
	},
	{
		"id": "open_cage",
		"title": "Шаг 4 из 8: Состояние клетки",
		"desc": "Нажми на иконку клетки слева сверху — там всегда видно корм в миске, воду и чистоту!",
		"pointer": "👆 Нажми на клетку!",
		"kind": "btn",
		"btn": "cage",
	},
	{
		"id": "open_care",
		"title": "Шаг 5 из 8: Уход за клеткой",
		"desc": "Открой раздел «Уход» — здесь можно насыпать корм из инвентаря, долить воды и убрать наполнитель!",
		"pointer": "👇 Нажми «Уход»!",
		"kind": "btn",
		"btn": "care",
	},
	{
		"id": "open_shop",
		"title": "Шаг 6 из 8: Магазин",
		"desc": "Загляни в «Магазин» — здесь есть корм, аксессуары для клетки, расширение клетки и одежда!",
		"pointer": "👇 Нажми «Магазин»!",
		"kind": "btn",
		"btn": "shop",
	},
	{
		"id": "open_decor",
		"title": "Шаг 7 из 8: Обустройство",
		"desc": "Нажми «Обустроить» сверху справа — можно расставлять домики и гамаки и менять их цвета!",
		"pointer": "👆 Нажми «Обустроить»!",
		"kind": "btn",
		"btn": "decor",
	},
	{
		"id": "open_games",
		"title": "Шаг 8 из 8: Мини-игры",
		"desc": "Нажми «Игры» — играй с крыской в напёрстки, бег за семечками, лабиринт или мемори и зарабатывай монеты!",
		"pointer": "👇 Нажми «Игры»!",
		"kind": "btn",
		"btn": "games",
	},
]

var hud: HUD
var main: Main
var step_idx := 0
var active := false
var waiting_return := false # true, пока игрок изучает открытое по шагу окно/режим
var _t := 0.0
var _pets_baseline := 0
var _target_rect := Rect2(540, 300, 180, 140)

var _scrims: Array[ColorRect] = []
var _ring_outer: Panel
var _ring: Panel
var _pointer_lbl: Label
var _card: PanelContainer
var _title_lbl: Label
var _desc_lbl: Label

func _init(p_hud: HUD) -> void:
	hud = p_hud
	main = p_hud.main
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 195
	visible = false
	_build_visuals()

func _build_visuals() -> void:
	for i in 4:
		var cr := ColorRect.new()
		cr.color = Color(0.06, 0.05, 0.04, 0.58)
		cr.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(cr)
		_scrims.append(cr)

	# Мягкий золотистый ореол СНАРУЖИ выреза (draw_center = false -> внутри 100% прозрачно и чётко!)
	_ring_outer = Panel.new()
	_ring_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var osb := StyleBoxFlat.new()
	osb.draw_center = false
	osb.border_color = Color(1.0, 0.84, 0.28, 0.38)
	osb.set_border_width_all(10)
	osb.set_corner_radius_all(26)
	_ring_outer.add_theme_stylebox_override("panel", osb)
	add_child(_ring_outer)

	_ring = Panel.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rsb := StyleBoxFlat.new()
	rsb.draw_center = false
	rsb.border_color = Color(1.0, 0.86, 0.28, 0.98)
	rsb.set_border_width_all(4)
	rsb.set_corner_radius_all(20)
	_ring.add_theme_stylebox_override("panel", rsb)
	add_child(_ring)

	_pointer_lbl = UI.lbl("👇 Нажми сюда!", 20, Color(1.0, 0.96, 0.78), false, true)
	_pointer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer_lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.06, 0.95))
	_pointer_lbl.add_theme_constant_override("outline_size", 6)
	add_child(_pointer_lbl)

	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UI.sb(Color(0.995, 0.968, 0.915, 0.97), 22, UI.SAGE, 3, 10, 14))
	_card.custom_minimum_size = Vector2(580, 0)
	_card.size = Vector2(580, 122)
	var vb := UI.vb(6)
	var hdr := UI.hb(10)
	_title_lbl = UI.lbl("", 21, UI.SAGE_D, false, true)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_title_lbl)
	var skip_b := UI.btn("Пропустить", "", func(): finish(true), "secondary", 36)
	skip_b.add_theme_font_size_override("font_size", 15)
	hdr.add_child(skip_b)
	vb.add_child(hdr)
	_desc_lbl = UI.lbl("", 17, UI.BROWN, true, true)
	_desc_lbl.custom_minimum_size = Vector2(540, 0)
	vb.add_child(_desc_lbl)
	_card.add_child(vb)
	add_child(_card)

func start(from_step := 0) -> void:
	if main == null or hud == null:
		return
	step_idx = clampi(from_step, 0, STEPS.size() - 1)
	active = true
	waiting_return = false
	_pets_baseline = int(Game.state.counters.get("pets", 0))
	if hud.hint_wrap:
		hud.hint_wrap.visible = false
	visible = true
	_apply_step()

func _apply_step() -> void:
	if not active or step_idx >= STEPS.size():
		finish(false)
		return
	var st: Dictionary = STEPS[step_idx]
	_title_lbl.text = str(st.title)
	_desc_lbl.text = str(st.desc)
	_pointer_lbl.text = str(st.pointer)
	waiting_return = false
	visible = true
	if st.has("voice"):
		Sfx.play_voice_once(str(st.voice))
	# Для шага «Угостить» убеждаемся, что крыска выбрана и боковая панель питомца раскрыта на вкладке «Общение»!
	if str(st.id) == "treat_rat":
		if main.selected == null and not main.rat_nodes().is_empty():
			main.select_rat(main.rat_nodes()[0])
		if hud.has_method("set_pet_drawer_open"):
			hud.set_pet_drawer_open(true, "social")
	if str(st.id) == "pet_rat":
		_pets_baseline = int(Game.state.counters.get("pets", 0))
	_update_layout()

func notify_action(action_id: String) -> void:
	if not active or step_idx >= STEPS.size():
		return
	var cur_id: String = str(STEPS[step_idx].id)
	if action_id != cur_id:
		return
	Sfx.play("pop", 1.18)
	if action_id in ["open_cage", "open_care", "open_shop", "open_decor", "open_games"]:
		# Прячем затемнение, чтобы игрок спокойно попробовал открытое окно/режим!
		waiting_return = true
		visible = false
		if step_idx == STEPS.size() - 1:
			# Последний шаг выполнен — награждаем сразу при открытии «Игр»!
			finish(false)
	else:
		step_idx += 1
		_apply_step()

func notify_returned_to_cage() -> void:
	if not active or not waiting_return:
		return
	waiting_return = false
	step_idx += 1
	_apply_step()

func finish(skipped := false) -> void:
	active = false
	waiting_return = false
	visible = false
	Game.state["tutorial_done"] = true
	if not skipped and not Game.flag("tutorial_rewarded"):
		Game.state.flags["tutorial_rewarded"] = true
		Game.add_coins(30)
		Sfx.play("sparkle")
		if hud:
			hud.toast("Обучение пройдено! +30 монет на подарки крыске! 🎉")
	Game.save_game()
	if hud:
		hud.refresh_soft()

func is_blocking_at(pos: Vector2) -> bool:
	if not active or not visible or waiting_return:
		return false
	if _card and _card.get_global_rect().has_point(pos):
		return true
	# Внутри подсвеченного выреза пропускаем клики/поглаживания в игру!
	return not _target_rect.has_point(pos)

func _resolve_target_rect() -> Rect2:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return Rect2(480, 260, 240, 180)
	var st: Dictionary = STEPS[step_idx]
	if str(st.kind) == "rat":
		var r: Rat = main.selected if (main.selected and is_instance_valid(main.selected)) else (main.rat_nodes()[0] if not main.rat_nodes().is_empty() else null)
		if r and is_instance_valid(r) and main.rig and main.rig.cam and not main.rig.cam.is_position_behind(r.focus_pos()):
			var sp := main.rig.cam.unproject_position(r.focus_pos())
			var sz := Vector2(210, 175)
			return Rect2(sp - sz * 0.5, sz)
		return Rect2(vp * 0.5 - Vector2(110, 85), Vector2(220, 170))
	var ctrl: Control = null
	match str(st.get("btn", "")):
		"treat": ctrl = hud.treat_btn
		"cage": ctrl = hud.cage_top_btn
		"care": ctrl = hud.care_dock_btn
		"shop": ctrl = hud.shop_dock_btn
		"decor": ctrl = hud.decor_top_btn
		"games": ctrl = hud.games_dock_btn
	if ctrl and is_instance_valid(ctrl) and ctrl.is_visible_in_tree():
		var gr := ctrl.get_global_rect()
		if gr.size.x > 4.0 and gr.size.y > 4.0:
			return gr.grow(8.0)
	return Rect2(vp * 0.5 - Vector2(90, 40), Vector2(180, 80))

func _update_layout() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var r := _resolve_target_rect()
	r.position.x = clampf(r.position.x, 4.0, vp.x - 40.0)
	r.position.y = clampf(r.position.y, 4.0, vp.y - 40.0)
	r.size.x = minf(r.size.x, vp.x - r.position.x - 4.0)
	r.size.y = minf(r.size.y, vp.y - r.position.y - 4.0)
	_target_rect = r

	# 4 затемняющие панели вокруг выреза (top, bottom, left, right)
	_scrims[0].position = Vector2(0, 0)
	_scrims[0].size = Vector2(vp.x, r.position.y)
	_scrims[1].position = Vector2(0, r.end.y)
	_scrims[1].size = Vector2(vp.x, maxf(0.0, vp.y - r.end.y))
	_scrims[2].position = Vector2(0, r.position.y)
	_scrims[2].size = Vector2(r.position.x, r.size.y)
	_scrims[3].position = Vector2(r.end.x, r.position.y)
	_scrims[3].size = Vector2(maxf(0.0, vp.x - r.end.x), r.size.y)

	var pulse := sin(_t * 5.2) * 4.0
	_ring.position = r.position - Vector2(pulse, pulse)
	_ring.size = r.size + Vector2(pulse * 2.0, pulse * 2.0)
	if _ring_outer:
		_ring_outer.position = _ring.position - Vector2(6.0, 6.0)
		_ring_outer.size = _ring.size + Vector2(12.0, 12.0)

	# Указатель со стрелкой над или под подсвеченной зоной
	var bob := sin(_t * 6.5) * 6.0
	var in_upper := (r.position.y + r.size.y * 0.5) < vp.y * 0.45
	var psize := _pointer_lbl.get_combined_minimum_size()
	var px := clampf(r.position.x + r.size.x * 0.5 - psize.x * 0.5, 16.0, vp.x - psize.x - 16.0)
	var py := (r.end.y + 12.0 + bob) if in_upper else (r.position.y - psize.y - 12.0 - bob)
	_pointer_lbl.position = Vector2(px, clampf(py, 10.0, vp.y - psize.y - 10.0))

	# Компактная карточка с объяснением — строго в противоположной половине экрана, чтобы ничего не перекрывать!
	var cw := minf(600.0, vp.x - 48.0)
	_card.custom_minimum_size = Vector2(cw, 0)
	_desc_lbl.custom_minimum_size = Vector2(cw - 44.0, 0)
	var ch := clampf(_card.get_combined_minimum_size().y, 112.0, 146.0)
	_card.size = Vector2(cw, ch)
	var cy := (vp.y - ch - 104.0) if in_upper else 88.0
	# Если цель в центре/вверху (крыска или кнопка сверху), ставим карточку так, чтобы НЕ закрывать цель!
	if not in_upper and r.position.y < cy + ch + 46.0:
		cy = vp.y - ch - 108.0
	_card.position = Vector2((vp.x - cw) * 0.5, clampf(cy, 18.0, vp.y - ch - 18.0))

func _process(delta: float) -> void:
	if not active:
		return
	_t += minf(delta, 0.05)
	if waiting_return:
		if not hud._modal_open and main.mode == "normal":
			notify_returned_to_cage()
		return
	# Автоматическая проверка выполнения шагов взаимодействия с 3D-крыской
	var cur_id: String = str(STEPS[step_idx].id)
	if cur_id == "select_rat" and main.selected != null:
		notify_action("select_rat")
		return
	elif cur_id == "pet_rat" and int(Game.state.counters.get("pets", 0)) > _pets_baseline:
		notify_action("pet_rat")
		return
	_update_layout()

class_name HUD
extends CanvasLayer
## Полный мобильный интерфейс «Крыски дома» (RAT HOME) на русском языке:
## вступительная кат-сцена с конструктором, HUD, карточка питомца, магазин (9 разделов),
## уход, дрессировка трюков, задания/достижения, фоторежим, альбом, настройки и памятная табличка.

var main: Main

var root: Control
var hud_box: Control
var top_bar: HBoxContainer
var left_rail: VBoxContainer
var album_left_btn: Button
var cam_toggle_btn: Button
var cam_menu_panel: PanelContainer
var hint_wrap: PanelContainer
var hint_lbl: Label
var pet_drawer_wrap: VBoxContainer
var sel_panel: PanelContainer
var sel_box: VBoxContainer
var _pet_drawer_open := true
var _pet_drawer_tab := "social" # "social" (Общение) / "play" (Досуг)
var dock_wrap: PanelContainer
var coins_lbl: Label
var pets_lbl: Label
var pets_top_btn: Button
var pets_dock_btn: Button
var cage_top_btn: Button
var decor_top_btn: Button
var shop_dock_btn: Button
var care_dock_btn: Button
var games_dock_btn: Button
var treat_btn: Button
var cam_box: Control
var pet_mode_btn: Button
var play_mode_btn: Button
var pen_switch_btn: Button
var quests_btn: Button
var tutorial: GuidedTutorial
var loading_screen: LoadingScreen
var toast_panel: PanelContainer
var toast_lbl: Label
var _toast_t := 0.0

var photo_ui: Control
var decor_ui: Control
var decor_tray: HBoxContainer
var decor_info: Label
var cutscene_ui: Control
var cutscene_lbl: Label

var modal_backdrop: ColorRect
var modal_host: CenterContainer
var _modal_open := false
var _selected_decor_item := ""

# Состояние конструктора питомца (для зоомагазина в интро и Центра знакомства)
var _custom_coat := "white_stripe"
var _custom_eye := "black"
var _custom_ears := "normal"
var _custom_rex := false
var _custom_sex := "m"
var _custom_name := "Тимма"
var _preview_rat: RatModel = null
var _preview_turntable: Node3D = null
var _preview_yaw := 0.55
var _preview_dragging := false

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.make_theme()
	add_child(root)

	_build_main_hud()
	_build_photo_ui()
	_build_decor_ui()
	_build_cutscene_ui()
	_build_toast()
	_build_modal_layer()
	tutorial = GuidedTutorial.new(self)
	root.add_child(tutorial)

	Game.coins_changed.connect(func(_v): refresh_soft())
	Game.changed.connect(refresh_soft)
	Game.rats_changed.connect(refresh_soft)
	Game.toast.connect(func(msg): toast(msg, "info"))
	refresh_soft()

func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0 and toast_panel:
			toast_panel.visible = false
			_refresh_hint()
	if _preview_turntable and is_instance_valid(_preview_turntable):
		# Фиксированный ракурс 3/4 (мордочка чётко видна и смотрит ВПРАВО!)
		_preview_turntable.rotation.y = -2.30

func show_loading_screen() -> LoadingScreen:
	if loading_screen and is_instance_valid(loading_screen):
		loading_screen.queue_free()
	loading_screen = LoadingScreen.new()
	root.add_child(loading_screen)
	return loading_screen

func is_over_ui(pos: Vector2) -> bool:
	if loading_screen and is_instance_valid(loading_screen):
		return true
	if _modal_open:
		return true
	if tutorial and tutorial.is_blocking_at(pos):
		return true
	if cutscene_ui and cutscene_ui.visible:
		return true
	if photo_ui and photo_ui.visible:
		return _hit_visible_buttons(photo_ui, pos)
	if decor_ui and decor_ui.visible:
		return _hit_visible_buttons(decor_ui, pos)
	if hud_box and hud_box.visible:
		for c in [top_bar, hint_wrap, left_rail, cam_menu_panel, pet_drawer_wrap, dock_wrap]:
			if c and c.visible and c.get_global_rect().has_point(pos):
				return true
	return false

func _hit_visible_buttons(node: Control, pos: Vector2) -> bool:
	for c in node.get_children():
		if c is Control and c.visible:
			if (c is Button or c is PanelContainer) and c.get_global_rect().has_point(pos):
				return true
			if _hit_visible_buttons(c, pos):
				return true
	return false

# =====================================================================
#  Основной HUD
# =====================================================================
func _build_main_hud() -> void:
	hud_box = Control.new()
	hud_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_box)

	var outer := MarginContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_theme_constant_override("margin_left", 16)
	outer.add_theme_constant_override("margin_right", 16)
	outer.add_theme_constant_override("margin_top", 14)
	outer.add_theme_constant_override("margin_bottom", 14)
	hud_box.add_child(outer)

	var vbox := UI.vb(10)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(vbox)

	# --- Верхняя панель ---
	top_bar = UI.hb(8)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_bar)

	# Монеты
	var coin_p := PanelContainer.new()
	coin_p.add_theme_stylebox_override("panel", UI.sb(UI.CREAM, 20, UI.CREAM2, 2, 4, 8))
	var ch := UI.hb(6)
	ch.add_child(UI.icon("icons/coin", 34))
	coins_lbl = UI.lbl("100", 22, UI.BROWN, false, true)
	ch.add_child(coins_lbl)
	coin_p.add_child(ch)
	top_bar.add_child(coin_p)

	# Кол-во крысок (динамическая иконка: 1 крыска при 1 питомце, 2 крыски при 2+!)
	pets_top_btn = UI.btn("1", "icons/pet_one", func(): open_pets_list(), "secondary", 52)
	pets_lbl = Label.new() # используем текст кнопки
	pets_top_btn.name = "PetsTopBtn"
	top_bar.add_child(pets_top_btn)

	# Кнопка «Клетка» слева сверху: открывает состояние клетки (миска, вода, чистота, подстилка и улучшения!)
	cage_top_btn = UI.btn("", "habitats/two_level_cage", func(): open_cage_status(), "secondary", 52)
	cage_top_btn.name = "CageTopBtn"
	cage_top_btn.tooltip_text = "Состояние клетки: корм, вода, чистота и пол"
	top_bar.add_child(cage_top_btn)

	# Верхний центр оставляем полностью чистым и открытым для обзора клетки!
	var sp_mid := Control.new(); sp_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sp_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp_mid)

	# Справа: Обустроить и Настройки
	decor_top_btn = UI.btn("Обустроить", "", func(): enter_decor_mode(true), "secondary", 52)
	top_bar.add_child(decor_top_btn)
	top_bar.add_child(UI.btn("", "icons/settings", func(): open_settings(), "secondary", 52))

	# --- Мягкая стартовая подсказка (можно скрыть) ---
	hint_wrap = PanelContainer.new()
	hint_wrap.add_theme_stylebox_override("panel", UI.sb(Color(0.99, 0.96, 0.89, 0.94), 18, UI.SAGE, 2, 3, 8))
	hint_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var hh := UI.hb(10)
	hint_lbl = UI.lbl("", 18, UI.BROWN, false, true)
	hh.add_child(hint_lbl)
	hh.add_child(UI.btn("×", "", func(): Game.set_setting("hints", false), "ghost", 34))
	hint_wrap.add_child(hh)
	vbox.add_child(hint_wrap)

	# --- Средняя зона: слева Фотоальбом + Камера (ракурсы), центр свободен, справа скрываемая панель питомца ---
	var mid_row := UI.hb(10)
	mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(mid_row)

	# Левая колонка прямо под монетками: Фотоальбом (новая иконка книги!) + Камера с выпадающим меню ракурсов!
	var left_wrap := UI.hb(8)
	left_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_row.add_child(left_wrap)

	left_rail = UI.vb(8)
	left_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	album_left_btn = UI.btn("", "icons/photo_album", func():
		if cam_menu_panel:
			cam_menu_panel.visible = false
		open_album(), "secondary", 56)
	album_left_btn.custom_minimum_size = Vector2(58, 56)
	album_left_btn.tooltip_text = "Фотоальбом"
	left_rail.add_child(album_left_btn)

	cam_toggle_btn = UI.btn("", "icons/camera", func(): toggle_cam_menu(), "secondary", 56)
	cam_toggle_btn.custom_minimum_size = Vector2(58, 56)
	cam_toggle_btn.tooltip_text = "Камера и ракурсы"
	left_rail.add_child(cam_toggle_btn)
	left_wrap.add_child(left_rail)

	# Выпадающее меню выбора режима камеры (иконки + подписи!)
	cam_menu_panel = PanelContainer.new()
	cam_menu_panel.add_theme_stylebox_override("panel", UI.sb(Color(0.995, 0.968, 0.915, 0.96), 20, UI.SAGE, 2, 8, 10))
	cam_menu_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cam_menu_panel.visible = false
	cam_box = cam_menu_panel
	var cam_vb := UI.vb(6)
	cam_vb.add_child(UI.lbl("Камера:", 15, UI.SAGE_D, false, true))
	var cm_cage := UI.btn("Вся клетка", "habitats/two_level_cage", func():
		cam_menu_panel.visible = false
		main.select_rat(null)
		main.rig.reset_view()
		main.focus_area("cage"), "secondary", 46)
	cm_cage.alignment = HORIZONTAL_ALIGNMENT_LEFT
	cam_vb.add_child(cm_cage)
	var cm_near := UI.btn("Вблизи", "icons/pet_one", func():
		cam_menu_panel.visible = false
		if main.selected:
			main.follow_selected(true)
		elif not main.rat_nodes().is_empty():
			main.select_rat(main.rat_nodes()[0])
			main.follow_selected(true), "secondary", 46)
	cm_near.alignment = HORIZONTAL_ALIGNMENT_LEFT
	cam_vb.add_child(cm_near)
	var cm_follow := UI.btn("Следить", "icons/training_target", func():
		cam_menu_panel.visible = false
		if main.selected:
			main.follow_selected(false)
		elif not main.rat_nodes().is_empty():
			main.select_rat(main.rat_nodes()[0])
			main.follow_selected(false), "secondary", 46)
	cm_follow.alignment = HORIZONTAL_ALIGNMENT_LEFT
	cam_vb.add_child(cm_follow)
	var cm_photo := UI.btn("Фоторежим", "icons/camera", func():
		cam_menu_panel.visible = false
		if main.selected:
			main.follow_selected(true)
		enter_photo_mode(true), "primary", 46)
	cm_photo.alignment = HORIZONTAL_ALIGNMENT_LEFT
	cam_vb.add_child(cm_photo)
	cam_menu_panel.add_child(cam_vb)
	left_wrap.add_child(cam_menu_panel)

	# Свободный центр для обзора 3D-клетки
	var center_sp := Control.new()
	center_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_row.add_child(center_sp)

	# Правая скрываемая боковая панель выбранной крыски (с 2 логическими вкладками: «Общение» и «Досуг»!)
	pet_drawer_wrap = UI.vb(6)
	pet_drawer_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pet_drawer_wrap.size_flags_horizontal = Control.SIZE_SHRINK_END
	pet_drawer_wrap.visible = false
	mid_row.add_child(pet_drawer_wrap)

	sel_panel = PanelContainer.new()
	sel_panel.add_theme_stylebox_override("panel", UI.sb(Color(0.995, 0.968, 0.915, 0.95), 22, UI.SAGE, 2, 8, 10))
	sel_box = UI.vb(7)
	sel_panel.add_child(sel_box)
	pet_drawer_wrap.add_child(sel_panel)

	# --- Нижняя панель навигации (компактная и аккуратная — Альбом перенесён под монетки!) ---
	dock_wrap = PanelContainer.new()
	dock_wrap.add_theme_stylebox_override("panel", UI.sb(Color(0.99, 0.96, 0.90, 0.95), 26, UI.CREAM2, 2, 8, 8))
	dock_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var dock := UI.hb(8)
	pets_dock_btn = UI.btn("Питомцы", "icons/pet_one", func(): open_pets_list(), "secondary", 58)
	dock.add_child(pets_dock_btn)
	shop_dock_btn = UI.btn("Магазин", "icons/shop", func(): open_shop("food"), "secondary", 58)
	dock.add_child(shop_dock_btn)
	care_dock_btn = UI.btn("Уход", "icons/pellet_food", func(): open_care(), "secondary", 58)
	dock.add_child(care_dock_btn)
	games_dock_btn = UI.btn("Игры", "icons/training_target", func():
		if tutorial:
			tutorial.notify_action("open_games")
		MiniGames.open_hub(self), "primary", 58)
	dock.add_child(games_dock_btn)
	quests_btn = UI.btn("Задания", "icons/quests", func(): open_quests(), "secondary", 58)
	dock.add_child(quests_btn)
	pen_switch_btn = UI.btn("Манеж", "habitats/playpen", func():
		var next := "pen" if main.view_area == "cage" else "cage"
		main.focus_area(next)
		pen_switch_btn.text = "Клетка" if next == "pen" else "Манеж", "accent", 58)
	pen_switch_btn.visible = false
	dock.add_child(pen_switch_btn)
	dock_wrap.add_child(dock)
	vbox.add_child(dock_wrap)

func _build_photo_ui() -> void:
	photo_ui = Control.new()
	photo_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	photo_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo_ui.visible = false
	root.add_child(photo_ui)

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 24)
	photo_ui.add_child(m)

	var vb := UI.vb(10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(vb)

	var top := UI.hb(10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sp)
	top.add_child(UI.btn("Выйти из фоторежима", "", func(): enter_photo_mode(false), "secondary", 54))
	vb.add_child(top)

	var mid := Control.new(); mid.size_flags_vertical = Control.SIZE_EXPAND_FILL; mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(mid)

	var bot := UI.hb(16)
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot.add_child(UI.btn("Сделать снимок", "icons/camera", func():
		photo_ui.visible = false
		await main.take_photo()
		photo_ui.visible = true, "primary", 68))
	vb.add_child(bot)

func _build_decor_ui() -> void:
	decor_ui = Control.new()
	decor_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	decor_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decor_ui.visible = false
	root.add_child(decor_ui)

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 14)
	m.add_theme_constant_override("margin_bottom", 14)
	decor_ui.add_child(m)

	var vb := UI.vb(10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(vb)

	var top := UI.hb(12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var info_p := PanelContainer.new()
	info_p.add_theme_stylebox_override("panel", UI.sb(UI.CREAM, 18, UI.CREAM2, 2, 4, 10))
	decor_info = UI.lbl("Выбери предмет снизу и нажми на кружок-место в клетке", 20, UI.BROWN, false, true)
	info_p.add_child(decor_info)
	top.add_child(info_p)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sp)
	top.add_child(UI.btn("Готово", "", func(): enter_decor_mode(false), "primary", 56))
	vb.add_child(top)

	var mid := Control.new(); mid.size_flags_vertical = Control.SIZE_EXPAND_FILL; mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(mid)

	var tray_p := PanelContainer.new()
	tray_p.add_theme_stylebox_override("panel", UI.sb(UI.CREAM, 22, UI.CREAM2, 2, 6, 10))
	var tray_sb := UI.scroll_box(true)
	tray_sb.wrap.custom_minimum_size = Vector2(0, 94)
	decor_tray = UI.hb(10)
	tray_sb.scroll.add_child(decor_tray)
	tray_p.add_child(tray_sb.wrap)
	vb.add_child(tray_p)

func _build_cutscene_ui() -> void:
	cutscene_ui = Control.new()
	cutscene_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	cutscene_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutscene_ui.visible = false
	root.add_child(cutscene_ui)

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_bottom", 24)
	m.add_theme_constant_override("margin_top", 20)
	cutscene_ui.add_child(m)

	var vb := UI.vb(12)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(vb)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sp)

	var bot := UI.hb(14)
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.sb(Color(0.995, 0.968, 0.915, 0.96), 22, UI.SAGE, 2, 8, 14))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cutscene_lbl = UI.lbl("", 22, UI.BROWN, true, true)
	cutscene_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(cutscene_lbl)
	bot.add_child(card)
	bot.add_child(UI.btn("Пропустить", "", func():
		if main:
			main.skip_arrival_cutscene(), "secondary", 56))
	vb.add_child(bot)

func show_cutscene_ui(on: bool, text := "") -> void:
	if hud_box:
		hud_box.visible = not on
	if cutscene_ui:
		cutscene_ui.visible = on
	if text != "" and cutscene_lbl:
		cutscene_lbl.text = text

func set_cutscene_text(text: String) -> void:
	if cutscene_lbl:
		cutscene_lbl.text = text

func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.add_theme_stylebox_override("panel", UI.sb(Color(0.24, 0.19, 0.14, 0.92), 18, UI.CREAM2, 1, 6, 12))
	toast_panel.anchor_left = 0.5
	toast_panel.anchor_right = 0.5
	toast_panel.anchor_top = 0.0
	toast_panel.offset_left = -300
	toast_panel.offset_right = 300
	toast_panel.offset_top = 82
	toast_panel.offset_bottom = 136
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.visible = false
	toast_lbl = UI.lbl("", 20, Color.WHITE, true, true)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_lbl)
	root.add_child(toast_panel)

func _build_modal_layer() -> void:
	modal_backdrop = ColorRect.new()
	modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.12, 0.09, 0.06, 0.38)
	modal_backdrop.visible = false
	root.add_child(modal_backdrop)

	modal_host = CenterContainer.new()
	modal_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_host.visible = false
	root.add_child(modal_host)

# =====================================================================
#  Обновление и уведомления
# =====================================================================
func toast(msg: String, _kind := "info") -> void:
	if msg == "":
		return
	toast_lbl.text = msg
	toast_panel.visible = true
	_toast_t = 3.2
	if hint_wrap:
		hint_wrap.visible = false

func refresh_soft() -> void:
	if Game.state.is_empty():
		return
	if coins_lbl:
		coins_lbl.text = str(int(Game.state.coins))
	var n_rats := Game.live_rats().size()
	var rat_ico := UI.tex("icons/pets" if n_rats >= 2 else "icons/pet_one")
	if pets_top_btn:
		pets_top_btn.text = str(n_rats)
		if rat_ico:
			pets_top_btn.icon = rat_ico
	if pets_dock_btn and rat_ico:
		pets_dock_btn.icon = rat_ico
	if cage_top_btn:
		var cage_ico := UI.tex("habitats/three_level_cage" if int(Game.state.cage.level) >= 2 else "habitats/two_level_cage")
		if cage_ico:
			cage_top_btn.icon = cage_ico
		var low := float(Game.state.cage.bowl.pellets) < 30.0 or float(Game.state.cage.water.level) < 35.0 or Game.clean_avg() < 45.0
		_set_btn_style(cage_top_btn, "accent" if low else "secondary")
	if pen_switch_btn:
		pen_switch_btn.visible = bool(Game.state.playpen)
	if quests_btn:
		var unc := Game.daily_unclaimed_count()
		quests_btn.text = ("Задания (%d)" % unc) if unc > 0 else "Задания"
	_refresh_hint()
	on_selection()

func _refresh_hint() -> void:
	if not hint_wrap:
		return
	if not bool(Game.setting("hints")) or not bool(Game.state.intro_done) or _toast_t > 0.0 or (tutorial and tutorial.active):
		hint_wrap.visible = false
		return
	var next_q: Dictionary = {}
	for q in Data.QUESTS:
		if q.group == "start" and not bool(Game.state.quests.get(q.id, false)):
			next_q = q
			break
	if next_q.is_empty():
		hint_wrap.visible = false
	else:
		hint_lbl.text = "Совет: %s (+%d монет)" % [next_q.name, int(next_q.reward)]
		hint_wrap.visible = true

func toggle_cam_menu() -> void:
	if cam_menu_panel == null:
		return
	cam_menu_panel.visible = not cam_menu_panel.visible

func set_pet_drawer_open(open: bool, tab := "") -> void:
	_pet_drawer_open = open
	if tab != "":
		_pet_drawer_tab = tab
	on_selection()

func on_selection() -> void:
	if not sel_panel or not pet_drawer_wrap or not main:
		return
	UI.clear(sel_box)
	treat_btn = null
	var r: Rat = main.selected
	if r == null or not is_instance_valid(r) or main.mode != "normal":
		pet_drawer_wrap.visible = false
		return
	pet_drawer_wrap.visible = true

	if not _pet_drawer_open:
		# Компактный скрытый язычок сбоку справа — клетка полностью открыта!
		var exp_b := UI.btn("◀ " + r.display_name(), "icons/pet_one", func():
			_pet_drawer_open = true
			on_selection(), "primary", 52)
		sel_box.add_child(exp_b)
		return

	# Шапка боковой панели: имя питомца + кнопка свернуть (▶)
	var hdr := UI.hb(6)
	var name_b := UI.btn(r.display_name(), "icons/pet_one", func(): open_card(r), "ghost", 42)
	name_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	hdr.add_child(name_b)
	var hide_b := UI.btn("▶", "", func():
		_pet_drawer_open = false
		on_selection(), "secondary", 40)
	hide_b.custom_minimum_size = Vector2(42, 40)
	hide_b.tooltip_text = "Свернуть панель"
	hdr.add_child(hide_b)
	sel_box.add_child(hdr)

	# 2 логические вкладки: «Общение» (уход и контакт) и «Досуг» (игры, трюки, фото)
	var tabs := UI.hb(6)
	var t_soc := UI.btn("Общение", "", func():
		_pet_drawer_tab = "social"
		on_selection(), "primary" if _pet_drawer_tab == "social" else "secondary", 38)
	t_soc.add_theme_font_size_override("font_size", 15)
	t_soc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t_play := UI.btn("Досуг", "", func():
		_pet_drawer_tab = "play"
		on_selection(), "primary" if _pet_drawer_tab == "play" else "secondary", 38)
	t_play.add_theme_font_size_override("font_size", 15)
	t_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(t_soc)
	tabs.add_child(t_play)
	sel_box.add_child(tabs)

	if _pet_drawer_tab == "social":
		treat_btn = UI.btn("Угостить", "icons/fruit_treat", func():
			var msg := r.cmd_treat()
			if msg != "":
				toast(msg, "rat")
			if tutorial:
				tutorial.notify_action("treat_rat")
			refresh_soft(), "primary", 48)
		treat_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sel_box.add_child(treat_btn)

		var call_b := UI.btn("Позвать", "icons/call_paw", func():
			var msg := r.cmd_call()
			if msg != "":
				toast(msg, "rat"), "secondary", 46)
		call_b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sel_box.add_child(call_b)

		var card_b := UI.btn("Карточка", "icons/pet_one", func(): open_card(r), "secondary", 46)
		card_b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sel_box.add_child(card_b)
	else:
		play_mode_btn = UI.btn("Поиграть" if not main.play_mode else "Стоп игра", "icons/training_target", func():
			main.play_mode = not main.play_mode
			if main.play_mode:
				r.descend_for_play()
				toast("Води пальцем по полу или полке — %s побежит за пёрышком!" % r.display_name())
			else:
				if main.world:
					main.world.show_feather(Vector3.ZERO, false)
				r.cmd_release()
			on_selection(), "accent" if main.play_mode else "secondary", 48)
		play_mode_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sel_box.add_child(play_mode_btn)

		var tr_b := UI.btn("Трюки", "icons/quests", func(): open_training(r), "secondary", 46)
		tr_b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sel_box.add_child(tr_b)

		var ward_b := UI.btn("Наряды", "icons/wardrobe", func(): open_wardrobe(r), "secondary", 46)
		ward_b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sel_box.add_child(ward_b)

# =====================================================================
#  Модальные окна (база)
# =====================================================================
func _open_modal(title: String, min_size := Vector2(780, 520), closable := true) -> VBoxContainer:
	_close_modal()
	_modal_open = true
	modal_backdrop.visible = true
	modal_host.visible = true

	var panel := PanelContainer.new()
	var vp := root.get_viewport_rect().size
	if vp.x > 0.0 and vp.y > 0.0:
		panel.custom_minimum_size = Vector2(minf(min_size.x, vp.x - 36.0), minf(min_size.y, vp.y - 32.0))
	else:
		panel.custom_minimum_size = min_size
	modal_host.add_child(panel)

	var vb := UI.vb(12)
	panel.add_child(vb)

	var hdr := UI.hb(10)
	var t := UI.lbl(title, 28, UI.BROWN, false, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)
	if closable:
		hdr.add_child(UI.btn("✕", "", func(): _close_modal(), "secondary", 46))
	vb.add_child(hdr)

	var sb := UI.scroll_box(false)
	vb.add_child(sb.wrap)

	var body := UI.vb(12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb.scroll.add_child(body)
	return body

func _open_fullscreen_modal(title: String, closable := true) -> VBoxContainer:
	_close_modal()
	_modal_open = true
	if hud_box:
		hud_box.visible = false
	modal_backdrop.visible = true
	modal_host.visible = true

	var wrap := MarginContainer.new()
	wrap.custom_minimum_size = root.get_viewport_rect().size
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("margin_left", 14)
	wrap.add_theme_constant_override("margin_right", 14)
	wrap.add_theme_constant_override("margin_top", 12)
	wrap.add_theme_constant_override("margin_bottom", 12)
	modal_host.add_child(wrap)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UI.sb(UI.CREAM, 22, UI.SAGE, 2, 10, 16))
	wrap.add_child(panel)

	var vb := UI.vb(10)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(vb)

	var hdr := UI.hb(10)
	var t := UI.lbl(title, 26, UI.BROWN, false, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)
	if closable:
		hdr.add_child(UI.btn("✕ Закрыть", "", func(): _close_modal(), "secondary", 46))
	vb.add_child(hdr)

	var body := UI.vb(10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body)
	return body

func _close_modal() -> void:
	_modal_open = false
	_preview_rat = null
	_preview_turntable = null
	_preview_dragging = false
	if hud_box and main and main.mode == "normal":
		hud_box.visible = true
	if modal_backdrop:
		modal_backdrop.visible = false
	if modal_host:
		modal_host.visible = false
		UI.clear(modal_host)

func back() -> bool:
	for c in root.get_children():
		if c is TrickTraining.LiveTrick3DOverlay:
			c.close_session(false)
			return true
	if _modal_open:
		_close_modal()
		if main and main.mode == "session":
			main.end_session(main.selected)
		return true
	if main.mode == "photo":
		enter_photo_mode(false)
		return true
	if main.mode == "decor":
		enter_decor_mode(false)
		return true
	return false

func confirm_exit() -> void:
	var body := _open_modal("Выйти из игры?", Vector2(520, 220))
	body.add_child(UI.lbl("Прогресс сохраняется автоматически. Хочешь выйти из RAT HOME?", 22))
	var row := UI.hb(12)
	row.add_child(UI.btn("Остаться", "", func(): _close_modal(), "secondary", 56))
	row.add_child(UI.btn("Выйти", "", func():
		Game.save_game()
		main.get_tree().quit(), "accent", 56))
	body.add_child(row)

# =====================================================================
#  1. Приветствие, визуальный выбор крыски из зоомагазина и кат-сцена
# =====================================================================
func start_intro() -> void:
	Sfx.play_voice_once("intro_welcome")
	var body := _open_modal("Добро пожаловать домой!", Vector2(720, 340), false)
	body.add_child(UI.lbl("В твоей уютной комнате на комоде уже стоит просторная клетка с домиком, гамаком, миской и свежей водичкой.", 22, UI.BROWN, true, false))
	body.add_child(UI.lbl("Давай заглянем в зоомагазин и выберем твою первую крыску!", 22, UI.SAGE_D, true, true))

	var row := UI.hb(12)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(sp)
	row.add_child(UI.btn("Выбрать крыску в зоомагазине →", "", func(): _show_intro_customizer(), "primary", 60))
	body.add_child(row)

func _show_intro_customizer() -> void:
	Sfx.play_voice_once("intro_choose_rat")
	var body := _open_modal("Зоомагазин — выбери свою первую крыску", Vector2(1180, 672), false)
	_build_customizer_controls(body, func():
		var rats := Game.live_rats()
		var first_node: Rat = null
		if not rats.is_empty():
			var r: Dictionary = rats[0]
			r.name = _custom_name.strip_edges() if _custom_name.strip_edges() != "" else "Тимма"
			r.sex = _custom_sex
			r.app = Data.appearance_from_coat(_custom_coat, _custom_eye, _custom_ears, _custom_rex)
			main.refresh_rat_model(int(r.id))
			if main.rats.has(int(r.id)):
				first_node = main.rats[int(r.id)]
		Game.state.intro_done = true
		Game.set_flag("named")
		Game.save_game()
		_close_modal()
		main.play_arrival_cutscene(first_node), "Забрать домой!")

func _set_btn_style(b: Button, style: String) -> void:
	match style:
		"primary":
			b.add_theme_stylebox_override("normal", UI.sb(UI.SAGE, 18, UI.SAGE_D, 1, 3, 12))
			b.add_theme_stylebox_override("hover", UI.sb(UI.SAGE.lightened(0.08), 18, UI.SAGE_D, 1, 3, 12))
			b.add_theme_stylebox_override("pressed", UI.sb(UI.SAGE_D, 18, UI.SAGE_D, 1, 1, 12))
			for c in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(c, Color.WHITE)
		"secondary":
			b.add_theme_stylebox_override("normal", UI.sb(UI.CREAM2, 18, Color(0.80, 0.73, 0.63), 1, 2, 12))
			b.add_theme_stylebox_override("hover", UI.sb(UI.CREAM2.lightened(0.12), 18, Color(0.75, 0.67, 0.56), 1, 2, 12))
			b.add_theme_stylebox_override("pressed", UI.sb(UI.CREAM2.darkened(0.08), 18, Color(0.70, 0.62, 0.52), 1, 0, 12))
			for c in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(c, UI.BROWN)

func _build_live_3d_preview() -> Control:
	# Левая колонка: живая 3D-витрина крыски в фиксированном ракурсе 3/4 (мордочка смотрит ВПРАВО и полностью в кадре!)
	var wrap := UI.vb(6)
	wrap.custom_minimum_size = Vector2(410, 490)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.sb(Color(0.24, 0.20, 0.17), 20, UI.SAGE, 2, 4, 4))
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(410, 470)

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(svc)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.size = Vector2i(440, 440)
	svc.add_child(vp)

	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.27, 0.23, 0.19)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.98, 0.92, 0.85)
	e.ambient_light_energy = 0.56
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.95
	we.environment = e
	vp.add_child(we)

	var key_l := DirectionalLight3D.new()
	key_l.rotation = Vector3(-0.62, 0.55, 0)
	key_l.light_energy = 0.72
	key_l.light_color = Color(1.0, 0.96, 0.90)
	vp.add_child(key_l)

	var fill_l := DirectionalLight3D.new()
	fill_l.rotation = Vector3(-0.35, -2.2, 0)
	fill_l.light_energy = 0.30
	fill_l.light_color = Color(0.86, 0.92, 1.0)
	vp.add_child(fill_l)

	# Студийная подставка
	var ped := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 1.65; pc.bottom_radius = 1.75; pc.height = 0.22; pc.radial_segments = 32
	ped.mesh = pc
	ped.position = Vector3(0, -0.11, 0)
	ped.material_override = Items3D.mat(Color(0.64, 0.52, 0.39), 0.78, "wood")
	vp.add_child(ped)

	_preview_turntable = Node3D.new()
	_preview_yaw = -2.30
	_preview_turntable.rotation.y = -2.30
	vp.add_child(_preview_turntable)

	_preview_rat = RatModel.new()
	_preview_rat.build(Data.appearance_from_coat(_custom_coat, _custom_eye, _custom_ears, _custom_rex))
	_preview_rat.scale = Vector3.ONE * 1.0
	_preview_turntable.add_child(_preview_rat)

	var cam := Camera3D.new()
	cam.fov = 34.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.38, 4.95), Vector3(0.10, 0.44, 0.0), Vector3.UP)
	cam.current = true

	wrap.add_child(frame)
	return wrap

func _build_customizer_controls(body: VBoxContainer, on_confirm: Callable, confirm_text: String) -> void:
	var split := UI.hb(18)
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)

	# Слева: чистая живая 3D-крыска (без лишних кнопок анимаций!)
	split.add_child(_build_live_3d_preview())

	# Справа: имя + кубик случайного имени + быстрые варианты имён + пол + сетка окрасов (всё влезает без скролла!)
	var right := UI.vb(7)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)

	right.add_child(UI.lbl("Имя и пол:", 19, UI.BROWN, false, true))
	var top := UI.hb(8)
	var name_ed := LineEdit.new()
	name_ed.text = _custom_name
	name_ed.placeholder_text = "Имя крыски..."
	name_ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_ed.text_changed.connect(func(v): _custom_name = v)
	top.add_child(name_ed)

	# Игровой кубик 🎲 — генерирует случайное имя по выбранному полу!
	var dice_btn := UI.btn("🎲", "", func():
		var pool: Array = Data.NAMES_M if _custom_sex == "m" else Data.NAMES_F
		var pick: String = pool[Game.rng.randi() % pool.size()]
		if pick == _custom_name and pool.size() > 1:
			pick = pool[(pool.find(pick) + 1) % pool.size()]
		_custom_name = pick
		name_ed.text = pick, "accent", 50)
	dice_btn.custom_minimum_size = Vector2(56, 50)
	dice_btn.tooltip_text = "Случайное имя"
	dice_btn.add_theme_font_size_override("font_size", 24)
	top.add_child(dice_btn)

	var refs := {}
	var desc_lbl := UI.lbl("", 17, UI.SAGE_D, true, true)
	var name_chips := HFlowContainer.new()
	name_chips.add_theme_constant_override("h_separation", 6)
	name_chips.add_theme_constant_override("v_separation", 6)

	var rebuild_name_chips := func():
		UI.clear(name_chips)
		var pool: Array = Data.NAMES_M if _custom_sex == "m" else Data.NAMES_F
		for i in mini(6, pool.size()):
			var sug: String = pool[i]
			var cb := UI.btn(sug, "", func():
				_custom_name = sug
				name_ed.text = sug, "secondary", 36)
			cb.add_theme_font_size_override("font_size", 15)
			name_chips.add_child(cb)

	var sync_ui := func():
		_set_btn_style(refs["m"], "primary" if _custom_sex == "m" else "secondary")
		_set_btn_style(refs["f"], "primary" if _custom_sex == "f" else "secondary")
		refs["ear"].text = "Ушки: " + ("Дамбо" if _custom_ears == "dumbo" else "Стандарт")
		refs["rex"].text = "Шерсть: " + ("Рекс" if _custom_rex else "Гладкая")
		refs["eye"].text = "Глаза: " + Data.EYES[_custom_eye].name
		var app_d := Data.appearance_from_coat(_custom_coat, _custom_eye, _custom_ears, _custom_rex)
		desc_lbl.text = Data.describe_appearance(app_d)

	var btn_m := UI.btn("♂ Самец", "", func():
		_custom_sex = "m"
		rebuild_name_chips.call()
		sync_ui.call(), "primary" if _custom_sex == "m" else "secondary", 50)
	var btn_f := UI.btn("♀ Самка", "", func():
		_custom_sex = "f"
		rebuild_name_chips.call()
		sync_ui.call(), "primary" if _custom_sex == "f" else "secondary", 50)
	refs["m"] = btn_m
	refs["f"] = btn_f
	top.add_child(btn_m)
	top.add_child(btn_f)
	right.add_child(top)
	right.add_child(name_chips)
	rebuild_name_chips.call()

	# Компактная сетка иконок всех 21 окрасов (7×3 — ВСЁ видно сразу без прокрутки, описание ниже!)
	right.add_child(UI.lbl("Выбери окрас (нажми на иконку):", 17, UI.BROWN, false, true))
	var coat_grid := GridContainer.new()
	coat_grid.columns = 7
	coat_grid.add_theme_constant_override("h_separation", 6)
	coat_grid.add_theme_constant_override("v_separation", 6)
	coat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var coat_btns := {}
	var refresh_coat_btns := func():
		for cid in coat_btns:
			var cb: Button = coat_btns[cid]
			var sel: bool = (str(cid) == _custom_coat)
			var st := UI.sb(Color(0.88, 0.96, 0.90) if sel else Color.WHITE, 12, UI.SAGE if sel else UI.CREAM2, 3 if sel else 1, 1, 4)
			cb.add_theme_stylebox_override("normal", st)
			cb.add_theme_stylebox_override("hover", st)
			cb.add_theme_stylebox_override("pressed", st)
	for i in Data.COATS.size():
		var c: Dictionary = Data.COATS[i]
		var cid: String = c.id
		var b := Button.new()
		b.custom_minimum_size = Vector2(54, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var ico: Texture2D = UI.tex("rats/" + str(c.img)) if str(c.img) != "" else UI.swatch_tex(Data.appearance_from_coat(cid))
		if ico:
			b.icon = ico
		b.tooltip_text = str(c.name)
		b.pressed.connect(func():
			_custom_coat = cid
			var allowed: Array = c.eyes
			if not _custom_eye in allowed:
				_custom_eye = allowed[0]
			_apply_live_preview()
			sync_ui.call()
			refresh_coat_btns.call()
			Sfx.play("click"))
		coat_btns[cid] = b
		coat_grid.add_child(b)
	right.add_child(coat_grid)
	refresh_coat_btns.call()

	# Описание выбранного окраса + Ушки / Шерсть / Глаза
	var summary_card := UI.card(Color(0.95, 0.91, 0.83, 0.90), 8)
	summary_card.add_child(desc_lbl)
	right.add_child(summary_card)

	var opts := UI.hb(6)
	var ear_btn := UI.btn("Ушки: " + ("Дамбо" if _custom_ears == "dumbo" else "Стандарт"), "", func():
		_custom_ears = "dumbo" if _custom_ears == "normal" else "normal"
		_apply_live_preview()
		sync_ui.call(), "secondary", 42)
	ear_btn.add_theme_font_size_override("font_size", 15)
	ear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rex_btn := UI.btn("Шерсть: " + ("Рекс" if _custom_rex else "Гладкая"), "", func():
		_custom_rex = not _custom_rex
		_apply_live_preview()
		sync_ui.call(), "secondary", 42)
	rex_btn.add_theme_font_size_override("font_size", 15)
	rex_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var eye_btn := UI.btn("Глаза: " + Data.EYES[_custom_eye].name, "", func():
		var allowed: Array = Data.coat(_custom_coat).eyes
		var idx := allowed.find(_custom_eye)
		_custom_eye = allowed[(idx + 1) % allowed.size()]
		_apply_live_preview()
		sync_ui.call(), "secondary", 42)
	eye_btn.add_theme_font_size_override("font_size", 15)
	eye_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refs["ear"] = ear_btn
	refs["rex"] = rex_btn
	refs["eye"] = eye_btn
	opts.add_child(ear_btn)
	opts.add_child(rex_btn)
	opts.add_child(eye_btn)
	right.add_child(opts)

	right.add_child(UI.btn(confirm_text, "", on_confirm, "accent", 54))
	sync_ui.call()

func _apply_live_preview() -> void:
	var app := Data.appearance_from_coat(_custom_coat, _custom_eye, _custom_ears, _custom_rex)
	if _preview_rat and is_instance_valid(_preview_rat):
		_preview_rat.build(app)
	if not bool(Game.state.intro_done):
		var rats := Game.live_rats()
		if not rats.is_empty():
			rats[0].app = app
			main.refresh_rat_model(int(rats[0].id))

func _reopen_or_toast(msg: String) -> void:
	toast(msg)

# =====================================================================
#  2. Карточка питомца
# =====================================================================
func open_card(r: Rat) -> void:
	var d: Dictionary = r.data
	var body := _open_modal("Карточка питомца: " + r.display_name(), Vector2(960, 636))

	# Компактная 2-колоночная карточка — ВСЕ кнопки и показатели видны сразу без обрезки!
	var cols := UI.hb(14)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(cols)

	# Левая колонка: портрет, имя, описание, любимая игрушка и основные действия
	var left := UI.vb(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)

	var hdr := UI.hb(10)
	hdr.add_child(UI.tex_rect(main.portraits.get_portrait(d.app, float(d.age)), 82))
	var info := UI.vb(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := UI.hb(6)
	var ne := LineEdit.new()
	ne.text = d.name
	ne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(ne)
	name_row.add_child(UI.btn("Сменить", "", func():
		var nn := ne.text.strip_edges()
		if nn != "":
			d.name = nn
			Game.set_flag("named")
			Game.save_game()
			toast("Новое имя: " + nn)
			open_card(r), "secondary", 40))
	info.add_child(name_row)

	var sex_s := "♂ Самец" if d.sex == "m" else "♀ Самка"
	info.add_child(UI.lbl("%s • %d нед. (%s)" % [sex_s, int(d.age), Game.stage_name(float(d.age))], 16, UI.BROWN, true, true))
	info.add_child(UI.lbl("Характер: %s" % Data.personality_name(d.personality, d.sex), 15))
	info.add_child(UI.lbl(Data.describe_appearance(d.app), 14))
	info.add_child(UI.lbl("Сейчас: " + r.state_text(), 14, UI.SAGE_D, true, true))
	hdr.add_child(info)
	left.add_child(hdr)

	var fav: String = str(d.get("fav_toy", ""))
	var fav_name: String = Data.ITEMS[fav].name if fav != "" and Data.ITEMS.has(fav) else "проявится через пару дней знакомства"
	left.add_child(UI.lbl("Любимая игрушка: " + fav_name, 15, UI.BROWN, true, true))

	# Шкалы состояния с отдельными уютными иконками
	var sc := UI.card(Color(1, 1, 1, 0.80), 8)
	var sv := UI.vb(4)
	sv.add_child(UI.stat_row("Сытость", float(d.satiety), UI.GOLD, "icons/stat_satiety"))
	sv.add_child(UI.stat_row("Здоровье", float(d.health), UI.SAGE, "icons/stat_health"))
	sv.add_child(UI.stat_row("Комфорт", float(d.comfort), Color(0.45, 0.62, 0.78), "icons/stat_comfort"))
	sv.add_child(UI.stat_row("Доверие", float(d.trust), UI.ACCENT, "icons/stat_trust"))
	sv.add_child(UI.stat_row("Бодрость", float(d.energy), Color(0.58, 0.72, 0.52), "icons/stat_energy"))
	sc.add_child(sv)
	left.add_child(sc)

	# Отдельная кнопка окна «Одежда и аксессуары» (без загромождения карточки!)
	var cur_acc: String = str(d.app.get("accessory", ""))
	var cur_acc_lbl := str(Data.ACCESSORIES[cur_acc].name) if cur_acc != "" and Data.ACCESSORIES.has(cur_acc) else "не надето"
	var ward_btn := UI.btn("Одежда и аксессуары (%s)" % cur_acc_lbl, "icons/wardrobe", func(): open_wardrobe(r), "secondary", 44)
	ward_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(ward_btn)

	var acts := UI.hb(8)
	var train_b := UI.btn("Обучить трюку", "icons/training_target", func(): open_training(r), "primary", 44)
	train_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(train_b)
	acts.add_child(UI.btn("Ветеринар", "icons/stat_health", func():
		toast(Game.vet_visit(d))
		open_card(r), "secondary", 44))
	if bool(Game.state.playpen):
		var to_a := "pen" if r.area() == "cage" else "cage"
		acts.add_child(UI.btn("В " + ("манеж" if to_a == "pen" else "клетку"), "", func():
			r.move_area(to_a)
			main.focus_area(to_a)
			_close_modal(), "accent", 44))
	left.add_child(acts)

	# Правая колонка: список трюков с быстрым запуском интерактивной тренировки!
	var right := UI.vb(6)
	right.custom_minimum_size = Vector2(360, 0)
	cols.add_child(right)

	var tc := UI.card(Color(1, 1, 1, 0.78), 10)
	var tv := UI.vb(5)
	tv.add_child(UI.lbl("Изученные трюки:", 18, UI.BROWN, false, true))
	for tid in Data.TRICKS:
		var prog := int(d.tricks.get(tid, 0.0))
		var tr_row := UI.hb(6)
		var tr_lbl := UI.lbl("%s — %d%%" % [Data.TRICKS[tid].name, prog], 15)
		tr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr_row.add_child(tr_lbl)
		var t_key: String = tid
		if prog >= 100:
			tr_row.add_child(UI.btn("Команда!", "", func():
				_close_modal()
				r.perform(Data.TRICKS[t_key].anim, 2.8)
				toast("%s выполняет «%s»!" % [r.display_name(), Data.TRICKS[t_key].name]), "primary", 34))
		else:
			tr_row.add_child(UI.btn("Учить", "", func():
				TrickTraining.open_trick(self, r, t_key), "secondary", 34))
		tv.add_child(tr_row)
	tc.add_child(tv)
	right.add_child(tc)

	# Дневник крыски — тёплая лента реальных событий и достижений питомца!
	var diary_arr: Array = d.get("diary", [])
	if not diary_arr.is_empty():
		var dc := UI.card(Color(1, 1, 1, 0.76), 8)
		var dv := UI.vb(3)
		dv.add_child(UI.lbl("Дневник крыски 📖:", 16, UI.SAGE_D, false, true))
		var from_i := maxi(0, diary_arr.size() - 4)
		for di in range(diary_arr.size() - 1, from_i - 1, -1):
			dv.add_child(UI.lbl("• " + str(diary_arr[di]), 14))
		dc.add_child(dv)
		right.add_child(dc)

	if bool(Game.setting("breeding")) or str(d.get("born_note", "")) != "":
		var pc := UI.card(Color(1, 1, 1, 0.72), 8)
		var pv := UI.vb(2)
		pv.add_child(UI.lbl("Родословная", 16, UI.BROWN, false, true))
		pv.add_child(UI.lbl(str(d.get("born_note", "Первое поколение домашней стаи.")), 14))
		pc.add_child(pv)
		right.add_child(pc)

## Отдельное окно «Одежда и аксессуары» для удобного выбора и примерки нарядов питомца!
func open_wardrobe(r: Rat) -> void:
	if r == null or not is_instance_valid(r):
		return
	var d: Dictionary = r.data
	var body := _open_modal("Одежда и аксессуары: " + r.display_name(), Vector2(820, 560))
	var top_c := UI.card(Color(0.95, 0.93, 0.87, 0.92), 10)
	var th := UI.hb(12)
	th.add_child(UI.tex_rect(main.portraits.get_portrait(d.app, float(d.age)), 76))
	var tv := UI.vb(4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cur_a := str(d.app.get("accessory", ""))
	var cur_name := str(Data.ACCESSORIES[cur_a].name) if cur_a != "" and Data.ACCESSORIES.has(cur_a) else "без наряда"
	tv.add_child(UI.lbl("Сейчас на %s: %s" % [r.display_name(), cur_name], 19, UI.BROWN, true, true))
	tv.add_child(UI.lbl("Выбери наряд из гардероба или приобрети новый прямо здесь!", 16, UI.SAGE_D, true, false))
	th.add_child(tv)
	if cur_a != "":
		th.add_child(UI.btn("Снять всё", "", func():
			Game.equip_accessory(d, "")
			main.refresh_rat_model(int(d.id))
			open_wardrobe(r), "secondary", 46))
	top_c.add_child(th)
	body.add_child(top_c)

	var owned_a: Array = Game.state.get("owned_accessories", [])
	for aid in ["bow", "sprout", "bandana", "party_hat", "crown"]:
		var ad: Dictionary = Data.ACCESSORIES[aid]
		var akey: String = aid
		var owned := akey in owned_a
		var active := (cur_a == akey)
		var bt := "Снять" if active else ("Надеть" if owned else "Купить")
		_shop_swatch_row(body, str(ad.name), str(ad.desc), ad.col, ad.col.lightened(0.25), 0 if owned else int(ad.price), bt, active, func():
			if not owned:
				if not Game.buy_accessory(akey):
					return
				toast("Куплено: %s!" % str(ad.name))
			Game.equip_accessory(d, "" if active else akey)
			main.refresh_rat_model(int(d.id))
			toast("%s: %s" % [r.display_name(), "наряд снят" if active else ("надет «%s»!" % str(ad.name))])
			open_wardrobe(r))

	var foot := UI.hb(10)
	foot.add_child(UI.btn("← К карточке питомца", "icons/pet_one", func(): open_card(r), "secondary", 48))
	body.add_child(foot)

# =====================================================================
#  3. Список питомцев
# =====================================================================
func open_pets_list() -> void:
	var body := _open_modal("Мои крыски (%d/%d)" % [Game.live_rats().size(), Game.max_pets()], Vector2(740, 500))
	for r in main.rat_nodes():
		var c := UI.card()
		var hb := UI.hb(12)
		hb.add_child(UI.tex_rect(main.portraits.get_portrait(r.data.app, float(r.data.age)), 82))
		var vb := UI.vb(4)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(UI.lbl("%s (%s)" % [r.display_name(), Data.personality_name(r.data.personality, r.data.sex)], 22, UI.BROWN, true, true))
		vb.add_child(UI.lbl("%s • Доверие %d%% • Сытость %d%%" % [r.state_text(), int(r.data.trust), int(r.data.satiety)], 18))
		hb.add_child(vb)
		var rat_ref: Rat = r
		hb.add_child(UI.btn("Найти", "", func():
			main.select_rat(rat_ref)
			main.follow_selected(false)
			_close_modal(), "secondary", 48))
		hb.add_child(UI.btn("Карточка", "", func(): open_card(rat_ref), "primary", 48))
		c.add_child(hb)
		body.add_child(c)
	if Game.live_rats().size() < Game.max_pets():
		body.add_child(UI.btn("+ Завести ещё одну крыску (%d монет)" % Data.ADOPT_PRICE, "icons/pets", func(): open_shop("adopt"), "accent", 58))

# =====================================================================
#  4. Магазин (все 9 разделов + Центр знакомства)
# =====================================================================
func open_shop(tab := "food") -> void:
	if tutorial:
		tutorial.notify_action("open_shop")
	Sfx.play_voice_once("tut_shop")
	var sz := Vector2(1180, 672) if tab == "adopt" else Vector2(960, 620)
	var body := _open_modal("Магазин • %d монет" % int(Game.state.coins), sz)
	body.add_child(UI.lbl("Корм, аксессуары для клетки, расширение клетки и одежда.", 16, UI.BROWN.lightened(0.12), true, false))
	var tabs_sb := UI.scroll_box(true)
	tabs_sb.wrap.custom_minimum_size = Vector2(0, 60)
	var th := UI.hb(6)
	for t in Data.SHOP_TABS:
		var tid: String = t[0]
		th.add_child(UI.btn(t[1], "", func(): open_shop(tid), "primary" if tab == tid else "secondary", 48))
	tabs_sb.scroll.add_child(th)
	body.add_child(tabs_sb.wrap)

	if tab == "food":
		for fid in Data.FOODS:
			var f: Dictionary = Data.FOODS[fid]
			var key: String = fid
			var have := int(Game.state.food.get(key, 0))
			_shop_row(body, f.name, "%s (Есть: %d)" % [f.desc, have], f.icon, int(f.price), "Купить ×%d" % int(f.pack), func():
				if Game.buy_food(key):
					open_shop("food"))
	elif tab == "accessories":
		var target_r: Rat = main.selected if (main.selected and is_instance_valid(main.selected)) else (main.rat_nodes()[0] if not main.rat_nodes().is_empty() else null)
		var rname_s := target_r.display_name() if target_r else "крыски"
		body.add_child(UI.lbl("Одежда и аксессуары для %s:" % rname_s, 19, UI.SAGE_D, true, true))
		var owned_a: Array = Game.state.get("owned_accessories", [])
		var cur_a := str(target_r.data.app.get("accessory", "")) if target_r else ""
		for aid in ["bow", "sprout", "bandana", "party_hat", "crown"]:
			var ad: Dictionary = Data.ACCESSORIES[aid]
			var akey: String = aid
			var owned := akey in owned_a
			var active := (cur_a == akey)
			var bt := "Снять" if active else ("Надеть" if owned else "Купить")
			_shop_swatch_row(body, str(ad.name), str(ad.desc), ad.col, ad.col.lightened(0.25), 0 if owned else int(ad.price), bt, active, func():
				if not owned:
					if not Game.buy_accessory(akey):
						return
					toast("Куплен наряд: %s!" % str(ad.name))
				if target_r and is_instance_valid(target_r):
					Game.equip_accessory(target_r.data, "" if active else akey)
					main.refresh_rat_model(int(target_r.data.id))
					toast("%s: %s" % [target_r.display_name(), "наряд снят" if active else ("надет «%s»!" % str(ad.name))])
				open_shop("accessories"))
	elif tab == "themes":
		for th_id in Data.THEMES:
			var th_d: Dictionary = Data.THEMES[th_id]
			var key: String = th_id
			var owned: bool = key in Game.state.owned_themes
			var active: bool = Game.state.theme == key
			var btn_t := "Активна ✓" if active else ("Выбрать" if owned else "Купить")
			_shop_row(body, th_d.name, "Меняет атмосферу и освещение комнаты.", "icons/shop", 0 if owned else int(th_d.price), btn_t, func():
				if not active and Game.buy_theme(key):
					open_shop("themes"))
	elif tab == "adopt":
		body.add_child(UI.lbl("Завести нового друга в стаю (%d монет). Выбери внешность и имя:" % Data.ADOPT_PRICE, 20, UI.BROWN, true, true))
		_build_customizer_controls(body, func():
			if Game.live_rats().size() >= Game.max_pets():
				toast("В клетке уже максимум питомцев!")
				return
			if Game.spend(Data.ADOPT_PRICE):
				var rname := _custom_name.strip_edges() if _custom_name.strip_edges() != "" else "Жорж"
				var nr := Game.make_rat(_custom_coat, _custom_sex, rname, "", 6.0, _custom_eye, _custom_ears, _custom_rex)
				Game.add_rat(nr)
				Game.save_game()
				_close_modal()
				if Game.live_rats().size() >= 2:
					Sfx.play_voice_first_or_comment("adopt_new_pet", 5.0, true)
				toast("Добро пожаловать, %s!" % rname, "rat"), "Завести за %d монет" % Data.ADOPT_PRICE)
	else:
		# Вкладка «Клетка и пол»: 5 видов подстилки, развитие/улучшения клетки, цвета каркаса и полки!
		if tab == "cages":
			body.add_child(UI.lbl("Подстилка (пол клетки) — выбери один из 5 видов:", 20, UI.SAGE_D, true, true))
			var cur_bed := str(Game.state.cage.get("bedding", "paper"))
			var owned_b: Array = Game.state.cage.get("owned_beddings", ["paper"])
			for bid in ["paper", "corn", "wood", "fleece", "meadow"]:
				var bd: Dictionary = Data.BEDDING_TYPES[bid]
				var key: String = bid
				var owned := key in owned_b
				var active := cur_bed == key
				var bt := "Выбрано ✓" if active else ("Постелить" if owned else "Купить")
				_shop_swatch_row(body, bd.name, bd.desc, bd.col, bd.col2, 0 if owned else int(bd.price), bt, active, func():
					if not active and Game.buy_bedding(key):
						toast("Подстилка в клетке изменена: %s!" % bd.name)
						open_shop("cages"))

			body.add_child(UI.lbl("Расширение и улучшения клетки:", 20, UI.SAGE_D, true, true))
			for uid in ["cage_xl", "cage_royal", "auto_feeder", "eco_bottle", "cozy_lights", "deep_tray", "playpen"]:
				var u: Dictionary = Data.UPGRADES[uid]
				var key: String = uid
				var done := Game.has_cage_upgrade(key)
				var req := str(u.get("req", ""))
				var locked := req != "" and not Game.has_cage_upgrade(req)
				var bt := "Открыто ✓" if done else ("Нужен Ур. 2" if locked else "Улучшить")
				_shop_row(body, u.name, u.desc, u.icon, 0 if (done or locked) else int(u.price), bt, func():
					if not done and not locked and Game.buy_upgrade(key):
						toast("Улучшение установлено: %s!" % u.name)
						open_shop("cages"))

			body.add_child(UI.lbl("Цвет каркаса клетки:", 20, UI.SAGE_D, true, true))
			var cur_fr := str(Game.state.cage.get("frame", "graphite"))
			var owned_f: Array = Game.state.cage.get("owned_frames", ["graphite"])
			for fid in ["graphite", "white", "brass"]:
				var fd: Dictionary = Data.FRAME_STYLES[fid]
				var key: String = fid
				var owned := key in owned_f
				var active := cur_fr == key
				var bt := "Выбрано ✓" if active else ("Применить" if owned else "Купить")
				_shop_swatch_row(body, fd.name, fd.desc, fd.col, fd.col.lightened(0.22), 0 if owned else int(fd.price), bt, active, func():
					if not active and Game.buy_frame(key):
						toast("Каркас клетки обновлён: %s!" % fd.name)
						open_shop("cages"))

			body.add_child(UI.lbl("Дополнительные полки:", 20, UI.SAGE_D, true, true))
		for iid in Data.ITEMS:
			var it: Dictionary = Data.ITEMS[iid]
			if it.cat != tab:
				continue
			var key: String = iid
			var have := int(Game.state.inventory.get(key, 0))
			_shop_row(body, it.name, "%s (В инвентаре: %d)" % [it.desc, have], it.icon, int(it.price), "Купить", func():
				if Game.buy_item(key):
					toast("Куплено: %s! Установи через кнопку «Обустроить»." % it.name)
					open_shop(tab))

func _shop_swatch_row(body: VBoxContainer, title: String, desc: String, c1: Color, c2: Color, price: int, btn_text: String, active: bool, cb: Callable) -> void:
	var c := UI.card(Color(0.94, 0.98, 0.94, 0.94) if active else Color(1, 1, 1, 0.78), 12)
	var hb := UI.hb(12)
	var sw := PanelContainer.new()
	sw.custom_minimum_size = Vector2(58, 58)
	sw.add_theme_stylebox_override("panel", UI.sb(c1, 14, c2, 5, 1, 0))
	hb.add_child(sw)
	var vb := UI.vb(3)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(UI.lbl(title, 20, UI.BROWN, true, true))
	vb.add_child(UI.lbl(desc, 16))
	hb.add_child(vb)
	var label := ("%d • %s" % [price, btn_text]) if price > 0 else btn_text
	hb.add_child(UI.btn(label, "icons/coin" if price > 0 else "", cb, "secondary" if active else "primary", 48))
	c.add_child(hb)
	body.add_child(c)

## Окно состояния клетки (открывается по кнопке с иконкой клетки слева сверху!)
func open_cage_status() -> void:
	if tutorial:
		tutorial.notify_action("open_cage")
	Sfx.play_voice_once("tut_cage")
	var body := _open_modal("Состояние клетки", Vector2(780, 560))
	var b: Dictionary = Game.state.cage.bowl
	var w: Dictionary = Game.state.cage.water
	var clean_v := int(clampf(Game.clean_avg(), 0.0, 100.0))
	var icare := bool(Game.setting("interactive_care"))

	# 1. Миска
	var c_food := UI.card(Color(1, 1, 1, 0.85), 12)
	var rf := UI.hb(12)
	rf.add_child(UI.icon("icons/pellet_food", 52))
	var vf := UI.vb(4)
	vf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var extras := []
	if int(b.get("veg", 0)) > 0: extras.append("овощи")
	if int(b.get("seeds", 0)) > 0: extras.append("семечки")
	if int(b.get("fruit", 0)) > 0: extras.append("фрукты")
	var ex_s := (" • + " + ", ".join(extras)) if not extras.is_empty() else ""
	vf.add_child(UI.lbl("Миска с кормом: %d%%%s" % [int(b.pellets), ex_s], 19, UI.BROWN, true, true))
	var bf := UI.bar(float(b.pellets), UI.SAGE if float(b.pellets) >= 35 else UI.ACCENT, 14, 240)
	bf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vf.add_child(bf)
	rf.add_child(vf)
	rf.add_child(UI.btn("Покормить", "", func(): CareActivities.open_feed(self), "primary", 48))
	c_food.add_child(rf)
	body.add_child(c_food)

	# 2. Поилка
	var c_wat := UI.card(Color(1, 1, 1, 0.85), 12)
	var rw := UI.hb(12)
	rw.add_child(UI.icon("icons/water_pitcher", 52))
	var vw := UI.vb(4)
	vw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vw.add_child(UI.lbl("Вода в поилке: %d%% (свежесть %d%%)" % [int(w.level), int(w.fresh)], 19, UI.BROWN, true, true))
	var bw := UI.bar(float(w.level), Color(0.32, 0.62, 0.82) if float(w.level) >= 35 else UI.ACCENT, 14, 240)
	bw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vw.add_child(bw)
	rw.add_child(vw)
	rw.add_child(UI.btn("Долить воды", "", func():
		if icare:
			CareActivities.open_water(self)
		else:
			toast(Game.finish_water_pour(false))
			open_cage_status(), "primary", 48))
	c_wat.add_child(rw)
	body.add_child(c_wat)

	# 3. Чистота
	var c_cl := UI.card(Color(1, 1, 1, 0.85), 12)
	var rc := UI.hb(12)
	rc.add_child(UI.icon("icons/sponge", 52))
	var vc := UI.vb(4)
	vc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vc.add_child(UI.lbl("Чистота клетки: %d%% (поддон %d%% • лоток %d%%)" % [clean_v, int(Game.clean_value("litter")), int(Game.clean_value("tray"))], 19, UI.BROWN, true, true))
	var bc := UI.bar(float(clean_v), UI.SAGE if clean_v >= 50 else UI.ACCENT, 14, 240)
	bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vc.add_child(bc)
	rc.add_child(vc)
	rc.add_child(UI.btn("Уборка", "", func(): open_care(), "primary", 48))
	c_cl.add_child(rc)
	body.add_child(c_cl)

	# 4. Текущий пол (подстилка), уровень и улучшения клетки
	var bed_d: Dictionary = Data.BEDDING_TYPES.get(str(Game.state.cage.get("bedding", "paper")), Data.BEDDING_TYPES.paper)
	var fr_d: Dictionary = Data.FRAME_STYLES.get(str(Game.state.cage.get("frame", "graphite")), Data.FRAME_STYLES.graphite)
	var lv := int(Game.state.cage.level)
	var lv_name := "Ур. 3 • Трёхэтажный особняк" if lv >= 3 else ("Ур. 2 • Двухэтажная клетка" if lv >= 2 else "Ур. 1 • Одноэтажная клетка")
	var active_mods := []
	for mid in ["auto_feeder", "eco_bottle", "cozy_lights", "deep_tray"]:
		if Game.has_cage_upgrade(mid):
			active_mods.append(Data.UPGRADES[mid].name)
	var mod_s := ("Улучшения: " + ", ".join(active_mods)) if not active_mods.is_empty() else "Улучшения: пока базовые — загляни в магазин!"

	var info_c := UI.card(Color(0.95, 0.93, 0.86, 0.92), 12)
	var ivb := UI.vb(6)
	ivb.add_child(UI.lbl("%s (питомцев: %d / %d)" % [lv_name, Game.live_rats().size(), Game.max_pets()], 19, UI.BROWN, true, true))
	ivb.add_child(UI.lbl("Подстилка (пол): %s • Каркас: %s" % [bed_d.name, fr_d.name], 17, UI.SAGE_D, true, true))
	ivb.add_child(UI.lbl(mod_s, 16, UI.BROWN.lightened(0.15)))
	var go_shop := UI.btn("Сменить пол и улучшить клетку в магазине →", "icons/shop", func(): open_shop("cages"), "accent", 52)
	go_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ivb.add_child(go_shop)
	info_c.add_child(ivb)
	body.add_child(info_c)

func _shop_row(body: VBoxContainer, title: String, desc: String, icon_p: String, price: int, btn_text: String, cb: Callable) -> void:
	var c := UI.card()
	var hb := UI.hb(12)
	if icon_p != "":
		hb.add_child(UI.icon(icon_p, 64))
	var vb := UI.vb(3)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(UI.lbl(title, 21, UI.BROWN, true, true))
	vb.add_child(UI.lbl(desc, 17))
	hb.add_child(vb)
	var label := ("%d • %s" % [price, btn_text]) if price > 0 else btn_text
	hb.add_child(UI.btn(label, "icons/coin" if price > 0 else "", cb, "primary", 52))
	c.add_child(hb)
	body.add_child(c)

# =====================================================================
#  5. Интерактивный уход: кормление из инвентаря, долив поилки и уборка
# =====================================================================
func open_care() -> void:
	if tutorial:
		tutorial.notify_action("open_care")
	Sfx.play_voice_once("tut_care")
	var body := _open_modal("Уход за клеткой и питомцами", Vector2(820, 580))
	var b: Dictionary = Game.state.cage.bowl
	var w: Dictionary = Game.state.cage.water
	var bed_have := int(Game.state.food.get("bedding", 0))
	var icare := bool(Game.setting("interactive_care"))

	# Быстрый переключатель прямо в окне ухода: мини-игры совочком/наливом ИЛИ быстрые кнопки в 1 клик!
	var mode_card := UI.card(Color(0.95, 0.92, 0.85, 0.92), 10)
	var mode_row := UI.hb(12)
	var mode_lbl := UI.lbl(
		"Режим ухода: Интерактивный (совочек, губка, налив воды)" if icare
		else "Режим ухода: Быстрые кнопки (наполнение и уборка в 1 нажатие)",
		17, UI.BROWN, true, true)
	mode_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_child(mode_lbl)
	mode_row.add_child(UI.btn("Вкл. быстрые кнопки" if icare else "Вкл. мини-игры ухода", "", func():
		Game.set_setting("interactive_care", not icare)
		open_care(), "secondary", 42))
	mode_card.add_child(mode_row)
	body.add_child(mode_card)

	var row1 := UI.hb(12)
	var feed_btn := UI.btn("Покормить из инвентаря (миска %d%%)" % int(b.pellets), "icons/pellet_food", func():
		CareActivities.open_feed(self), "primary", 60)
	feed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var water_btn := UI.btn(
		("Налить воды в поилку (%d%%)" % int(w.level)) if icare else ("Наполнить поилку сразу (%d%%)" % int(w.level)),
		"icons/water_pitcher", func():
			if icare:
				CareActivities.open_water(self)
			else:
				toast(Game.finish_water_pour(false))
				open_care(), "primary", 60)
	water_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(feed_btn)
	row1.add_child(water_btn)
	body.add_child(row1)

	body.add_child(UI.lbl("Уборка (общая чистота: %d%% • Свежий наполнитель в запасе: %d пач.):" % [int(clampf(Game.clean_avg(), 0.0, 100.0)), bed_have], 19, UI.BROWN, true, true))
	for area_k in ["litter", "tray", "bowls", "shelves", "hammock", "leftovers"]:
		var ak: String = area_k
		var val := int(clampf(Game.clean_value(ak), 0.0, 100.0))
		var use_bed := ak in ["litter", "tray"]
		var card := UI.card(Color(1, 1, 1, 0.80), 10)
		var cr := UI.hb(12)
		var vb := UI.vb(4)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hint_s := (" (совочком убрать + насыпать свежий)" if icare else " (1 клик, -1 пачка наполнителя)") if use_bed else (" (почистить губкой)" if icare else " (1 клик)")
		vb.add_child(UI.lbl("%s — %d%%%s" % [Game.CLEAN_AREAS[ak], val, hint_s], 18, UI.BROWN, true, true))
		var bar := UI.bar(float(val), UI.SAGE, 14, 240)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(bar)
		cr.add_child(vb)
		var btn_label := ("Совочком" if use_bed else "Губкой") if icare else ("Наполнить" if use_bed else "Освежить")
		cr.add_child(UI.btn(btn_label, "icons/sponge", func():
			if icare:
				CareActivities.open_clean(self, ak)
			else:
				var res := Game.finish_interactive_clean(ak, use_bed)
				toast(str(res.msg))
				if bool(res.get("need_shop", false)):
					open_shop("food")
				else:
					open_care(), "accent" if val < 75 else "secondary", 48))
		card.add_child(cr)
		body.add_child(card)

# =====================================================================
#  6. Дрессировка трюков (с 3D-реквизитом)
# =====================================================================
func open_training(r: Rat) -> void:
	Sfx.play_voice_once("tut_tricks")
	main.begin_session(r)
	var body := _open_modal("Интерактивные тренировки: " + r.display_name(), Vector2(820, 560), false)
	body.add_child(UI.lbl("Выбери трюк — каждая тренировка интерактивна! Угощений в запасе: %d шт." % int(Game.state.food.get("treat", 0)), 18, UI.SAGE_D, true, true))

	for tid in Data.TRICKS:
		var tinfo: Dictionary = Data.TRICKS[tid]
		var tkey: String = tid
		var prog := int(r.data.tricks.get(tkey, 0.0))
		var c := UI.card(Color(1, 1, 1, 0.82), 10)
		var hb := UI.hb(10)
		var vb := UI.vb(2)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(UI.lbl("%s (%d%%)" % [tinfo.name, prog], 19, UI.BROWN, true, true))
		vb.add_child(UI.lbl(tinfo.desc, 16))
		hb.add_child(vb)
		hb.add_child(UI.btn("Показать" if prog >= 100 else "Тренировать →", "icons/training_target", func():
			if prog < 100:
				TrickTraining.open_trick(self, r, tkey)
			else:
				main.session_prop(tinfo.anim, r)
				r.perform(tinfo.anim, 2.6)
				toast("%s блестяще выполняет «%s»!" % [r.display_name(), tinfo.name]), "primary", 48))
		c.add_child(hb)
		body.add_child(c)

	body.add_child(UI.btn("Завершить занятие", "", func():
		main.end_session(r)
		_close_modal(), "secondary", 50))

# =====================================================================
#  7. Ежедневные задания (обновляются каждый день!), основные задания и достижения
# =====================================================================
func open_quests() -> void:
	Game.ensure_daily_quests()
	var body := _open_modal("Задания и достижения", Vector2(840, 600))

	var daily: Dictionary = Game.state.daily
	var d_hdr := UI.hb(10)
	var d_title := UI.lbl("Ежедневные задания (%s)" % str(daily.get("date", "")), 22, UI.SAGE_D, false, true)
	d_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_hdr.add_child(d_title)
	d_hdr.add_child(UI.lbl("Серия: %d дн. 🔥" % int(daily.get("streak", 1)), 20, UI.ACCENT, false, true))
	body.add_child(d_hdr)

	var dqs: Array = daily.get("quests", [])
	for i in dqs.size():
		var q: Dictionary = dqs[i]
		var idx: int = i
		var prog := int(q.progress)
		var need := int(q.need)
		var ready := prog >= need
		var claimed := bool(q.claimed)
		var bg := Color(0.88, 0.96, 0.90, 0.92) if claimed else (Color(0.99, 0.95, 0.82, 0.95) if ready else Color(1, 1, 1, 0.82))
		var card := UI.card(bg, 12)
		var hb := UI.hb(12)
		var vb := UI.vb(4)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(UI.lbl("%s (%d/%d)" % [str(q.name), prog, need], 19, UI.BROWN, true, true))
		var pb := UI.bar(float(prog) / maxf(1.0, float(need)) * 100.0, UI.SAGE, 14, 240)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(pb)
		hb.add_child(vb)
		if claimed:
			hb.add_child(UI.lbl("✓ Получено", 18, UI.SAGE_D, false, true))
		elif ready:
			hb.add_child(UI.btn("Забрать +%d" % int(q.reward), "icons/coin", func():
				if Game.claim_daily(idx):
					toast("Получена ежедневная награда +%d монет!" % int(q.reward))
					open_quests(), "accent", 48))
		else:
			hb.add_child(UI.lbl("+%d" % int(q.reward), 19, UI.SAGE_D, false, true))
		card.add_child(hb)
		body.add_child(card)

	# Бонус дня за все 3 ежедневных задания!
	var bonus_ready := Game.all_daily_done()
	var bonus_claimed := bool(daily.get("claimed_bonus", false))
	var b_card := UI.card(Color(0.98, 0.93, 0.78, 0.95) if bonus_ready and not bonus_claimed else Color(0.95, 0.92, 0.86, 0.85), 12)
	var b_row := UI.hb(12)
	var b_lbl := UI.lbl("🎁 Бонус дня за выполнение всех 3 заданий: +%d монет" % Data.DAILY_BONUS, 19, UI.BROWN, true, true)
	b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_row.add_child(b_lbl)
	if bonus_claimed:
		b_row.add_child(UI.lbl("✓ Забрано", 18, UI.SAGE_D, false, true))
	elif bonus_ready:
		b_row.add_child(UI.btn("Забрать +%d!" % Data.DAILY_BONUS, "icons/coin", func():
			if Game.claim_daily_bonus():
				toast("🎁 Бонус дня получен: +%d монет!" % Data.DAILY_BONUS)
				open_quests(), "accent", 50))
	else:
		b_row.add_child(UI.lbl("Обновляется каждый день", 16, UI.BROWN.lightened(0.25), false, false))
	b_card.add_child(b_row)
	body.add_child(b_card)

	body.add_child(UI.lbl("Основные задания:", 22, UI.BROWN, false, true))
	var q_icons := {
		"t_water": "icons/water_pitcher", "t_bowl": "icons/stat_satiety", "t_hide": "icons/stat_comfort",
		"t_hand": "icons/stat_trust", "q_meet": "icons/stat_trust", "q_hammock": "icons/stat_comfort",
		"q_cozy3": "icons/stat_comfort", "q_come": "icons/call_paw", "q_forage": "icons/pellet_food",
		"q_photo_sleep": "icons/photo_album", "q_tunnels": "icons/stat_energy", "q_pen": "habitats/playpen",
		"q_favs": "icons/quests", "q_clean": "icons/sponge", "q_maze": "icons/training_target",
	}
	for q in Data.QUESTS:
		var done := bool(Game.state.quests.get(q.id, false))
		var c := UI.card(Color(0.90, 0.96, 0.91, 0.85) if done else Color(1, 1, 1, 0.76))
		var hb := UI.hb(12)
		hb.add_child(UI.icon(str(q_icons.get(q.id, "icons/quests")), 38))
		var l := UI.lbl(("%s %s" % ["✓" if done else "", q.name]).strip_edges(), 19, UI.BROWN, true, done)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(l)
		hb.add_child(UI.lbl("+%d" % int(q.reward), 19, UI.SAGE_D, false, true))
		c.add_child(hb)
		body.add_child(c)

	body.add_child(UI.lbl("Достижения:", 22, UI.BROWN, false, true))
	var ach_icons := {
		"pets": "icons/stat_trust", "photos": "icons/photo_album", "tricks": "icons/training_target",
		"cleans": "icons/sponge", "days": "icons/stat_energy", "best_bond": "icons/call_paw",
		"max_trust": "icons/ach_trophy", "games": "icons/quests",
	}
	for a in Data.ACHIEVEMENTS:
		var done := bool(Game.state.ach.get(a.id, false))
		var cur := int(Game.state.counters.get(a.counter, 0))
		var c := UI.card(Color(0.99, 0.95, 0.84, 0.92) if done else Color(1, 1, 1, 0.78))
		var hb := UI.hb(12)
		hb.add_child(UI.icon(str(ach_icons.get(a.counter, "icons/ach_trophy")), 44))
		var vb := UI.vb(2)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(UI.lbl(("%s %s" % ["★" if done else "", a.name]).strip_edges(), 20, UI.BROWN, true, true))
		vb.add_child(UI.lbl("%s (%d/%d)" % [a.desc, mini(cur, int(a.need)), int(a.need)], 17))
		hb.add_child(vb)
		hb.add_child(UI.lbl("+%d" % int(a.reward), 19, UI.ACCENT, false, true))
		c.add_child(hb)
		body.add_child(c)

# =====================================================================
#  8. Фотоальбом и воспоминания
# =====================================================================
func open_album() -> void:
	var body := _open_modal("Фотоальбом (%d)" % Game.state.album.size(), Vector2(800, 540))
	body.add_child(UI.btn("Открыть фоторежим", "icons/camera", func():
		_close_modal()
		enter_photo_mode(true), "primary", 54))
	if Game.state.album.is_empty():
		body.add_child(UI.lbl("Пока здесь пусто — сделай первый уютный снимок своих крысок!", 20))
		return
	var rev: Array = Game.state.album.duplicate()
	rev.reverse()
	for entry in rev:
		var c := UI.card()
		var vb := UI.vb(6)
		if entry.get("type", "") == "photo" and FileAccess.file_exists(str(entry.get("path", ""))):
			var img := Image.load_from_file(str(entry.path))
			if img:
				var tr := TextureRect.new()
				tr.texture = ImageTexture.create_from_image(img)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.custom_minimum_size = Vector2(0, 240)
				vb.add_child(tr)
		vb.add_child(UI.lbl(str(entry.get("text", "Снимок")), 19, UI.BROWN, true, true))
		c.add_child(vb)
		body.add_child(c)

# =====================================================================
#  9. Настройки жизненного цикла (4 переключателя + срок жизни!), звук, табличка
# =====================================================================
func open_settings() -> void:
	var body := _open_modal("Настройки", Vector2(800, 580))

	body.add_child(UI.lbl("Жизненный цикл и размножение:", 22, UI.SAGE_D, false, true))
	_toggle_row(body, "Разведение (выкл. по умолчанию)", "Разнополые взрослые крысы с высоким комфортом могут заводить крысят с наследованием окрасов.", "breeding")
	_toggle_row(body, "Старение", "Плавное взросление: крысёнок → подросток → взрослая → пожилая.", "aging")
	_toggle_row(body, "Естественная смерть", "Выключено по умолчанию в комфортном режиме. При отключении пожилые крысы живут вечно.", "death")

	# Выбор продолжительности жизни при включённой естественной смерти!
	if bool(Game.setting("death")):
		var lc := UI.card(Color(0.97, 0.93, 0.85, 0.95))
		var lv := UI.vb(8)
		lv.add_child(UI.lbl("Сколько живут крыски в игре:", 20, UI.BROWN, false, true))
		var lg := GridContainer.new()
		lg.columns = 3
		lg.add_theme_constant_override("h_separation", 8)
		lg.add_theme_constant_override("v_separation", 8)
		var cur_h := float(Game.setting("lifespan_hours") if Game.setting("lifespan_hours") != null else 720.0)
		for opt in [[1.0, "1 час"], [3.0, "3 часа"], [48.0, "2 дня"], [168.0, "1 неделя"], [720.0, "1 месяц"], [2160.0, "3 месяца"]]:
			var hrs: float = opt[0]
			var lbl_s: String = opt[1]
			var active := absf(cur_h - hrs) < 0.5
			lg.add_child(UI.btn(lbl_s, "", func():
				Game.set_setting("lifespan_hours", hrs)
				open_settings(), "primary" if active else "secondary", 46))
		lv.add_child(lg)
		lc.add_child(lv)
		body.add_child(lc)

	_toggle_row(body, "Комфортный режим", "Мягкий режим без стресса: показатели снижаются медленно, питомцы не болеют, смерть отключена.", "comfort")

	body.add_child(UI.lbl("Звук, графика и удобство:", 22, UI.SAGE_D, false, true))

	# Смена дня и ночи (по умолчанию синхронизирована с реальными часами устройства!)
	var dc_card := UI.card()
	var dc_vb := UI.vb(8)
	dc_vb.add_child(UI.lbl("Смена дня и ночи (сейчас: %s)" % Game.day_phase_name(), 20, UI.BROWN, true, true))
	dc_vb.add_child(UI.lbl("Освещение, небо за окном, настольная лампа и гирлянда меняются по времени суток.", 16))
	var dc_row := HFlowContainer.new()
	dc_row.add_theme_constant_override("h_separation", 8)
	dc_row.add_theme_constant_override("v_separation", 8)
	var cur_dc := str(Game.setting("day_cycle") if Game.setting("day_cycle") != null else "realtime")
	for opt in [["realtime", "Как в жизни (часы)"], ["morning", "Утро"], ["day", "День"], ["evening", "Вечер"], ["night", "Ночь"]]:
		var oid: String = opt[0]
		var olbl: String = opt[1]
		dc_row.add_child(UI.btn(olbl, "", func():
			Game.set_setting("day_cycle", oid)
			open_settings(), "primary" if cur_dc == oid else "secondary", 42))
	dc_vb.add_child(dc_row)
	dc_card.add_child(dc_vb)
	body.add_child(dc_card)

	_toggle_row(body, "Интерактивный уход (совочек и налив воды)", "Когда включено — убираешь наполнитель совочком и наливаешь воду вручную. Если выключить — можно наполнять и убирать простым нажатием кнопки.", "interactive_care")
	_toggle_row(body, "Голосовые комментарии в игре", "Озвучивание мини-игр, поглаживания, угощений, гостей и новых питомцев. Обучающие фразы при первом знакомстве звучат всегда один раз.", "voice_comments")
	_toggle_row(body, "60 FPS (плавная картинка)", "Повышенная плавность анимаций на Android.", "fps60")
	_toggle_row(body, "Вибрация при поглаживании", "Мягкий тактильный отклик на смартфоне.", "vibration")
	_toggle_row(body, "Стартовые подсказки", "Показывать мягкую строку-подсказку наверху.", "hints")

	var snd_row := UI.hb(10)
	var mus_on := float(Game.setting("music")) > 0.05
	var sfx_on := float(Game.setting("sfx")) > 0.05
	var vox_on := float(Game.setting("voice") if Game.setting("voice") != null else 0.9) > 0.05
	snd_row.add_child(UI.btn("Музыка: " + ("Вкл" if mus_on else "Выкл"), "", func():
		Game.set_setting("music", 0.0 if mus_on else 0.6)
		open_settings(), "primary" if mus_on else "secondary", 50))
	snd_row.add_child(UI.btn("Звуки: " + ("Вкл" if sfx_on else "Выкл"), "", func():
		Game.set_setting("sfx", 0.0 if sfx_on else 0.8)
		open_settings(), "primary" if sfx_on else "secondary", 50))
	snd_row.add_child(UI.btn("Озвучка: " + ("Вкл" if vox_on else "Выкл"), "", func():
		Game.set_setting("voice", 0.0 if vox_on else 0.9)
		if vox_on:
			Sfx.stop_voice()
		open_settings(), "primary" if vox_on else "secondary", 50))
	body.add_child(snd_row)

	var foot := UI.hb(10)
	foot.add_child(UI.btn("♥ Памятная табличка", "", func(): open_dedication(), "accent", 52))
	foot.add_child(UI.btn("Пройти обучение", "", func():
		_close_modal()
		main.select_rat(null)
		if tutorial:
			tutorial.start(0), "secondary", 52))
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot.add_child(sp)
	foot.add_child(UI.btn("Сбросить игру", "", func():
		Game.reset_game()
		_close_modal()
		start_intro(), "secondary", 52))
	body.add_child(foot)

func _toggle_row(body: VBoxContainer, title: String, desc: String, key: String) -> void:
	var c := UI.card()
	var hb := UI.hb(12)
	var vb := UI.vb(3)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(UI.lbl(title, 20, UI.BROWN, true, true))
	vb.add_child(UI.lbl(desc, 16))
	hb.add_child(vb)
	var val := bool(Game.setting(key))
	hb.add_child(UI.btn("ВКЛ" if val else "ВЫКЛ", "", func():
		Game.set_setting(key, not val)
		open_settings(), "primary" if val else "secondary", 48))
	c.add_child(hb)
	body.add_child(c)

# =====================================================================
#  10. Памятная табличка и сводка возвращения
# =====================================================================
func open_dedication() -> void:
	var body := _open_modal("Памятная табличка ♥", Vector2(720, 540))
	var tr := TextureRect.new()
	tr.texture = load("res://assets/ui/dedication_plaque.png")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(0, 340)
	body.add_child(tr)
	var l := UI.lbl("Эта тёплая табличка всегда висит на стене над клеткой — в память и с любовью к Тимме, Жоржу, Васе и Элвину.", 20, UI.BROWN, true, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(l)

func show_summary() -> void:
	var body := _open_modal("С возвращением домой!", Vector2(720, 440))
	if Game.return_greeting != "":
		var gcard := UI.card(Color(0.91, 0.96, 0.92, 0.95), 14)
		var g_lbl := UI.lbl(Game.return_greeting, 21, UI.SAGE_D, true, true)
		g_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gcard.add_child(g_lbl)
		body.add_child(gcard)
	for line in Game.return_summary:
		body.add_child(UI.lbl(str(line), 19))
	body.add_child(UI.btn("Поздороваться с крысками", "", func():
		Game.return_summary.clear()
		Game.return_greeting = ""
		_close_modal()
		if not bool(Game.state.get("tutorial_done", false)) and tutorial:
			tutorial.start(0), "primary", 56))

# =====================================================================
#  11. Режим обустройства клетки и фоторежим
# =====================================================================
func enter_photo_mode(on: bool) -> void:
	main.mode = "photo" if on else "normal"
	hud_box.visible = not on
	photo_ui.visible = on
	if not on:
		main.rig.reset_view()
	on_selection()

func enter_decor_mode(on: bool) -> void:
	if on:
		if tutorial:
			tutorial.notify_action("open_decor")
		Sfx.play_voice_once("tut_decor")
	main.enter_decor(on)
	hud_box.visible = not on
	decor_ui.visible = on
	_selected_decor_item = ""
	if on:
		_rebuild_decor_tray()
	else:
		on_selection()

func _rebuild_decor_tray() -> void:
	UI.clear(decor_tray)
	var inv: Dictionary = Game.state.inventory
	if inv.is_empty():
		decor_tray.add_child(UI.lbl("В инвентаре пусто — купи домики, гамаки или игрушки в магазине!", 19))
		return
	for iid in inv:
		if not Data.ITEMS.has(iid) or int(inv[iid]) <= 0:
			continue
		var it: Dictionary = Data.ITEMS[iid]
		var key: String = iid
		decor_tray.add_child(UI.btn("%s (×%d)" % [it.name, int(inv[key])], it.icon, func():
			_selected_decor_item = key
			main.decor_drag_begin(key)
			decor_info.text = "Нажми на зелёный кружок в клетке, чтобы поставить «%s»" % it.name
			_rebuild_decor_tray(), "accent" if _selected_decor_item == key else "secondary", 68))

func decor_item_menu(sid: String) -> void:
	if _selected_decor_item != "":
		var chk := main.world.can_place(_selected_decor_item, sid)
		if chk.ok:
			var ar: String = main.world.slots[sid].area
			Game.place_item(ar, sid, _selected_decor_item)
			_selected_decor_item = ""
			main.world.show_markers(true)
			_rebuild_decor_tray()
			toast("Предмет установлен в клетку!")
			return
		toast(str(chk.why))
		return

	var it_id := main.world.slot_item(sid)
	if it_id == "":
		return
	var it_data: Dictionary = Data.ITEMS[it_id]
	var cols: Array = it_data.get("colors", [])
	var ar_key: String = main.world.slots[sid].area
	var placed_d: Dictionary = Game.placed_dict(ar_key).get(sid, {})
	var cur_col: int = int(placed_d.get("color", 0))

	var body := _open_modal(it_data.name, Vector2(560, 310 if cols.size() > 1 else 230))
	if cols.size() > 1:
		body.add_child(UI.lbl("Выбери цвет:", 18, UI.BROWN, false, true))
		var sw_row := UI.hb(12)
		sw_row.alignment = BoxContainer.ALIGNMENT_CENTER
		for ci in cols.size():
			var c_hex: String = str(cols[ci])
			var c_val := Color(c_hex)
			var is_sel := (ci == cur_col)
			var sw_btn := Button.new()
			sw_btn.custom_minimum_size = Vector2(58, 54)
			sw_btn.text = "✓" if is_sel else ""
			sw_btn.add_theme_font_size_override("font_size", 24)
			var luma := c_val.r * 0.299 + c_val.g * 0.587 + c_val.b * 0.114
			var txt_col := UI.BROWN if luma > 0.58 else Color.WHITE
			sw_btn.add_theme_color_override("font_color", txt_col)
			sw_btn.add_theme_color_override("font_hover_color", txt_col)
			sw_btn.add_theme_color_override("font_pressed_color", txt_col)
			var bcol := UI.SAGE_D if is_sel else Color(0.45, 0.38, 0.30, 0.55)
			var bw := 5 if is_sel else 2
			sw_btn.add_theme_stylebox_override("normal", UI.sb(c_val, 14, bcol, bw, 3 if is_sel else 1, 4))
			sw_btn.add_theme_stylebox_override("hover", UI.sb(c_val.lightened(0.08), 14, UI.SAGE, 4, 3, 4))
			sw_btn.add_theme_stylebox_override("pressed", UI.sb(c_val.darkened(0.08), 14, UI.SAGE_D, 5, 1, 4))
			var pick_i: int = ci
			sw_btn.pressed.connect(func():
				Sfx.play("click")
				main.decor_set_color(sid, pick_i)
				decor_item_menu(sid))
			sw_row.add_child(sw_btn)
		body.add_child(sw_row)

	var row := UI.hb(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UI.btn("Повернуть", "", func():
		main.decor_rotate(sid)
		_close_modal(), "secondary", 52))
	row.add_child(UI.btn("Убрать в инвентарь", "", func():
		var msg := main.decor_remove(sid)
		toast(msg)
		_rebuild_decor_tray()
		_close_modal(), "accent", 52))
	body.add_child(row)

class _PlaqueAnimOverlay extends Control:
	var _atlas: AtlasTexture
	var _tr: TextureRect
	var _t := 0.0
	const DUR := 4.0

	func _init(sheet: Texture2D) -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 220
		var bg := ColorRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.color = Color(0.10, 0.08, 0.06, 0.56)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)

		var mg := MarginContainer.new()
		mg.set_anchors_preset(Control.PRESET_FULL_RECT)
		mg.add_theme_constant_override("margin_left", 24)
		mg.add_theme_constant_override("margin_right", 24)
		mg.add_theme_constant_override("margin_top", 20)
		mg.add_theme_constant_override("margin_bottom", 24)
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(mg)

		var cc := CenterContainer.new()
		cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg.add_child(cc)

		var frame := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.96, 0.94, 0.89)
		sb.border_color = Color(0.46, 0.33, 0.20)
		sb.set_border_width_all(10)
		sb.set_corner_radius_all(20)
		sb.shadow_color = Color(0, 0, 0, 0.42)
		sb.shadow_size = 24
		sb.content_margin_left = 8; sb.content_margin_right = 8
		sb.content_margin_top = 8; sb.content_margin_bottom = 8
		frame.add_theme_stylebox_override("panel", sb)
		cc.add_child(frame)

		_atlas = AtlasTexture.new()
		_atlas.atlas = sheet
		_atlas.region = Rect2(26, 0, 268, 192)
		_tr = TextureRect.new()
		_tr.texture = _atlas
		_tr.custom_minimum_size = Vector2(536, 384)
		_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(_tr)
		modulate.a = 0.0

	func _ready() -> void:
		var vp := get_viewport_rect().size
		if vp.x > 0.0 and vp.y > 0.0:
			var max_w := maxf(260.0, vp.x - 140.0)
			var max_h := maxf(200.0, vp.y - 140.0)
			var aspect := 268.0 / 192.0
			var w := minf(minf(max_w, 640.0), max_h * aspect)
			var h := w / aspect
			_tr.custom_minimum_size = Vector2(w, h)

	func _gui_input(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			queue_free()

	func _process(delta: float) -> void:
		_t += minf(delta, 0.05)
		if _t >= DUR:
			queue_free()
			return
		var fi := clampi(int(floor(_t / DUR * 64.0)), 0, 63)
		_atlas.region = Rect2((fi % 8) * 320 + 26, (fi / 8) * 192, 268, 192)
		if _t < 0.22:
			modulate.a = clampf(_t / 0.22, 0.0, 1.0)
		elif _t > DUR - 0.30:
			modulate.a = clampf((DUR - _t) / 0.30, 0.0, 1.0)
		else:
			modulate.a = 1.0

func show_plaque_anim(which: int) -> void:
	var path := "res://assets/ui/plaque_anim_a.webp" if which % 2 == 0 else "res://assets/ui/plaque_anim_b.webp"
	var sheet := load(path) as Texture2D
	if sheet == null:
		return
	var ov := _PlaqueAnimOverlay.new(sheet)
	root.add_child(ov)

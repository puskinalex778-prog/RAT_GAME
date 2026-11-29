class_name LoadingScreen
extends Control
## Уютное загрузочное меню RAT HOME («Крыски дома») с иллюстрацией комнаты,
## плавной шкалой загрузки, советами и кнопкой «Войти в комнату».

signal entered

static var skip_next := false

const TIPS := [
	"Расставляем мягкие гамаки и пушистые домики...",
	"Насыпаем свежий корм и вкусные семечки...",
	"Проверяем свежую водичку в поилке...",
	"Будим любопытных пушистиков...",
]

var _t := 0.0
var _progress := 0.0
var _ready_to_enter := false
var _closing := false
var _bar: ProgressBar
var _tip_lbl: Label
var _enter_btn: Button
var _title_card: PanelContainer

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 260
	_build()

func _build() -> void:
	# Полноэкранная уютная иллюстрация комнаты с крысками
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var tex := load("res://assets/ui/loading_bg.png") as Texture2D
	if tex:
		bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Лёгкая мягкая виньетка сверху и снизу для отличной читаемости заголовка и прогресс-бара
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.14, 0.10, 0.06, 0.16)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var mg := MarginContainer.new()
	mg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mg.add_theme_constant_override("margin_left", 32)
	mg.add_theme_constant_override("margin_right", 32)
	mg.add_theme_constant_override("margin_top", 28)
	mg.add_theme_constant_override("margin_bottom", 30)
	add_child(mg)

	var vb := UI.vb(12)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mg.add_child(vb)

	# Верхний логотип-табличка
	_title_card = PanelContainer.new()
	_title_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_title_card.add_theme_stylebox_override("panel", UI.sb(Color(0.995, 0.968, 0.915, 0.94), 26, UI.SAGE, 3, 12, 16))
	var tv := UI.vb(2)
	var title := UI.lbl("RAT HOME", 40, UI.SAGE_D, false, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := UI.lbl("Крыски дома • Уютный симулятор питомцев", 18, UI.BROWN, false, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(title)
	tv.add_child(sub)
	_title_card.add_child(tv)
	vb.add_child(_title_card)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sp)

	# Нижняя карточка загрузки / входа в комнату
	var foot := PanelContainer.new()
	foot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	foot.custom_minimum_size = Vector2(540, 0)
	foot.add_theme_stylebox_override("panel", UI.sb(Color(0.995, 0.968, 0.915, 0.95), 24, UI.CREAM2, 2, 10, 16))
	var fv := UI.vb(10)

	_tip_lbl = UI.lbl(TIPS[0], 18, UI.BROWN, true, true)
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fv.add_child(_tip_lbl)

	_bar = UI.bar(0.0, UI.SAGE, 20, 460)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fv.add_child(_bar)

	_enter_btn = UI.btn("Войти в комнату", "", func(): _enter_room(), "primary", 60)
	_enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enter_btn.add_theme_font_size_override("font_size", 22)
	_enter_btn.visible = false
	fv.add_child(_enter_btn)

	foot.add_child(fv)
	vb.add_child(foot)

func _process(delta: float) -> void:
	if _closing:
		modulate.a = move_toward(modulate.a, 0.0, delta * 3.8)
		if modulate.a <= 0.01:
			entered.emit()
			queue_free()
		return
	_t += minf(delta, 0.05)
	if not _ready_to_enter:
		_progress = minf(100.0, _progress + delta * 82.0)
		_bar.value = _progress
		var tip_i := clampi(int(floor(_progress / 28.0)), 0, TIPS.size() - 1)
		_tip_lbl.text = TIPS[tip_i]
		if _progress >= 100.0:
			_ready_to_enter = true
			_bar.visible = false
			if Game.return_greeting != "":
				_tip_lbl.text = "Твои крыски уже заждались тебя в комнате!"
			elif bool(Game.state.get("intro_done", false)):
				_tip_lbl.text = "Комната готова — заходи к своим пушистикам!"
			else:
				_tip_lbl.text = "Клетка готова — пора выбрать свою первую крыску!"
			_enter_btn.visible = true

func _enter_room() -> void:
	if _closing:
		return
	_closing = true
	Sfx.play("pop", 1.1)

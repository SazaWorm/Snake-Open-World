extends CanvasLayer
## Меню и HUD создаются из адаптивных контейнеров Godot.

const INK := Color(0.07, 0.16, 0.19)
const PAPER := Color(0.9, 0.96, 0.88)
const GOLD := Color(1.0, 0.77, 0.32)
const MINT := Color(0.43, 0.89, 0.69)
var game
var _hud: Control
var _menu: Control
var _pause: Control
var _settings: Control
var _length_label: Label
var _food_label: Label
var _status: Label
var _boost: ProgressBar
var _sliders := {}
var _color_button: Button


func _ready() -> void:
	_hud = _full_control(self)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	_menu = _overlay()
	_build_menu()
	_pause = _overlay()
	_build_pause()
	_settings = _overlay()
	_build_settings()
	show_screen("menu")


func bind_game(manager) -> void:
	game = manager
	sync_settings()


func sync_settings() -> void:
	for key in _sliders:
		_sliders[key].set_value_no_signal(game.get_setting(key))
	_update_color_button()


func show_screen(screen: String) -> void:
	_hud.visible = screen == "playing"
	_menu.visible = screen == "menu"
	_pause.visible = screen == "paused"
	_settings.visible = screen == "settings"
	if screen == "menu":
		_menu.get_meta("first").grab_focus.call_deferred()
	elif screen == "paused":
		_pause.get_meta("first").grab_focus.call_deferred()
	elif screen == "settings":
		_settings.get_meta("first").grab_focus.call_deferred()


func update_hud(length: float, food: int, boosting: bool, danger: bool, notice: String) -> void:
	var length_text := "Длина  %.1f" % length
	var food_text := "Собрано  %d" % food
	if _length_label.text != length_text:
		_length_label.text = length_text
	if _food_label.text != food_text:
		_food_label.text = food_text
	_boost.value = 100.0 if boosting else 0.0
	_status.text = notice if not notice.is_empty() else ("Рядом существо!" if danger else "Исследуйте долину")
	_status.modulate = GOLD if danger or not notice.is_empty() else PAPER


func _full_control(parent: Node) -> Control:
	var control := Control.new()
	parent.add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return control


func _overlay() -> Control:
	var control := _full_control(self)
	var shade := ColorRect.new()
	control.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.035, 0.09, 0.12, 0.46)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return control


func _panel(parent: Control, left: float, top: float, right: float, bottom: float, anchor_x: float, anchor_y: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	panel.anchor_left = anchor_x
	panel.anchor_right = anchor_x
	panel.anchor_top = anchor_y
	panel.anchor_bottom = anchor_y
	panel.offset_left = left
	panel.offset_top = top
	panel.offset_right = right
	panel.offset_bottom = bottom
	panel.add_theme_stylebox_override("panel", _style(Color(0.055, 0.15, 0.17, 0.96), 22, 20))
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_theme_constant_override("separation", 12)
	return box


func _style(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


func _label(parent: Node, value: String, size: int, color: Color = PAPER) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(parent: Node, title: String, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.text = title
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_stylebox_override("normal", _style(Color(0.24, 0.61, 0.45) if primary else Color(0.12, 0.26, 0.28), 12, 10))
	button.add_theme_stylebox_override("hover", _style(Color(0.23, 0.46, 0.38), 12, 10))
	button.add_theme_stylebox_override("pressed", _style(Color(0.16, 0.36, 0.31), 12, 10))
	button.add_theme_stylebox_override("focus", _focus_style())
	button.pressed.connect(func():
		if is_instance_valid(game):
			game.ui_sound()
			callback.call()
	)
	return button


func _focus_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.set_border_width_all(2)
	style.border_color = GOLD
	style.set_corner_radius_all(12)
	return style


func _build_menu() -> void:
	var box := _panel(_menu, 40, -220, 424, 220, 0.0, 0.5)
	_label(box, "ДОЛИНА • 3D", 15, MINT)
	_label(box, "Змейка", 45, GOLD)
	var intro := _label(box, "Исследуйте зелёную долину,\nсобирайте монеты и купюры.", 16)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var first := _button(box, "Начать игру", func(): game.start_game(), true)
	_menu.set_meta("first", first)
	_button(box, "Настройки", func(): game.open_settings())
	_button(box, "Выход", func(): game.quit_game())


func _build_pause() -> void:
	var box := _panel(_pause, -185, -165, 185, 165, 0.5, 0.5)
	_label(box, "Пауза", 30, GOLD)
	var first := _button(box, "Продолжить", func(): game.start_game(), true)
	_pause.set_meta("first", first)
	_button(box, "Настройки", func(): game.open_settings())
	_button(box, "В главное меню", func(): game.return_to_menu())


func _build_settings() -> void:
	var box := _panel(_settings, -225, -250, 225, 250, 0.5, 0.5)
	_label(box, "Настройки", 30, GOLD)
	for item in [["music", "Музыка", 0.0, 1.0], ["effects", "Эффекты", 0.0, 1.0], ["ambient", "Окружение", 0.0, 1.0], ["distance", "Расстояние камеры", 2.0, 30.0]]:
		_label(box, item[1], 15, MINT)
		var slider := HSlider.new()
		box.add_child(slider)
		slider.min_value = item[2]
		slider.max_value = item[3]
		slider.step = 0.05 if item[0] != "distance" else 0.5
		slider.custom_minimum_size.y = 20
		_sliders[item[0]] = slider
		var key: String = item[0]
		slider.value_changed.connect(func(value): 
			if is_instance_valid(game):
				game.change_setting(key, value)
		)
	_color_button = _button(box, "Цвет змейки", func(): 
		game.next_color()
		_update_color_button()
	)
	var back := _button(box, "Назад", func(): game.close_settings(), true)
	_settings.set_meta("first", back)


func _update_color_button() -> void:
	if is_instance_valid(game):
		_color_button.text = "Цвет змейки  %d / %d" % [game.color_index + 1, game.colors.size()]


func _build_hud() -> void:
	var stats := _panel(_hud, 18, 18, 205, 112, 0.0, 0.0)
	stats.add_theme_constant_override("separation", 3)
	_length_label = _label(stats, "Длина  5.4", 19, GOLD)
	_food_label = _label(stats, "Собрано  0", 17)
	var pause_button := _button(_hud, "Пауза  Esc", func(): game.set_game_paused(true))
	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	pause_button.offset_left = -155
	pause_button.offset_right = -18
	pause_button.offset_top = 18
	pause_button.offset_bottom = 60
	var bottom := _panel(_hud, 18, -122, 315, -18, 0.0, 1.0)
	bottom.add_theme_constant_override("separation", 4)
	_label(bottom, "W / S — ход    A / D — поворот", 14)
	_label(bottom, "Shift — ускорение", 13, MINT)
	_boost = ProgressBar.new()
	bottom.add_child(_boost)
	_boost.custom_minimum_size.y = 9
	_boost.show_percentage = false
	_boost.add_theme_stylebox_override("background", _style(Color(0.13, 0.29, 0.29), 5, 0))
	_boost.add_theme_stylebox_override("fill", _style(MINT, 5, 0))
	var status_box := _panel(_hud, -140, -61, 140, -18, 0.5, 1.0)
	_status = _label(status_box, "Исследуйте долину", 15)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

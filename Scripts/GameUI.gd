extends CanvasLayer
## Меню и HUD создаются из адаптивных контейнеров Godot.

const INK := Color(0.07, 0.16, 0.19)
const PAPER := Color(0.9, 0.96, 0.88)
const GOLD := Color(1.0, 0.77, 0.32)
const MINT := Color(0.43, 0.89, 0.69)
const Skins := preload("res://Scripts/SnakeSkins.gd")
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
var _skin_buttons := {}
var _skin_group := ButtonGroup.new()
var _pause_title: Label
var _pause_settings: Button
var _pause_menu: Button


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
	_update_skin_buttons()


func show_screen(screen: String) -> void:
	_hud.visible = screen == "playing"
	_menu.visible = screen == "menu"
	_pause.visible = screen == "paused" or screen == "game_over"
	if _pause.visible:
		_pause_title.text = "Игра окончена" if screen == "game_over" else "Пауза"
		(_pause.get_meta("first") as Button).text = "В главное меню" if screen == "game_over" else "Продолжить"
		_pause_settings.visible = screen != "game_over"
		_pause_menu.visible = screen != "game_over"
	_settings.visible = screen == "settings"
	if screen == "menu":
		_menu.get_meta("first").grab_focus.call_deferred()
	elif screen == "paused" or screen == "game_over":
		_pause.get_meta("first").grab_focus.call_deferred()
	elif screen == "settings":
		var first: Control = _skin_buttons.get(game.skin_id, _settings.get_meta("first"))
		first.grab_focus.call_deferred()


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
	_pause_title = _label(box, "Пауза", 30, GOLD)
	var first := _button(box, "Продолжить", func():
		if game.is_game_over():
			game.return_to_menu()
		else:
			game.start_game()
	, true)
	_pause.set_meta("first", first)
	_pause_settings = _button(box, "Настройки", func(): game.open_settings())
	_pause_menu = _button(box, "В главное меню", func(): game.return_to_menu())


func _build_settings() -> void:
	var box := _panel(_settings, -405, -255, 405, 255, 0.5, 0.5)
	box.add_theme_constant_override("separation", 8)
	_label(box, "Настройки", 27, GOLD)
	_label(box, "Окраска змейки", 16, MINT)
	var grid := GridContainer.new()
	box.add_child(grid)
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for item in Skins.ENTRIES:
		var id: String = item.id
		var card := Button.new()
		grid.add_child(card)
		card.custom_minimum_size = Vector2(179, 106)
		card.toggle_mode = true
		card.button_group = _skin_group
		card.tooltip_text = item.name
		card.add_theme_stylebox_override("normal", _style(Color(0.10, 0.22, 0.24), 10, 0))
		card.add_theme_stylebox_override("hover", _style(Color(0.20, 0.37, 0.34), 10, 0))
		var selected := _style(Color(0.14, 0.31, 0.28), 10, 0)
		selected.set_border_width_all(3)
		selected.border_color = GOLD
		card.add_theme_stylebox_override("pressed", selected)
		card.add_theme_stylebox_override("hover_pressed", selected)
		card.add_theme_stylebox_override("focus", _focus_style())
		var preview := TextureRect.new()
		card.add_child(preview)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.texture = load(Skins.preview_path(item)) as Texture2D
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.anchor_right = 1.0
		preview.anchor_bottom = 1.0
		preview.offset_left = 4
		preview.offset_right = -4
		preview.offset_top = 3
		preview.offset_bottom = -25
		var title := Label.new()
		card.add_child(title)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.text = item.name
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 13)
		title.add_theme_color_override("font_color", PAPER)
		title.anchor_right = 1.0
		title.anchor_top = 1.0
		title.anchor_bottom = 1.0
		title.offset_top = -25
		title.offset_bottom = -3
		card.pressed.connect(func():
			if is_instance_valid(game):
				game.ui_sound()
				game.select_skin(id)
				_update_skin_buttons()
		)
		_skin_buttons[id] = card
	var sliders := GridContainer.new()
	box.add_child(sliders)
	sliders.columns = 2
	sliders.add_theme_constant_override("h_separation", 18)
	for item in [["music", "Музыка", 0.0, 1.0], ["effects", "Эффекты", 0.0, 1.0], ["ambient", "Окружение", 0.0, 1.0], ["distance", "Расстояние камеры", 2.0, 30.0]]:
		var row := VBoxContainer.new()
		sliders.add_child(row)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size.x = 360
		row.add_theme_constant_override("separation", 1)
		_label(row, item[1], 14, MINT)
		var slider := HSlider.new()
		row.add_child(slider)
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
	var back := _button(box, "Назад", func(): game.close_settings(), true)
	_settings.set_meta("first", back)


func _update_skin_buttons() -> void:
	if is_instance_valid(game):
		for id in _skin_buttons:
			_skin_buttons[id].set_pressed_no_signal(id == game.skin_id)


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

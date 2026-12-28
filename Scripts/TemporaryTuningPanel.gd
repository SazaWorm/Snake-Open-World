extends CanvasLayer
## Optional interface. Remove its node from the game scene to remove the panel.

const CATEGORIES := ["Змея", "Рост", "Камера", "Графика", "Звук", "Противники"]
var _panel: PanelContainer
var _category: OptionButton
var _sections := {}
var _controls := {}
var _status: Label
var _scroll: ScrollContainer
var _time_to_max: SpinBox

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_build()
	visible = false
	GameTuning.changed.connect(_refresh)
	get_viewport().size_changed.connect(_resize)
	_resize()
	_refresh("*")

func _build() -> void:
	_panel = PanelContainer.new()
	add_child(_panel)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = 16
	_panel.offset_bottom = -16
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.12, 0.14, 0.97)
	style.set_corner_radius_all(14)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	_panel.add_child(column)
	var title := Label.new()
	title.text = "Настройка игры  ·  F1"
	title.add_theme_font_size_override("font_size", 22)
	column.add_child(title)
	_category = OptionButton.new()
	column.add_child(_category)
	for category in CATEGORIES:
		_category.add_item(category)
	_category.item_selected.connect(_select)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	for category in CATEGORIES:
		var section := VBoxContainer.new()
		section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(section)
		_sections[category] = section
	for key in GameTuning.SCHEMA:
		var spec: Array = GameTuning.SCHEMA[key]
		_add_range(_sections[spec[0]], key, spec)
	for key in GameTuning.FLAGS:
		var spec: Array = GameTuning.FLAGS[key]
		var toggle := CheckButton.new()
		toggle.text = spec[1]
		_sections[spec[0]].add_child(toggle)
		toggle.toggled.connect(func(on: bool): GameTuning.set_value(key, on))
		_controls[key] = [toggle]
	var time_label := Label.new()
	time_label.text = "Время разгона до максимума, с"
	_sections["Змея"].add_child(time_label)
	_time_to_max = SpinBox.new()
	_time_to_max.min_value = 0.1
	_time_to_max.max_value = 125.0
	_time_to_max.step = 0.1
	_sections["Змея"].add_child(_time_to_max)
	_time_to_max.value_changed.connect(func(seconds: float):
		GameTuning.set_value("acceleration", float(GameTuning.values.max_speed) / seconds)
	)
	var actions := HFlowContainer.new()
	column.add_child(actions)
	for entry in [
		["Применить", func(): GameTuning.changed.emit("*"); _status.text = "Применено"],
		["Сохранить настройки", _save],
		["Сбросить", func(): GameTuning.reset(); _status.text = "Исходные значения восстановлены"],
		["Закрыть", func(): visible = false],
	]:
		var button := Button.new()
		button.text = entry[0]
		actions.add_child(button)
		button.pressed.connect(entry[1])
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_select(0)

func _add_range(parent: VBoxContainer, key: String, spec: Array) -> void:
	var label := Label.new()
	label.text = spec[1]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	var row := HBoxContainer.new()
	parent.add_child(row)
	var slider := HSlider.new()
	slider.min_value = spec[2]
	slider.max_value = spec[3]
	slider.step = spec[4]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 26
	row.add_child(slider)
	var number := SpinBox.new()
	number.min_value = spec[2]
	number.max_value = spec[3]
	number.step = spec[4]
	number.custom_minimum_size.x = 100
	row.add_child(number)
	slider.value_changed.connect(func(value: float): GameTuning.set_value(key, value))
	number.value_changed.connect(func(value: float): GameTuning.set_value(key, value))
	_controls[key] = [slider, number]

func _select(index: int) -> void:
	for category in CATEGORIES:
		_sections[category].visible = category == CATEGORIES[index]
	_scroll.scroll_vertical = 0

func _refresh(_key: String) -> void:
	if _time_to_max != null:
		_time_to_max.set_value_no_signal(float(GameTuning.values.max_speed) / float(GameTuning.values.acceleration))
	for key in _controls:
		var controls: Array = _controls[key]
		if GameTuning.FLAGS.has(key):
			controls[0].set_pressed_no_signal(GameTuning.values[key])
		else:
			for control in controls:
				control.set_value_no_signal(GameTuning.values[key])

func _save() -> void:
	var result := GameTuning.save()
	_status.text = "Настройки сохранены" if result == OK else "Ошибка сохранения: " + error_string(result)

func _resize() -> void:
	if _panel != null:
		_panel.offset_left = -minf(480.0, get_viewport().get_visible_rect().size.x - 32.0)
		_panel.offset_right = -16

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F1 and event.pressed and not event.echo:
		visible = not visible
		if visible:
			_status.text = "Изменения применяются сразу"
		get_viewport().set_input_as_handled()

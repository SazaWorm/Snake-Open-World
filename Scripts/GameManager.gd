extends Node3D
## Управляет состояниями игры, настройками и результатами сбора.

signal state_changed(new_state: State)
enum State { MENU, PLAYING, PAUSED, SETTINGS }

const SETTINGS_PATH := "user://settings.cfg"
const COLORS := [Color(0.12, 0.69, 0.48), Color(0.24, 0.57, 0.94), Color(0.96, 0.48, 0.21), Color(0.69, 0.35, 0.88)]
var colors := COLORS
var settings_path := SETTINGS_PATH
var color_index := 0
var state: State = State.MENU
var food_count := 0
var _settings_return: State = State.MENU
var _values: Dictionary = GameTuning.values
var _invulnerability := 0.0
var _notice_time := 0.0
var _notice_text := ""


func _ready() -> void:
	DisplayServer.window_set_title("Змейка — Зелёная долина")
	_load_settings()
	GameTuning.changed.connect(_on_tuning_changed)
	_apply_tuning()
	$GameUI.bind_game(self)
	_show_state(State.MENU)


func _process(delta: float) -> void:
	if state != State.PLAYING:
		return
	_invulnerability = maxf(0.0, _invulnerability - delta)
	_notice_time = maxf(0.0, _notice_time - delta)
	var boosting := Input.is_action_pressed("boost") and Input.is_action_pressed("move_forward")
	var notice := _notice_text if _notice_time > 0.0 else ""
	$GameUI.update_hud($Snake/Body.length, food_count, boosting, $Mobs.nearby, notice)


func start_game() -> void:
	_show_state(State.PLAYING)


func set_game_paused(is_paused: bool) -> void:
	if is_paused and state == State.PLAYING:
		_show_state(State.PAUSED)
	elif not is_paused and state == State.PAUSED:
		start_game()


func open_settings() -> void:
	if state != State.MENU and state != State.PAUSED:
		return
	_settings_return = state
	$GameUI.sync_settings()
	_show_state(State.SETTINGS)


func close_settings() -> void:
	_save_settings()
	_show_state(_settings_return)


func return_to_menu() -> void:
	_save_settings()
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", "res://Scenes/Main.tscn")


func quit_game() -> void:
	_save_settings()
	get_tree().quit()


func ui_sound() -> void:
	$Sound.play_effect("ui")


func get_setting(key: String) -> float:
	return _values[key]


func change_setting(key: String, value: float) -> void:
	if not _values.has(key):
		return
	GameTuning.set_value(key, value)

func _on_tuning_changed(key: String) -> void:
	_apply_tuning(key)

func _apply_tuning(key := "*") -> void:
	if key == "*" or key in ["master", "music", "effects", "ambient", "music_enabled", "effects_enabled"]:
		var master: float = _values.master
		$Sound.set_volumes(master * float(_values.music) if _values.music_enabled else 0.0, master * float(_values.effects) if _values.effects_enabled else 0.0, master * float(_values.ambient))
	if key == "*" or key in ["master", "creature_volume", "effects_enabled"]:
		$Sound.set_creature_volume(float(_values.creature_volume) * float(_values.master) if _values.effects_enabled else 0.0)
	if key == "*" or key in ["distance", "camera_min", "camera_max"]:
		$FollowCamera.distance = _values.distance
	if key == "*" or key in ["min_length", "max_length"]:
		var body = $Snake/Body
		body.target_length = maxf(float(_values.min_length), body.target_length)
		if float(_values.max_length) > 0.0:
			body.target_length = minf(body.target_length, float(_values.max_length))
	var sun := get_node_or_null("World/Sun") as DirectionalLight3D
	var environment := get_node_or_null("World/Environment") as WorldEnvironment
	if sun != null and (key == "*" or key in ["shadow_distance", "shadow_splits", "shadows", "sun_energy"]):
		sun.shadow_enabled = _values.shadows
		sun.directional_shadow_max_distance = _values.shadow_distance
		sun.directional_shadow_mode = int(_values.shadow_splits)
		sun.light_energy = _values.sun_energy
	if environment != null and (key == "*" or key in ["ambient_light", "brightness", "contrast"]):
		environment.environment.ambient_light_energy = _values.ambient_light
		environment.environment.adjustment_enabled = true
		environment.environment.adjustment_brightness = _values.brightness
		environment.environment.adjustment_contrast = _values.contrast
	if key == "*" or key == "view_distance":
		$FollowCamera.far = _values.view_distance
	var decor := get_node_or_null("World/Decorations")
	if decor != null and decor.has_method("set_plant_density") and (key == "*" or key == "plant_density"):
		decor.set_plant_density(_values.plant_density)


func next_color() -> void:
	color_index = (color_index + 1) % colors.size()
	$Snake.set_snake_color(colors[color_index])


func _show_state(next_state: State) -> void:
	state = next_state
	if state == State.PLAYING:
		$Sound.start_music()
	get_tree().paused = state != State.PLAYING
	var screens := {State.MENU: "menu", State.PLAYING: "playing", State.PAUSED: "paused", State.SETTINGS: "settings"}
	$GameUI.show_screen(screens[state])
	state_changed.emit(state)


func _on_food_collected(kind: int) -> void:
	food_count += 1
	$Snake/Body.grow(float(_values.growth))
	$Sound.play_effect("cash" if kind == 1 else "coin")
	$Sound.play_effect("grow")


func _on_mob_contact() -> void:
	if state != State.PLAYING or _invulnerability > 0.0:
		return
	_invulnerability = 2.5
	_notice_time = 2.0
	_notice_text = "Длина уменьшилась" if $Snake/Body.target_length > float(_values.min_length) else "Змейка замедлена"
	$Snake/Body.shrink(1.2)
	$Snake.slow_down()
	$Sound.play_effect("hit")


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	match state:
		State.PLAYING:
			set_game_paused(true)
		State.PAUSED:
			start_game()
		State.SETTINGS:
			close_settings()
		_:
			return
	get_viewport().set_input_as_handled()


func _load_settings() -> void:
	var config := ConfigFile.new()
	if FileAccess.file_exists(settings_path) and config.load(settings_path) == OK:
		color_index = clampi(int(config.get_value("settings", "color", 0)), 0, colors.size() - 1)
	$Snake.set_snake_color(colors[color_index])


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("settings", "color", color_index)
	var error := config.save(settings_path)
	if error != OK:
		push_warning("Не удалось сохранить настройки: %s" % error_string(error))
	if GameTuning.save() != OK:
		push_warning("Не удалось сохранить параметры игры")

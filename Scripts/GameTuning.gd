extends Node
## Runtime configuration. The editor panel is an optional client of this service.

signal changed(key: String)

const PATH := "user://game_tuning.cfg"
const VERSION := 2
# Category, label, minimum, maximum, step, default.
const SCHEMA := {
	"min_speed": ["Змея", "Минимальная скорость", 0.0, 6.0, 0.1, 0.0],
	"speed": ["Змея", "Обычная скорость", 0.5, 15.0, 0.1, 4.5],
	"max_speed": ["Змея", "Скорость ускорения", 1.0, 25.0, 0.1, 8.0],
	"acceleration": ["Змея", "Разгон", 0.2, 30.0, 0.1, 4.5],
	"deceleration": ["Змея", "Замедление", 0.2, 30.0, 0.1, 4.5],
	"braking": ["Змея", "Торможение", 0.2, 40.0, 0.1, 9.0],
	"turn_speed": ["Змея", "Скорость поворота", 0.2, 5.0, 0.05, 1.9],
	"turn_smoothing": ["Змея", "Плавность поворота", 0.5, 20.0, 0.1, 5.0],
	"wave": ["Змея", "Амплитуда изгиба", 0.0, 0.35, 0.01, 0.17],
	"growth": ["Рост", "Рост за предмет", 0.1, 3.0, 0.1, 0.6],
	"growth_rate": ["Рост", "Скорость роста", 0.2, 8.0, 0.1, 1.8],
	"min_length": ["Рост", "Минимальная длина", 3.0, 20.0, 0.1, 5.4],
	"max_length": ["Рост", "Максимальная длина (0 — без лимита)", 0.0, 300.0, 1.0, 0.0],
	"distance": ["Камера", "Начальная дистанция", 0.58, 30.0, 0.05, 9.5],
	"camera_min": ["Камера", "Ближняя дистанция", 0.58, 15.0, 0.01, 0.58],
	"camera_max": ["Камера", "Дальняя дистанция", 5.0, 30.0, 0.5, 15.0],
	"zoom_step": ["Камера", "Шаг колеса", 0.1, 3.0, 0.1, 0.7],
	"mouse_sensitivity": ["Камера", "Чувствительность", 0.001, 0.01, 0.0005, 0.0035],
	"vertical_sensitivity": ["Камера", "Вертикальная чувствительность", 0.25, 3.0, 0.05, 1.0],
	"pitch_min": ["Камера", "Нижний угол, градусы", 3.0, 45.0, 1.0, 6.0],
	"pitch_max": ["Камера", "Верхний угол, градусы", 46.0, 85.0, 1.0, 82.0],
	"follow_rate": ["Камера", "Скорость следования", 2.0, 30.0, 0.5, 12.0],
	"orbit_rate": ["Камера", "Сглаживание вращения", 2.0, 40.0, 0.5, 16.0],
	"camera_height": ["Камера", "Смещение высоты", -2.0, 5.0, 0.1, 0.0],
	"master": ["Звук", "Общая громкость", 0.0, 1.0, 0.05, 1.0],
	"music": ["Звук", "Музыка", 0.0, 1.0, 0.05, 0.35],
	"effects": ["Звук", "Эффекты", 0.0, 1.0, 0.05, 0.65],
	"ambient": ["Звук", "Окружение", 0.0, 1.0, 0.05, 0.45],
	"creature_volume": ["Звук", "Звуки змеи", 0.0, 1.0, 0.05, 0.3],
	"shadow_distance": ["Графика", "Дальность теней", 15.0, 100.0, 1.0, 60.0],
	"shadow_splits": ["Графика", "Каскады теней (0–2)", 0.0, 2.0, 1.0, 2.0],
	"view_distance": ["Графика", "Дальность прорисовки", 40.0, 500.0, 5.0, 360.0],
	"plant_density": ["Графика", "Плотность растений", 0.0, 1.0, 0.05, 1.0],
	"ambient_light": ["Графика", "Окружающий свет", 0.2, 2.0, 0.05, 0.85],
	"brightness": ["Графика", "Яркость", 0.5, 1.5, 0.02, 1.0],
	"contrast": ["Графика", "Контрастность", 0.5, 1.5, 0.02, 1.04],
	"sun_energy": ["Графика", "Солнечный свет", 0.2, 2.5, 0.05, 1.15],
	"mob_speed": ["Противники", "Скорость преследования", 0.2, 8.0, 0.05, 2.35],
	"mob_patrol": ["Противники", "Скорость патруля", 0.1, 4.0, 0.1, 0.8],
	"mob_detection": ["Противники", "Дистанция обнаружения", 2.0, 30.0, 0.5, 11.0],
}
const FLAGS := {
	"music_enabled": ["Звук", "Музыка", true],
	"effects_enabled": ["Звук", "Звуковые эффекты", true],
	"shadows": ["Графика", "Тени солнца", true],
	"mob_chase": ["Противники", "Преследование", true],
}

var values := {}
var has_saved := false
var config_path := PATH

func _ready() -> void:
	reset(false)
	var config := ConfigFile.new()
	if config.load(config_path) == OK:
		has_saved = true
		for key in values:
			set_value(key, config.get_value("values", key, values[key]), false)
		if int(config.get_value("meta", "version", 1)) < 2 and is_equal_approx(float(values.camera_min), 4.0):
			set_value("camera_min", 0.58, false)
		if is_equal_approx(float(values.view_distance), 180.0):
			set_value("view_distance", 360.0, false)
	else:
		# Carry forward the existing player audio and camera preferences.
		if config.load("user://settings.cfg") == OK:
			for key in ["music", "effects", "ambient", "distance"]:
				set_value(key, config.get_value("settings", key, values[key]), false)

func set_value(key: String, value: Variant, notify := true) -> void:
	if FLAGS.has(key):
		if typeof(value) != TYPE_BOOL:
			return
		values[key] = value
	elif SCHEMA.has(key):
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(value)):
			return
		var spec: Array = SCHEMA[key]
		var number := clampf(float(value), spec[2], spec[3])
		if key == "camera_min":
			number = minf(number, float(values.get("camera_max", 15.0)))
		elif key == "camera_max":
			number = maxf(number, float(values.get("camera_min", 4.0)))
		elif key == "distance":
			number = clampf(number, float(values.get("camera_min", 4.0)), float(values.get("camera_max", 15.0)))
		elif key == "shadow_splits":
			number = roundf(number)
		values[key] = number
		if key in ["camera_min", "camera_max"]:
			values.distance = clampf(float(values.distance), float(values.camera_min), float(values.camera_max))
		# Keep the requested speed range coherent.
		values.max_speed = maxf(float(values.max_speed), float(values.min_speed))
		values.speed = clampf(float(values.speed), float(values.min_speed), float(values.max_speed))
		if values.max_length > 0.0:
			values.max_length = maxf(float(values.max_length), float(values.min_length))
	else:
		return
	if notify:
		changed.emit(key)

func reset(notify := true) -> void:
	values.clear()
	for key in SCHEMA:
		values[key] = SCHEMA[key][5]
	for key in FLAGS:
		values[key] = FLAGS[key][2]
	if notify:
		changed.emit("*")

func save() -> Error:
	var config := ConfigFile.new()
	config.set_value("meta", "version", VERSION)
	for key in values:
		config.set_value("values", key, values[key])
	var result := config.save(config_path)
	if result == OK:
		has_saved = true
	return result

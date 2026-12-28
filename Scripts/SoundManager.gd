extends Node
## Музыка, окружение и эффекты имеют отдельные уровни громкости.

const Synth := preload("res://Scripts/ProceduralAudio.gd")
const CreatureAudio := preload("res://Scripts/CreatureAudio.gd")
var _creature_level := 0.3
## Assign a licensed, looping AudioStream here when a track is available.
@export var background_music: AudioStream
var _music := AudioStreamPlayer.new()
var _ambient := AudioStreamPlayer.new()
var _effects := {}


func _ready() -> void:
	add_child(_music)
	add_child(_ambient)
	_music.stream = background_music
	if background_music is AudioStreamMP3:
		(background_music as AudioStreamMP3).loop = true
	elif background_music is AudioStreamOggVorbis:
		(background_music as AudioStreamOggVorbis).loop = true
	elif background_music is AudioStreamWAV:
		(background_music as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	_ambient.stream = Synth.ambience()
	for kind in ["coin", "cash", "grow", "ui", "hit"]:
		var player := AudioStreamPlayer.new()
		add_child(player)
		player.stream = Synth.effect(kind)
		_effects[kind] = player
	for kind in ["hiss", "breath", "wood", "stone", "fragile", "metal", "dizzy"]:
		var player := AudioStreamPlayer.new()
		add_child(player)
		player.stream = CreatureAudio.make(kind if kind != "breath" else "hiss")
		_effects[kind] = player
	set_volumes(0.35, 0.65, 0.45)
	_ambient.play()

func start_music() -> void:
	if _music.stream != null and not _music.playing:
		_music.play()


func set_volumes(music: float, effects: float, ambient: float) -> void:
	_set_level(_music, music)
	_set_level(_ambient, ambient)
	for player in _effects.values():
		_set_level(player, effects)


func play_effect(kind: String) -> void:
	if _effects.has(kind):
		if kind in ["hiss", "breath"]:
			_effects[kind].volume_db = linear_to_db(maxf(0.0001, _creature_level * randf_range(0.65, 1.0)))
			_effects[kind].pitch_scale = randf_range(0.92, 1.07)
		_effects[kind].play()

func set_creature_volume(level: float) -> void:
	_creature_level = clampf(level, 0.0, 1.0)


func _set_level(player: AudioStreamPlayer, level: float) -> void:
	player.volume_db = -80.0 if level <= 0.0 else linear_to_db(level)


func _exit_tree() -> void:
	_music.stop()
	_ambient.stop()
	for player in _effects.values():
		player.stop()

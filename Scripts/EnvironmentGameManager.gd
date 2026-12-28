extends "res://Scripts/HybridGameManager.gd"

func return_to_menu() -> void:
	_save_settings()
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", "res://Scenes/EnvironmentTest.tscn")

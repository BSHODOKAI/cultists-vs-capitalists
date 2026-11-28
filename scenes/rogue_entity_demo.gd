class_name RogueEntityDemo
extends Node


func _ready() -> void:
	_start_reckoning.call_deferred()


func _start_reckoning() -> void:
	GameState.start_new_run(42)
	GameState.record_debug_action("rogue_entity_model_demo", {})
	var towers: TowerSystem = GameState.tower_system
	towers.add_corruption(towers.get_rogue_entity_threshold())
	GameState.corruption_changed.emit(towers.corruption)
	var camera: CameraRig = $Main/GameWorld/CameraRig
	# Frame the first stretch of road so the Rogue stays in shot after the alert.
	var path: Array[Vector2i] = GameState.path_generator.path_hexes
	camera.focus_hex(path[maxi(0, path.size() - 11)])
	camera.set_ortho_size(7.0)
	camera.camera.size = 4.5  # below MIN_ORTHO_SIZE: a close look for verifying the model
	GameState.start_wave()

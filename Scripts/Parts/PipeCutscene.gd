class_name PipeCutscene
extends Level

static var seen_cutscene := false

func _enter_tree() -> void:
	Global.current_room_type = room_type
	if is_inside_tree():
		update_theme()

func _ready() -> void:
	Global.current_level = null
	seen_cutscene = true
	first_load = true
	if Global.scene_loading:
		_start_when_revealed()
	else:
		$Music.play()

func update_next_level_info() -> void:
	pass

func go_to_level() -> void:
	first_load = true
	Global.transition_to_scene(LevelTransition.level_to_transition_to)

func play_pipe_sfx() -> void:
	AudioManager.play_sfx("pipe", $Player1.global_position)

var _resumed := false

func _start_when_revealed() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	Global.scene_revealed.connect(_resume_cutscene, CONNECT_ONE_SHOT)
	get_tree().create_timer(8.0, true).timeout.connect(_resume_cutscene)

func _resume_cutscene() -> void:
	if _resumed or not is_inside_tree():
		return
	_resumed = true
	process_mode = Node.PROCESS_MODE_INHERIT
	$Music.play()

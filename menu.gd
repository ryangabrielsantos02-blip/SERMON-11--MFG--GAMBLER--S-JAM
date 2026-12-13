extends Control

@onready var title_label = $TitleLabel
@onready var subtitle_label = $SubtitleLabel
@onready var controls_label = $ControlsLabel
@onready var stats_label = $StatsLabel
@onready var play_button = $PlayButton
@onready var quit_button = $QuitButton

func _ready():
	await get_tree().process_frame
	get_tree().paused = false
	Engine.time_scale = 1.0
	GameSettings.is_cranked_mode = false

	title_label.text = "SERMON LEVEL 11"
	subtitle_label.text = "Dodge Nanay's tsinelas, parry golden hangers, and escape Sermon 11."
	controls_label.text = "Move: WASD  |  Parry: Space / Right Mouse Click  |  Pause: Esc"

	var escape_text := "N/A" if GameSettings.best_escape_time < 0.0 else str(snappedf(GameSettings.best_escape_time, 0.1)) + "s"
	var endless_text := "N/A" if GameSettings.best_clear_time < 0.0 else str(snappedf(GameSettings.best_clear_time, 0.1)) + "s"
	stats_label.text = "BEST SCORE: " + str(GameSettings.best_score) + "   |   FASTEST ESCAPE: " + escape_text + "   |   LONGEST ENDLESS: " + endless_text

	# everything shares the play button's centre line
	var center_x: float = play_button.position.x + play_button.size.x / 2.0

	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.size = Vector2(500, 18)
	stats_label.position = Vector2(center_x - 250.0, play_button.position.y - 26.0)

	controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_label.size.x = 500.0
	controls_label.position.x = center_x - 250.0

	play_button.text = "PLAY"
	play_button.pressed.connect(_on_play_pressed)
	
	quit_button.text = "EXIT"
	quit_button.pressed.connect(func(): get_tree().quit())

	if OS.has_feature("web"):
		quit_button.hide()

func _on_play_pressed():
	get_tree().change_scene_to_file("res://main.tscn")

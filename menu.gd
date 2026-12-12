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
	subtitle_label.text = "Dodge Nanay's tsinelas, parry golden hangers, and survive to Sermon 11."
	controls_label.text = "Move: WASD  |  Parry: Space / Right Mouse Click  |  Pause: Esc"

	var time_text := "N/A" if GameSettings.best_clear_time < 0.0 else str(snappedf(GameSettings.best_clear_time, 0.1)) + "s"
	stats_label.text = "BEST SCORE: " + str(GameSettings.best_score) + "   |   FASTEST CLEAR: " + time_text

	play_button.text = "PLAY"
	play_button.pressed.connect(_on_play_pressed)
	
	quit_button.text = "EXIT"
	quit_button.pressed.connect(func(): get_tree().quit())

	if OS.has_feature("web"):
		quit_button.hide()

func _on_play_pressed():
	get_tree().change_scene_to_file("res://main.tscn")

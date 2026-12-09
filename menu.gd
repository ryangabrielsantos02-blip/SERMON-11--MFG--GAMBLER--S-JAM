extends Control

func _ready():
	$NormalButton.pressed.connect(start_normal)
	$CrankedButton.pressed.connect(start_cranked)

func _input(event):
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_A:
			start_normal()
		elif event.keycode == KEY_B:
			start_cranked()

func start_normal():
	GameSettings.is_cranked_mode = false
	get_tree().change_scene_to_file("res://main.tscn")

func start_cranked():
	GameSettings.is_cranked_mode = true
	get_tree().change_scene_to_file("res://main.tscn")

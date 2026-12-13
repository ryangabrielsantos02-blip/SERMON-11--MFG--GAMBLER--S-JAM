class_name EndScreen
extends Node
# the win / lose panel. it lives in the scene, this just fills it in and
# tells main when a button was pressed.

signal retry_requested
signal menu_requested

var panel: Control
var title: Label
var stats: Label
var retry_btn: Button
var back_btn: Button


func setup(p_panel: Control, p_title: Label, p_stats: Label, p_retry: Button, p_back: Button) -> void:
	panel = p_panel
	title = p_title
	stats = p_stats
	retry_btn = p_retry
	back_btn = p_back
	panel.visible = false
	retry_btn.pressed.connect(func(): retry_requested.emit())
	back_btn.pressed.connect(func(): menu_requested.emit())


func show_result(won: bool, run_time: float, score: int, best: int) -> void:
	stats.text = "TIME: " + str(snappedf(run_time, 0.1)) + "s\nSCORE: " + str(score) + "\nBEST: " + str(best)
	title.text = "YOU ESCAPED!" if won else "YOU ARE GROUNDED!"
	title.add_theme_color_override("font_color", Color("#fcd116") if won else Color("#ce1126"))
	# wait a bit so mashing space doesn't skip the screen
	await get_tree().create_timer(0.8, true, false, true).timeout
	panel.visible = true
	retry_btn.grab_focus()

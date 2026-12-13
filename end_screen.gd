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


func show_result(sermon_reached: int, survive_time: float, score: int, best_survival: float, escaped: bool = false, run_time: float = 0.0, best_escape: float = -1.0) -> void:
	var lines := ""
	if escaped:
		lines += "ESCAPE TIME: " + _time_text(run_time) + "\n"
	else:
		lines += "SERMON REACHED: " + str(sermon_reached) + " / 11\n"
	if survive_time > 0.0:
		lines += "SURVIVED AT 11: " + _time_text(survive_time) + "\n"
	lines += "SCORE: " + str(score) + "\n"
	lines += "FASTEST ESCAPE: " + _time_text(best_escape) + "\n"
	lines += "LONGEST ENDLESS: " + _time_text(best_survival)
	stats.text = lines
	title.text = "YOU ESCAPED!" if escaped else "YOU ARE GROUNDED!"
	title.add_theme_color_override("font_color", Color("#2ecc71") if escaped else Color("#ce1126"))
	# wait a bit so mashing space doesn't skip the screen
	await get_tree().create_timer(0.8, true, false, true).timeout
	panel.visible = true
	retry_btn.grab_focus()


# -1 means there's no record yet
func _time_text(seconds: float) -> String:
	return "N/A" if seconds < 0.0 else str(snappedf(seconds, 0.1)) + "s"

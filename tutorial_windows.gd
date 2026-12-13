class_name TutorialWindows
extends CanvasLayer

signal briefing_finished

@export var panel_position: Vector2 = Vector2(110, 52)
@export var panel_size: Vector2 = Vector2(420, 256)

var controls_panel: PanelContainer
var tutorial_panel: PanelContainer
var _is_open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func open_briefing() -> void:
	if _is_open:
		return
	_is_open = true
	clear_windows()
	get_tree().paused = true
	var body := "MOVE: WASD\nPARRY GOLDEN HANGER: Right Click / Space\nPAUSE / CONTINUE: Esc"
	controls_panel = _create_styled_panel("CONTROLS", body, "NEXT >", _open_tutorial_window)

func _open_tutorial_window() -> void:
	if is_instance_valid(controls_panel):
		controls_panel.queue_free()
		controls_panel = null

	var tutorial_body := (
		"DODGE: Move to avoid Nanay's incoming tsinelas and hangers.\n"
		+ "PARRY: Time your parry on GOLDEN hangers to counter and push Nanay's Sermon Level toward 11.\n"
		+ "HEAL: Grab heal items to restore hearts\n"
		+ "FINALE: Last 20s at Sermon 11 for a 10s safe exit. Leave or stay!"
	)
	tutorial_panel = _create_styled_panel("HOW TO SURVIVE", tutorial_body, "GOT IT!", _on_confirmed)

func _on_confirmed() -> void:
	if not _is_open:
		return
	_is_open = false
	clear_windows()
	get_tree().paused = false
	briefing_finished.emit()

func clear_windows() -> void:
	if is_instance_valid(controls_panel):
		controls_panel.queue_free()
		controls_panel = null
	if is_instance_valid(tutorial_panel):
		tutorial_panel.queue_free()
		tutorial_panel = null

func _create_styled_panel(
	title_text: String,
	body_text: String,
	btn_text: String,
	on_btn_pressed: Callable
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = panel_position
	panel.size = panel_size
	panel.z_index = 20

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#181110", 0.96)
	style.border_color = Color("#fcd116")
	style.set_border_width_all(3)
	style.set_corner_radius_all(0)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var header := Label.new()
	header.text = title_text
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	header.add_theme_color_override("font_color", Color("#fcd116"))
	vbox.add_child(header)

	var keys_info := Label.new()
	keys_info.text = body_text
	keys_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys_info.add_theme_color_override("font_color", Color("#fff8e7"))
	vbox.add_child(keys_info)

	var btn := Button.new()
	btn.text = btn_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(on_btn_pressed, CONNECT_ONE_SHOT)
	vbox.add_child(btn)

	add_child(panel)
	return panel

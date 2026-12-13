class_name PauseWindow
extends CanvasLayer

signal resume_requested
signal menu_requested

@export var panel_position: Vector2 = Vector2(150, 78)
@export var panel_size: Vector2 = Vector2(340, 180)

var panel: PanelContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_panel()
	hide_window()

func show_window() -> void:
	if is_instance_valid(panel):
		panel.visible = true

func hide_window() -> void:
	if is_instance_valid(panel):
		panel.visible = false

func _input(event: InputEvent) -> void:
	if is_instance_valid(panel) and panel.visible:
		if event.is_action_pressed("ui_cancel") and not event.is_echo():
			get_viewport().set_input_as_handled()
			resume_requested.emit()


func _build_panel() -> void:
	if is_instance_valid(panel):
		panel.queue_free()

	panel = PanelContainer.new()
	panel.position = panel_position
	panel.size = panel_size
	panel.z_index = 25

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#181110", 0.96)
	style.border_color = Color("#fcd116")
	style.set_border_width_all(3)
	style.set_corner_radius_all(0)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var header := Label.new()
	header.text = "PAUSED"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	header.add_theme_color_override("font_color", Color("#fcd116"))
	vbox.add_child(header)

	var sub := Label.new()
	sub.text = "PRESS ESC TO RESUME"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color("#fff8e7"))
	vbox.add_child(sub)

	var continue_btn := _create_button("CONTINUE")
	continue_btn.pressed.connect(func(): resume_requested.emit())
	vbox.add_child(continue_btn)

	var menu_btn := _create_button("BACK TO MENU")
	menu_btn.pressed.connect(func(): menu_requested.emit())
	vbox.add_child(menu_btn)

	add_child(panel)

func _create_button(btn_text: String) -> Button:
	var btn := Button.new()
	btn.text = btn_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_color_override("font_color", Color("#fff8e7"))
	btn.add_theme_color_override("font_hover_color", Color("#fcd116"))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#241917", 1.0)
	normal.border_color = Color("#fcd116")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(0)
	normal.set_content_margin_all(6)
	btn.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate()
	hover.bg_color = Color("#362522", 1.0)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	return btn

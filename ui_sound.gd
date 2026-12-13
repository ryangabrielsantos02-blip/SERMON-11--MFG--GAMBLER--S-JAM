extends Node

# Replace these two paths with your actual audio file paths from the FileSystem dock
const CONFIRM_PATH := "res://audio/Confirm 1.wav"
const CANCEL_PATH := "res://audio/Cancel 1.wav"

const CANCEL_KEYWORDS := ["BACK", "CANCEL", "CLOSE", "EXIT", "QUIT", "NO"]

var _confirm_player: AudioStreamPlayer
var _cancel_player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_confirm_player = AudioStreamPlayer.new()
	if ResourceLoader.exists(CONFIRM_PATH):
		_confirm_player.stream = load(CONFIRM_PATH)
	add_child(_confirm_player)

	_cancel_player = AudioStreamPlayer.new()
	if ResourceLoader.exists(CANCEL_PATH):
		_cancel_player.stream = load(CANCEL_PATH)
	add_child(_cancel_player)

	_connect_buttons_in(get_tree().root)
	get_tree().node_added.connect(_on_node_added)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		play_cancel()

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node)

func _connect_buttons_in(root: Node) -> void:
	for child in root.get_children():
		if child is BaseButton:
			_hook_button(child)
		_connect_buttons_in(child)

func _hook_button(btn: BaseButton) -> void:
	var callback := _on_button_pressed.bind(btn)
	if not btn.pressed.is_connected(callback):
		btn.pressed.connect(callback)

func _on_button_pressed(btn: BaseButton) -> void:
	if _is_cancel_button(btn):
		play_cancel()
	else:
		play_confirm()

func _is_cancel_button(btn: BaseButton) -> bool:
	var check_str := btn.name.to_upper()
	if btn is Button:
		check_str += " " + btn.text.to_upper()

	for kw in CANCEL_KEYWORDS:
		if kw in check_str:
			return true
	return false

func play_confirm() -> void:
	if _confirm_player and _confirm_player.stream:
		_confirm_player.pitch_scale = randf_range(0.97, 1.03)
		_confirm_player.play()

func play_cancel() -> void:
	if _cancel_player and _cancel_player.stream:
		_cancel_player.pitch_scale = randf_range(0.97, 1.03)
		_cancel_player.play()

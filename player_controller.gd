class_name PlayerController
extends Node
# the boy: movement, walk animation, the parry window + shield,
# the flicker after getting hit and the afterimage trail.

const ARENA_MIN := Vector2(322, 42)
const ARENA_MAX := Vector2(598, 318)

var player: Node2D
var sprite: AnimatedSprite2D
var shield
var swing_sound
var state: GameState
var effects: Effects

var invuln_timer: float = 0.0
var is_parrying: bool = false
var parry_timer: float = 0.0
var parry_cooldown: float = 0.0
var afterimage_timer: float = 0.0


func setup(p_player: Node2D, p_sprite: AnimatedSprite2D, p_shield, p_swing_sound, p_state: GameState, p_effects: Effects) -> void:
	player = p_player
	sprite = p_sprite
	shield = p_shield
	swing_sound = p_swing_sound
	state = p_state
	effects = p_effects


# main calls this every frame while the fight is running
func step(delta: float) -> void:
	_update_flicker(delta)
	_move(delta)
	_update_parry(delta)


func start_invuln(seconds: float) -> void:
	invuln_timer = seconds


func _update_flicker(delta: float) -> void:
	if invuln_timer > 0:
		invuln_timer -= delta
		player.visible = Engine.get_frames_drawn() % 6 < 3
	else:
		player.visible = true


func _move(delta: float) -> void:
	var spd := 190.0 + (state.sermon_level * 6.0)
	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	player.position = (player.position + input_dir * spd * delta).clamp(ARENA_MIN, ARENA_MAX)
	_update_animation(input_dir)

	if input_dir != Vector2.ZERO and state.sermon_level >= 7:
		afterimage_timer -= delta
		if afterimage_timer <= 0.0:
			effects.spawn_afterimage(sprite, state.is_cranked())
			afterimage_timer = 0.05 if state.is_cranked() else 0.09


func _update_animation(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		if abs(dir.x) > abs(dir.y):
			sprite.play("walkleft" if dir.x < 0 else "walkright")
		else:
			sprite.play("walkdown" if dir.y > 0 else "walkup")
	else:
		sprite.play("idle")


func _update_parry(delta: float) -> void:
	if parry_cooldown > 0:
		parry_cooldown -= delta
	var parry_pressed := Input.is_action_just_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if parry_pressed and parry_cooldown <= 0 and not is_parrying:
		is_parrying = true
		parry_timer = 0.32 if state.is_cranked() else 0.25
		parry_cooldown = 0.42
		shield.visible = true
		swing_sound.play()
		shield.scale = Vector2(1.25, 1.25)
		create_tween().tween_property(shield, "scale", Vector2.ONE, 0.15)

	if is_parrying:
		parry_timer -= delta
		if parry_timer <= 0:
			is_parrying = false
			shield.visible = false

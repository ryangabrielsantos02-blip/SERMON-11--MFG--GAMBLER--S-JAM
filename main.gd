extends Control
# main scene: the coordinator. it wires the pieces together and resolves hits/parries.
# rules/data -> GameState        attacks -> AttackPatterns     visuals -> Effects
# boy -> PlayerController        nanay's lines -> NanayDialogue
# hearts/labels -> Hud           win/lose panel -> EndScreen
# briefing -> TutorialWindows    pause -> PauseWindow

@onready var background = $Background
@onready var arena_box = $ArenaBox
@onready var nanay_box = $NanayBox
@onready var player = $Player
@onready var camera = $Camera2D
@onready var tutorial_windows = $TutorialWindows

@onready var swing_sound = $SwingSound
@onready var parry_sound = $ParrySound
@onready var hurt_sound = $HurtSound
@onready var heal_sound = $HealSound
@onready var win_sound = $WinSound
@onready var bgm_player = $BGMPlayer

var bgm_phase1 = preload("res://audio/battle1.ogg")
var bgm_phase2 = preload("res://audio/battle2.ogg")
var bgm_phase3 = preload("res://audio/battle3.ogg")

var state := GameState.new()
var effects: Effects
var patterns: AttackPatterns
var pause_window: PauseWindow
var dialogue: NanayDialogue
var hud: Hud
var end_screen: EndScreen
var controller: PlayerController

var shake_timer: float = 0.0
var hitstop_timer: float = 0.0
var spark_timer: float = 0.0
var spawn_timer: float = 0.8

# the exit door (opens at sermon 11 after GameState.ESCAPE_TIME)
const DOOR_RECT := Rect2(574, 150, 26, 60)
const DOOR_HOLD_TIME := 0.8      # stand in it this long, so you can't leave by accident
const ESCAPE_BONUS := 1100
const DOOR_OPEN_TIME := 10.0      # seconds to decide before the door is gone
var door_closed: bool = false
var last_count: int = 0
const CHATTER_DELAY := 5.0       # seconds between her endless mode lines
var chatter_timer: float = CHATTER_DELAY
var overdrive_announced: bool = false
var door: Node2D
var door_fill: ColorRect
var door_hold: float = 0.0


func _ready():
	get_tree().paused = false
	Engine.time_scale = 1.0

	effects = Effects.new()
	add_child(effects)
	effects.setup(self, camera, arena_box)

	patterns = AttackPatterns.new()
	add_child(patterns)
	patterns.setup(self, state, player)

	pause_window = PauseWindow.new()
	add_child(pause_window)
	pause_window.resume_requested.connect(set_paused.bind(false))
	pause_window.menu_requested.connect(exit_to_menu)

	dialogue = NanayDialogue.new()
	add_child(dialogue)
	# NanayVoice is optional, the game still runs without it
	dialogue.setup($DialogueBox/DialogueLabel, get_node_or_null("NanayVoice"), state)

	hud = Hud.new()
	add_child(hud)
	hud.setup(state, nanay_box, get_node_or_null("PlayerHearts"), $NanayHPLabel, $HudStatsLabel)

	end_screen = EndScreen.new()
	add_child(end_screen)
	end_screen.setup($EndPanel, $EndPanel/VBox/EndTitle, $EndPanel/VBox/EndStats, $EndPanel/VBox/Buttons/RetryButton, $EndPanel/VBox/Buttons/BackButton)
	end_screen.retry_requested.connect(func():
		Engine.set_meta("skip_controls", true)
		get_tree().reload_current_scene()
	)
	end_screen.menu_requested.connect(exit_to_menu)

	controller = PlayerController.new()
	add_child(controller)
	controller.setup(player, $Player/PlayerSprite, $Player/ParryShield, swing_sound, state, effects)

	if GameSettings.is_cranked_mode:
		state.sermon_level = 11
		trigger_cranked_to_11(false)

	update_ui()

	# retry = no need to read the controls again
	if Engine.get_meta("skip_controls", false):
		state.showing_controls = false
		play_start_countdown()
	else:
		start_briefing_flow()

func exit_to_menu() -> void:
	Engine.set_meta("skip_controls", false)
	get_tree().paused = false
	state.battle_started = false
	if is_instance_valid(patterns):
		patterns.is_busy = false
		patterns.set_process(false)
		patterns.set_physics_process(false)
		patterns.queue_free()
	get_tree().change_scene_to_file("res://menu.tscn")

func start_briefing_flow() -> void:
	state.showing_controls = true
	if not tutorial_windows.briefing_finished.is_connected(_on_briefing_finished):
		tutorial_windows.briefing_finished.connect(_on_briefing_finished, CONNECT_ONE_SHOT)
	tutorial_windows.open_briefing()

func _on_briefing_finished() -> void:
	if state.is_game_over:
		return
	state.showing_controls = false
	play_start_countdown()

func _unhandled_input(event: InputEvent) -> void:
	if state.is_game_over or state.showing_controls:
		return
	if state.battle_started and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		set_paused(not get_tree().paused)

func set_paused(paused_state: bool) -> void:
	if state.is_game_over or not state.battle_started:
		return
	get_tree().paused = paused_state
	if is_instance_valid(pause_window):
		if paused_state:
			pause_window.show_window()
		else:
			pause_window.hide_window()

func add_score(points: int) -> void:
	state.add_score(points)
	update_hud()

func play_start_countdown() -> void:
	state.battle_started = false
	state.reset_timers()
	var start_msg := "CRANKED TO 11!" if state.is_cranked() else "SERMON START!"
	for count_text in ["3...", "2...", "1...", start_msg]:
		if state.is_game_over:
			return
		var col := Color("#ce1126") if (state.is_cranked() and count_text == start_msg) else Color("#fcd116")
		effects.spawn_center_callout(count_text, col, 0.55)
		await get_tree().create_timer(0.55).timeout
	if not state.is_game_over:
		# battle actually starts here
		state.reset_timers()
		state.battle_started = true
		update_ui()

func _process(delta):
	if state.is_game_over or state.showing_controls:
		return
	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		return

	if state.battle_started:
		state.tick(delta)
		update_hud()

	# camera shake: softer in the final phase, it was getting dizzy
	if shake_timer > 0:
		shake_timer -= delta
		var shake_amp := 2.0 if state.is_cranked() else 5.0
		camera.offset = Vector2(randf_range(-shake_amp, shake_amp), randf_range(-shake_amp, shake_amp))
	elif state.is_cranked():
		var amp := lerpf(0.4, 1.2, state.get_cranked_ramp())
		camera.offset = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
	else:
		camera.offset = Vector2.ZERO

	controller.step(delta)

	if state.is_cranked():
		spark_timer -= delta
		if spark_timer <= 0.0:
			effects.spawn_burst(Hud.NANAY_BASE_POS + Vector2(randf_range(10, 240), randf_range(10, 140)), Color("#fcd116"), 7)
			spark_timer = 0.20

	if state.battle_started and not state.truce and not patterns.is_busy and patterns.count_active_projectiles() == 0:
		spawn_timer -= delta
		if spawn_timer <= 0:
			patterns.run_next_pattern()
			spawn_timer = state.get_spawn_delay()

	check_projectile_hits()
	check_exit_door(delta)
	update_chatter(delta)

# once the door is gone, she keeps going with new lines
func update_chatter(delta: float) -> void:
	if state.is_game_over or not state.battle_started or not door_closed:
		return
	if state.is_overdrive() and not overdrive_announced:
		overdrive_announced = true
		effects.spawn_center_callout("NO MERCY!!", Color("#ce1126"), 1.2)
		dialogue.say("THAT'S IT! I'M CALLING YOUR FATHER!")
		chatter_timer = CHATTER_DELAY
	chatter_timer -= delta
	if chatter_timer <= 0.0:
		dialogue.say_endless()
		chatter_timer = CHATTER_DELAY

func check_exit_door(delta: float) -> void:
	if state.is_game_over or not state.battle_started or not state.is_exit_open() or door_closed:
		return
	if door == null:
		open_exit_door()

	var time_left := GameState.ESCAPE_TIME + DOOR_OPEN_TIME - state.survive_time
	# don't slam it on someone who is already leaving
	if time_left <= 0.0 and not DOOR_RECT.has_point(player.position):
		close_exit_door()
		return
	# 3, 2, 1 in the middle of the screen, door blinking with it
	var count := ceili(time_left)
	if count >= 1 and count <= 3 and count != last_count:
		last_count = count
		effects.spawn_center_callout(str(count), Color("#ce1126"), 0.9)
	door.visible = time_left > 3.0 or int(time_left * 8.0) % 2 == 0

	if DOOR_RECT.has_point(player.position):
		door_hold += delta
	else:
		door_hold = 0.0

	var ratio := clampf(door_hold / DOOR_HOLD_TIME, 0.0, 1.0)
	door_fill.size.y = DOOR_RECT.size.y * ratio
	door_fill.position.y = DOOR_RECT.end.y - door_fill.size.y

	if door_hold >= DOOR_HOLD_TIME:
		add_score(ESCAPE_BONUS)
		end_run(true)

# wipes the incoming attacks so the player can choose in peace
func start_truce() -> void:
	state.truce = true
	for c in get_children():
		if c is Area2D and c.item_type != "heal" and not c.is_reflected:
			effects.spawn_burst(c.position, Color("#fff8e7"), 6)
			c.queue_free()

func open_exit_door() -> void:
	start_truce()
	door = Node2D.new()
	add_child(door)
	move_child(door, player.get_index())  # behind the boy

	door.add_child(_door_rect(DOOR_RECT.grow(3), Color("#fcd116")))
	door.add_child(_door_rect(DOOR_RECT, Color("#181110")))
	door_fill = _door_rect(Rect2(DOOR_RECT.position.x, DOOR_RECT.end.y, DOOR_RECT.size.x, 0), Color("#2ecc71"))
	door.add_child(door_fill)

	var lbl := Label.new()
	lbl.text = "EXIT"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size = Vector2(60, 20)
	lbl.position = Vector2(DOOR_RECT.get_center().x - 30.0, DOOR_RECT.position.y - 24.0)
	lbl.add_theme_color_override("font_color", Color("#2ecc71"))
	door.add_child(lbl)

	effects.spawn_center_callout("DOOR IS OPEN!", Color("#2ecc71"), 1.2)
	dialogue.say("AND WHERE DO YOU THINK YOU'RE GOING?!")

func close_exit_door() -> void:
	door_closed = true
	state.truce = false
	spawn_timer = 1.0  # a short breather before the attacks return
	door_hold = 0.0
	door.queue_free()
	dialogue.say("GOOD. NOW LISTEN TO ME!")

func _door_rect(area: Rect2, col: Color) -> ColorRect:
	var box := ColorRect.new()
	box.position = area.position
	box.size = area.size
	box.color = col
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box

func check_projectile_hits():
	for c in get_children():
		if c is Area2D:
			if c.is_reflected:
				if c.position.x <= 265.0:
					effects.spawn_burst(c.position, Color("#fcd116"), 14)
					hud.recoil_nanay()
					add_score(75)
					effects.spawn_text("+75 HIT!", Vector2(240, c.position.y - 12), Color("#fcd116"))
					c.queue_free()
				continue
			if c.position.distance_to(player.position) < 20.0:
				if c.item_type == "heal":
					c.queue_free()
					heal_sound.play()
					effects.spawn_burst(player.position, Color("#2ecc71"))
					if state.heal():
						add_score(50)
						update_ui()
						effects.spawn_text("+1 HP! +50", player.position + Vector2(0, -16), Color("#2ecc71"))
					else:
						add_score(75)
						effects.spawn_text("FULL HP! +75", player.position + Vector2(0, -16), Color("#2ecc71"))
				elif controller.is_parrying and c.item_type == "parry":
					on_parry_success(c)
				elif controller.invuln_timer <= 0.0:
					c.queue_free()
					var lost_streak := state.parry_streak >= 2
					state.take_hit()
					controller.start_invuln(1.0)
					hitstop_timer = 0.07
					shake_timer = 0.18
					hurt_sound.play()
					effects.spawn_burst(player.position, Color("#ce1126"))
					effects.flash_arena(Color(1.8, 0.5, 0.5))
					effects.spawn_text("STREAK LOST!" if lost_streak else "ARAY! -1 HP", player.position + Vector2(0, -18), Color("#ce1126"))
					update_ui()
					dialogue.flash_hit("SAPUL KA! (" + str(state.player_hp) + " HP LEFT)")
					if state.is_dead():
						trigger_game_over()

func on_parry_success(c) -> void:
	c.is_reflected = true
	c.direction = (Vector2(155, 105) - c.position).normalized()
	c.speed = 480.0
	hitstop_timer = 0.05
	shake_timer = 0.16
	state.parry_streak += 1
	add_score(100 + (state.parry_streak * 25))
	parry_sound.pitch_scale = 1.0 + (state.parry_streak * 0.06)
	effects.trigger_juice_effect(1.08, 0.35, 0.16)
	parry_sound.play()
	effects.spawn_burst(player.position, Color("#fcd116"))
	effects.spawn_shockwave(player.position)
	effects.flash_arena(Color(1.5, 1.5, 1.5))
	effects.spawn_text("COUNTER!", player.position + Vector2(0, -18), Color("#fcd116"))

	var streak := state.parry_streak
	if streak == 11:
		effects.spawn_center_callout("11x CRANKED!!", Color("#ce1126"), 0.85)
		effects.spawn_text("CRANKED 11x STREAK!!", player.position + Vector2(0, -34), Color("#ce1126"))
	elif streak >= 3 and streak % 3 == 0:
		effects.spawn_center_callout(str(streak) + "x STREAK!", Color("#fcd116"), 0.65)
		effects.spawn_text(str(streak) + "x STREAK!", player.position + Vector2(0, -34), Color("#fff8e7"))
	elif streak >= 2:
		effects.spawn_text(str(streak) + "x STREAK!", player.position + Vector2(0, -34), Color("#fff8e7"))

	if state.level_up():
		update_ui()
		if state.is_cranked():
			trigger_cranked_to_11(true)
		else:
			dialogue.say_sermon()
	else:
		dialogue.say_golden_counter_once()

func trigger_cranked_to_11(show_banner: bool = true):
	state.start_cranked_timer()
	background.color = Color("#360b0b")

	dialogue.say("SERMON LEVEL 11!! SURVIVE AS LONG AS YOU CAN!!", 0.6, show_banner)
	if show_banner:
		effects.spawn_center_callout("CRANKED TO 11!!", Color("#ce1126"), 0.85)

func update_hud() -> void:
	hud.update_text()

# hearts, labels, nanay's animation + the music for this level
func update_ui():
	hud.refresh()

	var target_bgm = bgm_phase1
	if state.sermon_level >= 11:
		target_bgm = bgm_phase3
	elif state.sermon_level >= 6:
		target_bgm = bgm_phase2

	if not state.is_game_over and bgm_player and bgm_player.stream != target_bgm:
		bgm_player.stream = target_bgm
		bgm_player.play()

func trigger_game_over():
	end_run(false)

# the run is over, either grounded or out the door
func end_run(escaped: bool) -> void:
	if state.is_game_over:
		return
	state.is_game_over = true
	patterns.is_busy = false
	state.battle_started = false
	get_tree().paused = false
	if is_instance_valid(pause_window):
		pause_window.hide_window()
	Engine.time_scale = 1.0
	camera.offset = Vector2.ZERO
	player.visible = true

	if state.score > GameSettings.best_score:
		GameSettings.best_score = state.score
	if escaped and (GameSettings.best_escape_time < 0.0 or state.run_time < GameSettings.best_escape_time):
		GameSettings.best_escape_time = state.run_time
	# best_clear_time now holds the longest survival at sermon 11 (-1 = none yet)
	if state.survive_time > 0.0 and state.survive_time > GameSettings.best_clear_time:
		GameSettings.best_clear_time = state.survive_time

	if bgm_player: bgm_player.stop()
	for c in get_children():
		if c is Area2D: c.queue_free()

	if escaped:
		win_sound.play()
		dialogue.say("HOY!! COME BACK HERE!!", 0.0, false)
	else:
		dialogue.say("YOU ARE GROUNDED!", 0.0, false)
	end_screen.show_result(state.sermon_level, state.survive_time, state.score, GameSettings.best_clear_time, escaped, state.run_time, GameSettings.best_escape_time)

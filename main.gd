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
		if state.tick(delta):
			trigger_end_game(true)
			return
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

	if state.battle_started and not patterns.is_busy and patterns.count_active_projectiles() == 0:
		spawn_timer -= delta
		if spawn_timer <= 0:
			patterns.run_next_pattern()
			spawn_timer = state.get_spawn_delay()

	check_projectile_hits()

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
						trigger_end_game(false)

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

	dialogue.say("SERMON LEVEL 11!! SURVIVE FOR " + str(int(GameState.CRANKED_SURVIVAL_TIME)) + " SECONDS!!", 0.6, show_banner)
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

func trigger_end_game(won: bool):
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

	if won and state.run_time > 0.0:
		if GameSettings.best_clear_time < 0.0 or state.run_time < GameSettings.best_clear_time:
			GameSettings.best_clear_time = state.run_time

	if bgm_player: bgm_player.stop()
	for c in get_children():
		if c is Area2D: c.queue_free()

	if won:
		effects.trigger_juice_effect(1.22, 0.15, 0.65)
		win_sound.play()
		background.color = Color("#0d2618")
		hud.reset_nanay_tint()
		effects.spawn_burst(player.position, Color("#fcd116"), 28)
		dialogue.say("SUCCESSFULLY ESCAPED FROM NANAY'S SERMON!", 0.0, false)
	else:
		dialogue.say("YOU ARE GROUNDED!", 0.0, false)

	end_screen.show_result(won, state.run_time, state.score, GameSettings.best_score)

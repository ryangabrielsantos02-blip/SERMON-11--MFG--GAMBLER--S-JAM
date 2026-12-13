extends Control
# main scene: wires everything together.
# rules/data -> GameState, attacks -> AttackPatterns, visuals -> Effects, briefing -> TutorialWindows, pause -> PauseWindow

@onready var background = $Background
@onready var arena_box = $ArenaBox
@onready var nanay_box = $NanayBox
@onready var player = $Player
@onready var parry_shield = $Player/ParryShield
@onready var dialogue_label = $DialogueBox/DialogueLabel
@onready var nanay_hp_label = $NanayHPLabel
@onready var camera = $Camera2D
@onready var hud_stats_label = $HudStatsLabel
@onready var end_panel = $EndPanel
@onready var end_title = $EndPanel/VBox/EndTitle
@onready var end_stats = $EndPanel/VBox/EndStats
@onready var retry_btn = $EndPanel/VBox/Buttons/RetryButton
@onready var tutorial_windows = $TutorialWindows
@onready var back_btn = $EndPanel/VBox/Buttons/BackButton

@onready var swing_sound = $SwingSound
@onready var parry_sound = $ParrySound
@onready var hurt_sound = $HurtSound
@onready var heal_sound = $HealSound
@onready var win_sound = $WinSound
@onready var bgm_player = $BGMPlayer
@onready var nanay_voice = get_node_or_null("NanayVoice")


var bgm_phase1 = preload("res://audio/battle1.ogg")
var bgm_phase2 = preload("res://audio/battle2.ogg")
var bgm_phase3 = preload("res://audio/battle3.ogg")

const ARENA_MIN = Vector2(322, 42)
const ARENA_MAX = Vector2(598, 318)
const NANAY_BASE_POS = Vector2(30, 30)
const NANAY_BASE_SCALE := Vector2(1.281, 1.305)

var state := GameState.new()
var effects: Effects
var patterns: AttackPatterns
var pause_window: PauseWindow
var _dialogue_tween: Tween

var invuln_timer: float = 0.0
var shake_timer: float = 0.0
var hitstop_timer: float = 0.0
var afterimage_timer: float = 0.0
var spark_timer: float = 0.0
var is_parrying: bool = false
var parry_timer: float = 0.0
var parry_cooldown: float = 0.0
var spawn_timer: float = 0.8

var sermons = [

	"STILL ON THAT COMPUTER?! The plates miss you na!",
	"DO YOU KNOW WHAT TIME IT IS?! Even the rooster is confused!",
	"IF I SEE THAT ONE MORE TIME, it's going on a vacation!",
	"YOU DID EVERYTHING EXCEPT WHAT I ASKED today!",
	"DON'T GIVE ME THAT ATTITUDE! I'm still the boss here ha!",
	"ZERO CHORES DONE, 100% SCREEN TIME! Unbelievable!"
	
]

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

	# end screen lives in the scene, just keep it hidden for now
	end_panel.visible = false
	retry_btn.pressed.connect(func():
		Engine.set_meta("skip_controls", true)
		get_tree().reload_current_scene()
	)
	back_btn.pressed.connect(exit_to_menu)

	$NanayBox/NanaySprite.scale = NANAY_BASE_SCALE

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

	if shake_timer > 0:
		shake_timer -= delta
		camera.offset = Vector2(randf_range(-5, 5), randf_range(-5, 5))
	elif state.is_cranked():
		var amp := lerpf(0.4, 1.2, state.get_cranked_ramp())
		camera.offset = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
	else:
		camera.offset = Vector2.ZERO

	if invuln_timer > 0:
		invuln_timer -= delta
		player.visible = Engine.get_frames_drawn() % 6 < 3
	else:
		player.visible = true

	var spd = 190.0 + (state.sermon_level * 6.0)
	var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	player.position = (player.position + input_dir * spd * delta).clamp(ARENA_MIN, ARENA_MAX)
	update_player_animation(input_dir)

	if input_dir != Vector2.ZERO and state.sermon_level >= 7:
		afterimage_timer -= delta
		if afterimage_timer <= 0.0:
			effects.spawn_afterimage($Player/PlayerSprite, state.is_cranked())
			afterimage_timer = 0.05 if state.is_cranked() else 0.09

	if state.is_cranked():
		spark_timer -= delta
		if spark_timer <= 0.0:
			effects.spawn_burst(NANAY_BASE_POS + Vector2(randf_range(10, 240), randf_range(10, 140)), Color("#fcd116"), 7)
			spark_timer = 0.20

	if parry_cooldown > 0:
		parry_cooldown -= delta
	var parry_pressed := Input.is_action_just_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if parry_pressed and parry_cooldown <= 0 and not is_parrying:
		is_parrying = true
		parry_timer = 0.32 if state.is_cranked() else 0.25
		parry_cooldown = 0.42
		parry_shield.visible = true
		swing_sound.play()
		parry_shield.scale = Vector2(1.25, 1.25)
		create_tween().tween_property(parry_shield, "scale", Vector2.ONE, 0.15)

	if is_parrying:
		parry_timer -= delta
		if parry_timer <= 0:
			is_parrying = false
			parry_shield.visible = false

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
					recoil_nanay()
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
						show_sermon_text("SARAP! +1 HP (CANDY)!", 0.35)
					else:
						add_score(75)
						effects.spawn_text("FULL HP! +75", player.position + Vector2(0, -16), Color("#2ecc71"))
				elif is_parrying and c.item_type == "parry":
					on_parry_success(c)
				elif invuln_timer <= 0.0:
					c.queue_free()
					var lost_streak := state.parry_streak >= 2
					state.take_hit()
					invuln_timer = 1.0
					hitstop_timer = 0.07
					shake_timer = 0.25
					hurt_sound.play()
					effects.spawn_burst(player.position, Color("#ce1126"))
					effects.flash_arena(Color(1.8, 0.5, 0.5))
					effects.spawn_text("STREAK LOST!" if lost_streak else "ARAY! -1 HP", player.position + Vector2(0, -18), Color("#ce1126"))
					update_ui()
					show_sermon_text("SAPUL KA! (" + str(state.player_hp) + " HP LEFT)", 0.35)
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
			show_sermon_text(sermons.pick_random(), 0.55)
	else:
		show_sermon_text("GOLDEN COUNTER! SURVIVE THE 20s TIMER!", 0.45)

func recoil_nanay():
	nanay_box.position = NANAY_BASE_POS + Vector2(-12, 0)
	nanay_box.modulate = Color(2.0, 2.0, 2.0)
	var t = create_tween()
	t.set_parallel(true)
	t.tween_property(nanay_box, "position", NANAY_BASE_POS, 0.2)
	t.tween_property(nanay_box, "modulate", Color.WHITE, 0.2)

func trigger_cranked_to_11(show_banner: bool = true):
	state.start_cranked_timer()
	background.color = Color("#360b0b")

	show_sermon_text("SERMON LEVEL 11!! SURVIVE FOR " + str(int(GameState.CRANKED_SURVIVAL_TIME)) + " SECONDS!!", 0.6)
	if show_banner:
		effects.spawn_center_callout("CRANKED TO 11!!", Color("#ce1126"), 0.85)

# hud text: sermon, score and the timer
func update_hud() -> void:
	var line := "SERMON: " + str(state.sermon_level) + " / 11   SCORE: " + str(state.score) + "   "
	if state.is_cranked():
		line += "SURVIVE: " + str(snappedf(state.cranked_timer, 0.1)) + "s"
		hud_stats_label.add_theme_color_override("font_color", Color("#ce1126"))
	else:
		line += "TIME: " + str(snappedf(state.run_time, 0.1)) + "s"
		hud_stats_label.add_theme_color_override("font_color", Color("#fff8e7"))
	hud_stats_label.text = line

func update_ui():
	if has_node("PlayerHearts"):
		var slots = $PlayerHearts.get_children()
		for i in range(slots.size()):
			var heart_anim: AnimatedSprite2D = slots[i].get_child(0)
			if i < state.player_hp:
				heart_anim.play("full")
			else:
				heart_anim.play("empty")

	nanay_hp_label.text = "SERMON LEVEL: " + str(state.sermon_level) + " / 11"
	update_hud()

	# which bgm + nanay animation for this level
	var target_bgm = bgm_phase1
	var target_anim := "phase1"

	if state.sermon_level >= 11:
		target_bgm = bgm_phase3
		target_anim = "phase3"
	elif state.sermon_level >= 6:
		target_bgm = bgm_phase2
		target_anim = "phase2"

	if has_node("NanayBox/NanaySprite"):
		var nanay_sprite: AnimatedSprite2D = $NanayBox/NanaySprite
		if nanay_sprite.animation != target_anim:
			nanay_sprite.play(target_anim)
			# quick bounce on phase change, then back to normal size
			nanay_sprite.scale = NANAY_BASE_SCALE * 1.06
			create_tween().tween_property(nanay_sprite, "scale", NANAY_BASE_SCALE, 0.2).set_trans(Tween.TRANS_BACK)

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

	var time_str := str(snappedf(state.run_time, 0.1)) + "s"
	end_stats.text = "TIME: " + time_str + "\nSCORE: " + str(state.score) + "\nBEST: " + str(GameSettings.best_score)
	if won:
		effects.trigger_juice_effect(1.22, 0.15, 0.65)
		win_sound.play()
		background.color = Color("#0d2618")
		nanay_box.modulate = Color.WHITE
		effects.spawn_burst(player.position, Color("#fcd116"), 28)
		show_sermon_text("SUCCESSFULLY ESCAPED FROM NANAY'S SERMON!", 0.65)
		end_title.text = "YOU ESCAPED!"
		end_title.add_theme_color_override("font_color", Color("#fcd116"))
	else:
		show_sermon_text("YOU ARE GROUNDED!", 0.45)
		end_title.text = "YOU ARE GROUNDED!"
		end_title.add_theme_color_override("font_color", Color("#ce1126"))

	# wait a bit so mashing space doesn't skip the screen
	await get_tree().create_timer(0.8, true, false, true).timeout
	end_panel.visible = true
	retry_btn.grab_focus()

func update_player_animation(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		if abs(dir.x) > abs(dir.y):
			$Player/PlayerSprite.play("walkleft" if dir.x < 0 else "walkright")
		else:
			$Player/PlayerSprite.play("walkdown" if dir.y > 0 else "walkup")
	else:
		$Player/PlayerSprite.play("idle")

func show_sermon_text(msg: String, duration: float = 0.55) -> void:
	dialogue_label.text = msg
	dialogue_label.visible_characters = 0
	if is_instance_valid(_dialogue_tween):
		_dialogue_tween.kill()

	var total_chars := msg.length()
	if total_chars == 0:
		return

	_dialogue_tween = create_tween()
	_dialogue_tween.tween_method(func(count: int):
		if count > dialogue_label.visible_characters:
			dialogue_label.visible_characters = count
			var ch := msg[count - 1]
			if nanay_voice and ch != " " and count % 2 == 0:
				nanay_voice.pitch_scale = randf_range(0.95, 1.12)
				nanay_voice.play()
	, 0, total_chars, duration)

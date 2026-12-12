extends Control

@onready var background = $Background
@onready var arena_box = $ArenaBox
@onready var nanay_box = $NanayBox
@onready var player = $Player
@onready var parry_shield = $Player/ParryShield
@onready var dialogue_label = $DialogueBox/DialogueLabel
@onready var player_hp_label = $PlayerHPLabel
@onready var nanay_hp_label = $NanayHPLabel
@onready var camera = $Camera2D
@onready var hud_stats_label = $HudStatsLabel
@onready var end_panel = $EndPanel
@onready var end_title = $EndPanel/VBox/EndTitle
@onready var end_stats = $EndPanel/VBox/EndStats
@onready var retry_btn = $EndPanel/VBox/Buttons/RetryButton
@onready var back_btn = $EndPanel/VBox/Buttons/BackButton

@onready var swing_sound = $SwingSound
@onready var parry_sound = $ParrySound
@onready var hurt_sound = $HurtSound
@onready var heal_sound = $HealSound
@onready var win_sound = $WinSound
@onready var bgm_player = $BGMPlayer

var bgm_phase1 = preload("res://audio/battle1.ogg")
var bgm_phase2 = preload("res://audio/battle2.ogg")
var bgm_phase3 = preload("res://audio/battle3.ogg")
var projectile_scene = preload("res://projectile.tscn")

const ARENA_MIN = Vector2(322, 42)
const ARENA_MAX = Vector2(598, 318)
const NANAY_BASE_POS = Vector2(30, 30)
const NANAY_BASE_SCALE := Vector2(1.281, 1.305)
const CRANKED_SURVIVAL_TIME := 20.0

var player_hp: int = 5
var sermon_level: int = 1
var parry_streak: int = 0
var score: int = 0
var run_time: float = 0.0
var cranked_score_tick: float = 0.0
var is_game_over: bool = false
var showing_controls: bool = true
var battle_started: bool = false
var invuln_timer: float = 0.0
var shake_timer: float = 0.0
var hitstop_timer: float = 0.0
var afterimage_timer: float = 0.0
var spark_timer: float = 0.0
var is_parrying: bool = false
var parry_timer: float = 0.0
var parry_cooldown: float = 0.0
var spawn_timer: float = 0.8
var is_pattern_busy: bool = false
var cranked_timer: float = CRANKED_SURVIVAL_TIME
var pattern_queue: Array[int] = []
var last_pattern: int = -1

var controls_panel: PanelContainer = null
var pause_panel: PanelContainer = null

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

	# End screen (built in the scene, hidden until the game ends)
	end_panel.visible = false
	retry_btn.pressed.connect(func():
		Engine.set_meta("skip_controls", true)
		get_tree().reload_current_scene()
	)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://menu.tscn"))

	$NanayBox/NanaySprite.scale = NANAY_BASE_SCALE

	if GameSettings.is_cranked_mode:
		sermon_level = 11
		trigger_cranked_to_11(false)

	build_controls_window()
	build_pause_overlay()
	update_ui()

	# Try Again skips the controls popup and goes straight to the countdown
	if Engine.get_meta("skip_controls", false):
		_on_controls_confirmed()

func build_controls_window() -> void:
	if is_instance_valid(controls_panel):
		controls_panel.queue_free()
	controls_panel = PanelContainer.new()
	controls_panel.position = Vector2(110, 68)
	controls_panel.size = Vector2(420, 224)
	controls_panel.z_index = 20

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#181110", 0.96)
	style.border_color = Color("#fcd116")
	style.set_border_width_all(3)
	style.set_corner_radius_all(0)
	style.set_content_margin_all(14)
	controls_panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	controls_panel.add_child(vbox)

	var header := Label.new()
	header.text = "CONTROLS"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	header.add_theme_color_override("font_color", Color("#fcd116"))
	vbox.add_child(header)

	var keys_info := Label.new()
	keys_info.text = "MOVE: WASD\nPARRY GOLDEN HANGER: Right Click / Space\nPAUSE / CONTINUE: Esc"
	keys_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_info.add_theme_color_override("font_color", Color("#fff8e7"))
	vbox.add_child(keys_info)

	var got_it_btn := Button.new()
	got_it_btn.text = "GOT IT!"
	got_it_btn.pressed.connect(_on_controls_confirmed)
	vbox.add_child(got_it_btn)

	add_child(controls_panel)

func build_pause_overlay() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.visible = false
	pause_panel.position = Vector2(160, 95)
	pause_panel.size = Vector2(320, 170)
	pause_panel.z_index = 25

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	pause_panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "PAUSED"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	vbox.add_child(lbl)

	var continue_btn := Button.new()
	continue_btn.text = "CONTINUE"
	continue_btn.pressed.connect(set_paused.bind(false))
	vbox.add_child(continue_btn)

	var menu_btn := Button.new()
	menu_btn.text = "BACK TO MENU"
	menu_btn.pressed.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://menu.tscn")
	)
	vbox.add_child(menu_btn)

	add_child(pause_panel)

func _on_controls_confirmed() -> void:
	if not showing_controls or is_game_over:
		return
	showing_controls = false
	if is_instance_valid(controls_panel):
		controls_panel.queue_free()
	play_start_countdown()

func _unhandled_input(event: InputEvent) -> void:
	if is_game_over:
		return
	if showing_controls and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_controls_confirmed()
		return
	if battle_started and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		set_paused(not get_tree().paused)

func set_paused(paused_state: bool) -> void:
	if is_game_over or not battle_started:
		return
	get_tree().paused = paused_state
	if is_instance_valid(pause_panel):
		pause_panel.visible = paused_state

func add_score(points: int) -> void:
	score += max(0, points)
	update_ui()

func play_start_countdown() -> void:
	battle_started = false
	run_time = 0.0
	cranked_timer = CRANKED_SURVIVAL_TIME
	var start_msg := "CRANKED TO 11!" if sermon_level == 11 else "SERMON START!"
	for count_text in ["3...", "2...", "1...", start_msg]:
		if is_game_over:
			return
		var col := Color("#ce1126") if (sermon_level == 11 and count_text == start_msg) else Color("#fcd116")
		spawn_center_callout(count_text, col, 0.55)
		await get_tree().create_timer(0.55).timeout
	if not is_game_over:
		# Timers start right here as the signal that active gameplay begins
		run_time = 0.0
		cranked_timer = CRANKED_SURVIVAL_TIME
		battle_started = true
		update_ui()

func spawn_center_callout(msg: String, col: Color = Color("#fcd116"), duration: float = 0.75) -> void:
	var lbl := Label.new()
	lbl.text = msg
	lbl.modulate = col
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 60)
	lbl.size = Vector2(440, 72)
	lbl.position = Vector2(100, 144)
	lbl.z_index = 12
	add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 12.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(lbl.queue_free)

func get_phase_index() -> int:
	if sermon_level <= 5:
		return 1
	elif sermon_level <= 10:
		return 2
	return 3

func get_telegraph_duration() -> float:
	match get_phase_index():
		1: return 0.60
		2: return 0.48
		_: return 0.36

func get_base_projectile_speed() -> float:
	match get_phase_index():
		1: return 135.0 + (sermon_level * 8.0)
		2: return 185.0 + ((sermon_level - 5) * 11.0)
		_: return 255.0 + (CRANKED_SURVIVAL_TIME - cranked_timer) * 4.0

func _process(delta):
	if is_game_over or showing_controls:
		return
	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		return

	if battle_started:
		run_time += delta
		if sermon_level == 11:
			cranked_timer = max(0.0, cranked_timer - delta)
			cranked_score_tick += delta
			if cranked_score_tick >= 1.0:
				cranked_score_tick -= 1.0
				score += 20
			update_ui()
			if cranked_timer <= 0.0:
				score += 500
				trigger_end_game(true)
				return

	if shake_timer > 0:
		shake_timer -= delta
		camera.offset = Vector2(randf_range(-5, 5), randf_range(-5, 5))
	elif sermon_level == 11:
		camera.offset = Vector2(randf_range(-2.5, 2.5), randf_range(-2.5, 2.5))
	else:
		camera.offset = Vector2.ZERO

	if invuln_timer > 0:
		invuln_timer -= delta
		player.visible = Engine.get_frames_drawn() % 6 < 3
	else:
		player.visible = true

	var spd = 190.0 + (sermon_level * 6.0)
	var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	player.position = (player.position + input_dir * spd * delta).clamp(ARENA_MIN, ARENA_MAX)
	update_player_animation(input_dir)

	if input_dir != Vector2.ZERO and sermon_level >= 7:
		afterimage_timer -= delta
		if afterimage_timer <= 0.0:
			spawn_afterimage()
			afterimage_timer = 0.05 if sermon_level == 11 else 0.09

	if sermon_level == 11:
		spark_timer -= delta
		if spark_timer <= 0.0:
			spawn_burst(NANAY_BASE_POS + Vector2(randf_range(10, 240), randf_range(10, 140)), Color("#fcd116"), 7)
			spark_timer = 0.20

	if parry_cooldown > 0:
		parry_cooldown -= delta
	var parry_pressed := Input.is_action_just_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if parry_pressed and parry_cooldown <= 0 and not is_parrying:
		is_parrying = true
		parry_timer = 0.32 if sermon_level == 11 else 0.25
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

	if battle_started and not is_pattern_busy and count_active_projectiles() == 0:
		spawn_timer -= delta
		if spawn_timer <= 0:
			run_next_pattern()
			match get_phase_index():
				1: spawn_timer = 1.65 - (sermon_level * 0.08)
				2: spawn_timer = 1.15 - ((sermon_level - 5) * 0.06)
				_: spawn_timer = max(0.25, 0.50 - (CRANKED_SURVIVAL_TIME - cranked_timer) * 0.012)

	check_projectile_hits()

func count_active_projectiles() -> int:
	var count := 0
	for c in get_children():
		if c is Area2D and c.get("item_type") != "heal":
			count += 1
	return count

func get_telegraph_color(item_type: String) -> Color:
	return Color("#fcd116") if item_type == "parry" else Color("#ce1126")

func get_arena_exit_point(from_pos: Vector2, dir: Vector2) -> Vector2:
	var norm := dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	var min_x := 320.0
	var max_x := 600.0
	var min_y := 40.0
	var max_y := 320.0
	var t_max := 9999.0

	if abs(norm.x) > 0.0001:
		var tx := (max_x - from_pos.x) / norm.x if norm.x > 0.0 else (min_x - from_pos.x) / norm.x
		if tx > 0.0:
			t_max = min(t_max, tx)
	if abs(norm.y) > 0.0001:
		var ty := (max_y - from_pos.y) / norm.y if norm.y > 0.0 else (min_y - from_pos.y) / norm.y
		if ty > 0.0:
			t_max = min(t_max, ty)

	return from_pos + norm * max(20.0, t_max)

func spawn_line_telegraph(from_pos: Vector2, dir: Vector2, _length: float = 280.0, duration: float = 0.50, color: Color = Color("#ce1126")) -> void:
	var line := Line2D.new()
	var end_pos := get_arena_exit_point(from_pos, dir)
	line.add_point(from_pos)
	line.add_point(end_pos)
	line.width = 9.0
	line.default_color = Color(color.r, color.g, color.b, 0.25)
	line.z_index = 4
	add_child(line)

	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(line, "modulate:a", 0.07, duration)
	tw.tween_callback(func():
		if is_instance_valid(line):
			line.queue_free()
	)

func run_next_pattern():
	is_pattern_busy = true
	var heal_chance := 0.14 if sermon_level == 11 else 0.10
	if randf() < heal_chance:
		var heal = projectile_scene.instantiate()
		heal.position = Vector2(randf_range(335, 585), randf_range(55, 305))
		heal.setup(Vector2.ZERO, 0.0, "heal")
		add_child(heal)

	if pattern_queue.is_empty():
		var deck: Array[int] = [0, 1, 2, 3, 4, 5]
		deck.shuffle()
		if deck[0] == last_pattern:
			deck.append(deck.pop_front())
		pattern_queue = deck
	last_pattern = pattern_queue.pop_front()
	var spd = get_base_projectile_speed()

	match last_pattern:
		0: await pattern_burst(spd)
		1: await pattern_wall(spd * 0.88)
		2: await pattern_pincher(spd)
		3: await pattern_rain(spd)
		4: await pattern_closing_ring()
		_: await pattern_aimed_volley()

	while not is_game_over and count_active_projectiles() > 0:
		await get_tree().process_frame
	is_pattern_busy = false

func pattern_burst(spd: float):
	var shots := 5 if sermon_level == 11 else (4 if get_phase_index() == 2 else 3)
	var tele_dur := get_telegraph_duration()
	var y = randf_range(65, 295)
	for i in range(shots):
		if is_game_over: return
		var r = (i % 2 == 0)
		var pos := Vector2(600 if r else 320, clampf(y + (i * 14 - 14), 48, 312))
		var dir := Vector2.LEFT if r else Vector2.RIGHT
		var t := "parry" if i == shots - 1 else "dodge"
		spawn_line_telegraph(pos, dir, 280.0, tele_dur, get_telegraph_color(t))
		await get_tree().create_timer(tele_dur).timeout
		if is_game_over: return
		var p = projectile_scene.instantiate()
		p.position = pos
		p.setup(dir, spd * 1.05, t)
		add_child(p)
		await get_tree().create_timer(0.12 if sermon_level == 11 else 0.18).timeout

func pattern_wall(spd: float):
	var side = randi() % 4
	var gold = randi_range(1, 3)
	var tele_dur := get_telegraph_duration()
	var queued: Array[Dictionary] = []
	for i in range(5):
		var t = "parry" if i == gold else "dodge"
		var off = 58.0 + (i * 60.0)
		var pos := Vector2.ZERO
		var dir := Vector2.ZERO
		var rot := 0.0
		match side:
			0: pos = Vector2(600, off); dir = Vector2.LEFT
			1: pos = Vector2(320, off); dir = Vector2.RIGHT
			2: pos = Vector2(280.0 + off, 40); dir = Vector2.DOWN; rot = deg_to_rad(90)
			_: pos = Vector2(280.0 + off, 320); dir = Vector2.UP; rot = deg_to_rad(-90)
		spawn_line_telegraph(pos, dir, 280.0, tele_dur, get_telegraph_color(t))
		queued.append({"pos": pos, "dir": dir, "rot": rot, "type": t})
	await get_tree().create_timer(tele_dur).timeout
	if is_game_over: return
	for item in queued:
		var p = projectile_scene.instantiate()
		p.position = item["pos"]
		p.rotation = item["rot"]
		p.setup(item["dir"], spd, item["type"])
		add_child(p)

func pattern_pincher(spd: float):
	var lp := Vector2(320, 85)
	var rp := Vector2(600, 275)
	var tele_dur := get_telegraph_duration()
	spawn_line_telegraph(lp, Vector2.RIGHT, 280.0, tele_dur, Color("#ce1126"))
	spawn_line_telegraph(rp, Vector2.LEFT, 280.0, tele_dur, Color("#ce1126"))
	telegraph_drop(Vector2(randf_range(410, 510), 180.0), spd, "parry")
	if sermon_level == 11:
		telegraph_drop(Vector2(randf_range(370, 550), 140.0), spd, "dodge")
	await get_tree().create_timer(tele_dur).timeout
	if is_game_over: return
	for pair in [[lp, Vector2.RIGHT], [rp, Vector2.LEFT]]:
		var p = projectile_scene.instantiate()
		p.position = pair[0]
		p.setup(pair[1], spd, "dodge")
		add_child(p)

func pattern_rain(spd: float):
	var xs = [355.0, 565.0, 415.0, 505.0, 460.0]
	var drops := 5 if sermon_level == 11 else 4
	for i in range(drops):
		if is_game_over: return
		telegraph_drop(Vector2(xs[i], randf_range(95, 285)), spd, "parry" if i == drops - 1 else "dodge")
		await get_tree().create_timer(0.14 if sermon_level == 11 else 0.20).timeout

func pattern_closing_ring() -> void:
	var count := 10 if sermon_level == 11 else (8 if get_phase_index() == 2 else 6)
	var radius := 76.0
	var parry_slot := randi() % count
	var center: Vector2 = player.position.clamp(Vector2(415, 135), Vector2(505, 225))
	var ring_angle := randf_range(0.0, TAU)
	var spin_dir := 1.0 if randf() < 0.5 else -1.0
	var ring_projs: Array[Dictionary] = []

	var prev_time_scale := Engine.time_scale
	Engine.time_scale = 0.55

	for i in range(count):
		if is_game_over:
			Engine.time_scale = prev_time_scale
			return
		var slot_offset := (TAU / count) * i
		var t_str := "parry" if i == parry_slot else "dodge"
		var proj = projectile_scene.instantiate()
		proj.position = center + Vector2(cos(ring_angle + slot_offset), sin(ring_angle + slot_offset)) * radius
		add_child(proj)
		proj.setup(Vector2.ZERO, 0.0, t_str)
		ring_projs.append({"node": proj, "slot_offset": slot_offset, "type": t_str})
		await get_tree().create_timer(0.12 if sermon_level == 11 else 0.14, true, false, true).timeout

	Engine.time_scale = 1.0
	if is_game_over: return

	var spin_elapsed := 0.0
	var spin_duration := 3.0
	var spin_speed := spin_dir * (3.2 if sermon_level == 11 else 2.4)
	while spin_elapsed < spin_duration and not is_game_over:
		var dt := get_process_delta_time()
		spin_elapsed += dt
		ring_angle += spin_speed * dt
		for entry in ring_projs:
			if is_instance_valid(entry["node"]) and not entry["node"].is_reflected:
				var a: float = ring_angle + entry["slot_offset"]
				entry["node"].position = center + Vector2(cos(a), sin(a)) * radius
		await get_tree().process_frame

	if is_game_over: return
	await get_tree().create_timer(0.35 if sermon_level == 11 else 0.45).timeout
	if is_game_over: return

	var tele_dur := get_telegraph_duration()
	for entry in ring_projs:
		if is_instance_valid(entry["node"]) and not entry["node"].is_reflected:
			var out_angle: float = ring_angle + entry["slot_offset"]
			var out_dir := Vector2(cos(out_angle), sin(out_angle)).normalized()
			entry["dir"] = out_dir
			spawn_line_telegraph(entry["node"].position, out_dir, 280.0, tele_dur, get_telegraph_color(entry["type"]))

	await get_tree().create_timer(tele_dur).timeout
	if is_game_over: return

	var burst_spd := get_base_projectile_speed()
	for entry in ring_projs:
		if is_instance_valid(entry["node"]) and not entry["node"].is_reflected and entry.has("dir"):
			entry["node"].setup(entry["dir"], burst_spd, entry["type"])

func pattern_aimed_volley() -> void:
	var shots := 7 if sermon_level == 11 else (5 if get_phase_index() == 2 else 4)
	var tele_dur := get_telegraph_duration()
	for i in range(shots):
		if is_game_over: return
		var pos := Vector2.ZERO
		match randi() % 4:
			0: pos = Vector2(randf_range(325, 595), 40.0)
			1: pos = Vector2(randf_range(325, 595), 320.0)
			2: pos = Vector2(320.0, randf_range(45, 315))
			_: pos = Vector2(600.0, randf_range(45, 315))
		var t := "parry" if (i == shots - 1) else "dodge"
		var proj = projectile_scene.instantiate()
		proj.position = pos
		add_child(proj)
		proj.setup(Vector2.ZERO, 0.0, t)
		var aim_dir: Vector2 = (player.position - pos).normalized()
		spawn_line_telegraph(pos, aim_dir, 280.0, tele_dur, get_telegraph_color(t))
		get_tree().create_timer(tele_dur).timeout.connect(func():
			if is_instance_valid(proj) and not proj.is_reflected and not is_game_over:
				proj.setup(aim_dir, get_base_projectile_speed() * 1.15, t)
		)
		await get_tree().create_timer(0.16 if sermon_level == 11 else 0.24).timeout

func telegraph_drop(pos: Vector2, spd: float, type: String):
	var col := get_telegraph_color(type)
	var fall_time := 0.58 if sermon_level == 11 else 0.78

	var gap_circle := Line2D.new()
	gap_circle.position = pos
	gap_circle.width = 4.0
	gap_circle.default_color = Color(col.r, col.g, col.b, 0.45)
	gap_circle.closed = true
	gap_circle.z_index = 4
	for s in range(24):
		var a := (TAU / 24.0) * s
		gap_circle.add_point(Vector2(cos(a), sin(a)) * 34.0)
	add_child(gap_circle)

	var shrink_tw := create_tween()
	shrink_tw.tween_property(gap_circle, "scale", Vector2(0.08, 0.08), fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await get_tree().create_timer(fall_time).timeout
	if is_instance_valid(gap_circle):
		gap_circle.queue_free()
	if is_game_over:
		return

	var p = projectile_scene.instantiate()
	p.position = Vector2(pos.x, 40.0)
	p.rotation = deg_to_rad(90)
	p.setup(Vector2.DOWN, spd, type, pos.y)
	add_child(p)

func check_projectile_hits():
	for c in get_children():
		if c is Area2D:
			if c.is_reflected:
				if c.position.x <= 265.0:
					spawn_burst(c.position, Color("#fcd116"), 14)
					recoil_nanay()
					add_score(75)
					spawn_text("+75 HIT!", Vector2(240, c.position.y - 12), Color("#fcd116"))
					c.queue_free()
				continue
			if c.position.distance_to(player.position) < 20.0:
				if c.item_type == "heal":
					c.queue_free()
					heal_sound.play()
					spawn_burst(player.position, Color("#2ecc71"))
					if player_hp < 5:
						player_hp += 1
						add_score(50)
						update_ui()
						spawn_text("+1 HP! +50", player.position + Vector2(0, -16), Color("#2ecc71"))
						dialogue_label.text = "SARAP! +1 HP (CANDY)!"
					else:
						add_score(75)
						spawn_text("FULL HP! +75", player.position + Vector2(0, -16), Color("#2ecc71"))
				elif is_parrying and c.item_type == "parry":
					c.is_reflected = true
					c.direction = (Vector2(155, 105) - c.position).normalized()
					c.speed = 480.0
					hitstop_timer = 0.05
					shake_timer = 0.16
					parry_streak += 1
					add_score(100 + (parry_streak * 25))
					parry_sound.pitch_scale = 1.0 + (parry_streak * 0.06)
					trigger_juice_effect(1.08, 0.35, 0.16)
					parry_sound.play()
					spawn_burst(player.position, Color("#fcd116"))
					spawn_shockwave(player.position)
					flash_arena(Color(1.5, 1.5, 1.5))
					spawn_text("COUNTER!", player.position + Vector2(0, -18), Color("#fcd116"))
					if parry_streak == 11:
						spawn_center_callout("11x CRANKED!!", Color("#ce1126"), 0.85)
						spawn_text("CRANKED 11x STREAK!!", player.position + Vector2(0, -34), Color("#ce1126"))
					elif parry_streak >= 3 and parry_streak % 3 == 0:
						spawn_center_callout(str(parry_streak) + "x STREAK!", Color("#fcd116"), 0.65)
						spawn_text(str(parry_streak) + "x STREAK!", player.position + Vector2(0, -34), Color("#fff8e7"))
					elif parry_streak >= 2:
						spawn_text(str(parry_streak) + "x STREAK!", player.position + Vector2(0, -34), Color("#fff8e7"))
					if sermon_level < 11:
						sermon_level += 1
						update_ui()
						if sermon_level == 11:
							trigger_cranked_to_11(true)
						else:
							dialogue_label.text = sermons.pick_random()
					else:
						dialogue_label.text = "GOLDEN COUNTER! SURVIVE THE 20s TIMER!"
				elif invuln_timer <= 0.0:
					c.queue_free()
					player_hp -= 1
					invuln_timer = 1.0
					hitstop_timer = 0.07
					shake_timer = 0.25
					hurt_sound.play()
					spawn_burst(player.position, Color("#ce1126"))
					flash_arena(Color(1.8, 0.5, 0.5))
					spawn_text("STREAK LOST!" if parry_streak >= 2 else "ARAY! -1 HP", player.position + Vector2(0, -18), Color("#ce1126"))
					parry_streak = 0
					update_ui()
					dialogue_label.text = "SAPUL KA! (" + str(player_hp) + " HP LEFT)"
					if player_hp <= 0:
						trigger_end_game(false)

func spawn_afterimage():
	var g = ColorRect.new()
	g.size = Vector2(14, 14)
	g.position = player.position - Vector2(7, 7)
	g.color = Color("#fcd116") if sermon_level == 11 else Color("#0038a8")
	g.modulate.a = 0.55
	g.z_index = 2
	add_child(g)
	var t = create_tween()
	t.tween_property(g, "modulate:a", 0.0, 0.22)
	t.chain().tween_callback(g.queue_free)

func spawn_shockwave(pos: Vector2):
	var bubble := Node2D.new()
	bubble.position = pos
	bubble.z_index = 7
	bubble.scale = Vector2(0.3, 0.3)
	add_child(bubble)

	var pts := PackedVector2Array()
	for s in range(32):
		var a := (TAU / 32.0) * s
		pts.append(Vector2(cos(a), sin(a)) * 30.0)

	# Soft gold fill
	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = Color(1.0, 0.82, 0.09, 0.22)
	bubble.add_child(fill)

	# Cream outline
	var ring := Line2D.new()
	ring.points = pts
	ring.closed = true
	ring.width = 2.0
	ring.default_color = Color("#fff8e7")
	bubble.add_child(ring)

	# Small shine in the top-left, like a soap bubble
	var shine := Line2D.new()
	for s in range(5):
		var a := deg_to_rad(200.0 + s * 14.0)
		shine.add_point(Vector2(cos(a), sin(a)) * 22.0)
	shine.width = 2.0
	shine.default_color = Color(1, 1, 1, 0.9)
	bubble.add_child(shine)

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(bubble, "scale", Vector2(1.25, 1.25), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(bubble, "modulate:a", 0.0, 0.3).set_delay(0.1)
	t.chain().tween_callback(bubble.queue_free)

func recoil_nanay():
	nanay_box.position = NANAY_BASE_POS + Vector2(-12, 0)
	nanay_box.modulate = Color(2.0, 2.0, 2.0)
	var t = create_tween()
	t.set_parallel(true)
	t.tween_property(nanay_box, "position", NANAY_BASE_POS, 0.2)
	t.tween_property(nanay_box, "modulate", Color.WHITE, 0.2)

func spawn_burst(pos: Vector2, col: Color, amt: int = 16):
	var p = CPUParticles2D.new()
	p.position = pos
	p.z_index = 8
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amt
	p.lifetime = 0.35
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 150.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 3.0
	p.scale_amount_max = 5.0
	p.color = col
	add_child(p)
	get_tree().create_timer(0.5).timeout.connect(p.queue_free)

func flash_arena(col: Color):
	arena_box.modulate = col
	create_tween().tween_property(arena_box, "modulate", Color.WHITE, 0.2)

func spawn_text(msg: String, pos: Vector2, col: Color):
	var l = Label.new()
	l.text = msg
	l.modulate = col
	l.position = pos - Vector2(36, 0)
	l.z_index = 10
	add_child(l)
	var t = create_tween()
	t.set_parallel(true)
	t.tween_property(l, "position:y", l.position.y - 26.0, 0.75)
	t.tween_property(l, "modulate:a", 0.0, 0.75)
	t.chain().tween_callback(l.queue_free)

func trigger_cranked_to_11(show_banner: bool = true):
	cranked_timer = CRANKED_SURVIVAL_TIME
	cranked_score_tick = 0.0
	background.color = Color("#360b0b")
	
	dialogue_label.text = "SERMON LEVEL 11!! SURVIVE FOR " + str(int(CRANKED_SURVIVAL_TIME)) + " SECONDS!!"
	if show_banner:
		spawn_center_callout("CRANKED TO 11!!", Color("#ce1126"), 0.85)

func update_ui():
	if has_node("PlayerHearts"):
		var slots = $PlayerHearts.get_children()
		for i in range(slots.size()):
			var heart_anim: AnimatedSprite2D = slots[i].get_child(0)
			if i < player_hp:
				heart_anim.play("full")
			else:
				heart_anim.play("empty")
	
	nanay_hp_label.text = "SERMON LEVEL: " + str(sermon_level) + " / 11"
	hud_stats_label.text = "SERMON: " + str(sermon_level) + " / 11   SCORE: " + str(score)
	# Pick Nanay's BGM & animation phase
	var target_bgm = bgm_phase1
	var target_anim := "phase1"
	
	if sermon_level >= 11:
		target_bgm = bgm_phase3
		target_anim = "phase3"
	elif sermon_level >= 6:
		target_bgm = bgm_phase2
		target_anim = "phase2"
		
	if has_node("NanayBox/NanaySprite"):
		var nanay_sprite: AnimatedSprite2D = $NanayBox/NanaySprite
		if nanay_sprite.animation != target_anim:
			nanay_sprite.play(target_anim)
			# Small power-up bounce when entering a new Sermon phase, then settle back to the locked scale
			nanay_sprite.scale = NANAY_BASE_SCALE * 1.06
			create_tween().tween_property(nanay_sprite, "scale", NANAY_BASE_SCALE, 0.2).set_trans(Tween.TRANS_BACK)

		
	if not is_game_over and bgm_player and bgm_player.stream != target_bgm:
		bgm_player.stream = target_bgm
		bgm_player.play()

			
func trigger_end_game(won: bool):
	if is_game_over:
		return
	is_game_over = true
	is_pattern_busy = false
	battle_started = false
	get_tree().paused = false
	if is_instance_valid(pause_panel):
		pause_panel.visible = false
	Engine.time_scale = 1.0
	camera.offset = Vector2.ZERO
	player.visible = true

	if score > GameSettings.best_score:
		GameSettings.best_score = score

	if won and run_time > 0.0:
		if GameSettings.best_clear_time < 0.0 or run_time < GameSettings.best_clear_time:
			GameSettings.best_clear_time = run_time

	if bgm_player: bgm_player.stop()
	for c in get_children():
		if c is Area2D: c.queue_free()

	var time_str := str(snappedf(run_time, 0.1)) + "s"
	end_stats.text = "TIME: " + time_str + "\nSCORE: " + str(score) + "\nBEST: " + str(GameSettings.best_score)
	if won:
		trigger_juice_effect(1.22, 0.15, 0.65)
		win_sound.play()
		background.color = Color("#0d2618")
		nanay_box.modulate = Color.WHITE
		spawn_burst(player.position, Color("#fcd116"), 28)
		dialogue_label.text = "SUCCESSFULLY ESCAPED FROM NANAY'S SERMON!"
		end_title.text = "YOU ESCAPED!"
		end_title.add_theme_color_override("font_color", Color("#fcd116"))
	else:
		dialogue_label.text = "YOU ARE GROUNDED!"
		end_title.text = "YOU ARE GROUNDED!"
		end_title.add_theme_color_override("font_color", Color("#ce1126"))

	# Short delay so button-mashing (Space) can't skip the screen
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


		
func trigger_juice_effect(target_zoom: float = 1.12, time_scale: float = 0.25, duration: float = 0.22) -> void:
	Engine.time_scale = time_scale
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_parallel(true)
	tw.tween_property(camera, "zoom", Vector2(target_zoom, target_zoom), duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var reset_tw := create_tween()
	reset_tw.set_ignore_time_scale(true)
	reset_tw.tween_interval(duration * 0.5)
	reset_tw.tween_property(Engine, "time_scale", 1.0, duration * 0.5)
	reset_tw.parallel().tween_property(camera, "zoom", Vector2.ONE, duration * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

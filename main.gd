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
@onready var restart_btn = $RestartButton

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

var player_hp: int = 5
var sermon_level: int = 1
var parry_streak: int = 0
var is_game_over: bool = false
var invuln_timer: float = 0.0
var shake_timer: float = 0.0
var hitstop_timer: float = 0.0
var afterimage_timer: float = 0.0
var spark_timer: float = 0.0
var is_parrying: bool = false
var parry_timer: float = 0.0
var parry_cooldown: float = 0.0
var spawn_timer: float = 1.2
var pattern_queue: Array[int] = []
var last_pattern: int = -1

var sermons = [
	"PURO KA COMPUTER! MAGHUGAS KA NG PLATO!",
	"ANONG ORAS NA?! GISING KA PA?!",
	"PAG AKO NAKITA KO YAN, ITATAPON KO YAN!",
	"WALA KA NANG GINAWANG TAMA SA BAHAY!",
	"SAGOT KA PA NG SAGOT HA?!",
	"TINGNAN MO YUNG PINSAN MO, HONOR STUDENT!"
]

func _ready():
	restart_btn.visible = false
	restart_btn.text = "Back to Menu"
	restart_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://menu.tscn"))
	if GameSettings.is_cranked_mode:
		sermon_level = 11
		trigger_cranked_to_11()
		dialogue_label.text = "CRANKED TO 11 MODE!! SURVIVE & PARRY TO ESCAPE!"
	update_ui()

func _process(delta):
	if is_game_over:
		return
	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		return

	if shake_timer > 0:
		shake_timer -= delta
		camera.offset = Vector2(randf_range(-5, 5), randf_range(-5, 5))
	elif sermon_level == 11:
		camera.offset = Vector2(randf_range(-2, 2), randf_range(-2, 2))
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
			spawn_burst(NANAY_BASE_POS + Vector2(randf_range(10, 240), randf_range(10, 140)), Color("#fcd116"), 6)
			spark_timer = 0.28

	if parry_cooldown > 0:
		parry_cooldown -= delta
	if Input.is_action_just_pressed("ui_accept") and parry_cooldown <= 0:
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

	spawn_timer -= delta
	if spawn_timer <= 0:
		run_next_pattern()
		spawn_timer = 1.25 if sermon_level == 11 else max(1.4, 2.25 - (sermon_level * 0.07))

	check_projectile_hits()

func run_next_pattern():
	if randf() < 0.10:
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
	var spd = 145.0 + (sermon_level * 10.0)

	if last_pattern == 0:
		pattern_burst(spd)
	elif last_pattern == 1:
		pattern_wall(spd * 0.85)
	elif last_pattern == 2:
		pattern_pincher(spd)
	elif last_pattern == 3:
		pattern_rain(spd)
	elif last_pattern == 4:
		pattern_closing_ring()
	else:
		pattern_aimed_volley()


func pattern_burst(spd: float):
	var y = randf_range(65, 295)
	for i in range(3):
		if is_game_over:
			return
		var r = (i % 2 == 0)
		var p = projectile_scene.instantiate()
		p.position = Vector2(600 if r else 320, clampf(y + (i * 16 - 16), 48, 312))
		p.setup(Vector2.LEFT if r else Vector2.RIGHT, spd * 1.05, "parry" if i == 2 else "dodge")
		add_child(p)
		await get_tree().create_timer(0.26).timeout

func pattern_wall(spd: float):
	var side = randi() % 4
	var gold = randi_range(1, 3)
	for i in range(5):
		var p = projectile_scene.instantiate()
		var t = "parry" if i == gold else "dodge"
		var off = 58.0 + (i * 60.0)
		if side == 0:
			p.position = Vector2(600, off)
			p.setup(Vector2.LEFT, spd, t)
		elif side == 1:
			p.position = Vector2(320, off)
			p.setup(Vector2.RIGHT, spd, t)
		elif side == 2:
			p.position = Vector2(280.0 + off, 40)
			p.rotation = deg_to_rad(90)
			p.setup(Vector2.DOWN, spd, t)
		else:
			p.position = Vector2(280.0 + off, 320)
			p.rotation = deg_to_rad(-90)
			p.setup(Vector2.UP, spd, t)
		add_child(p)

func pattern_pincher(spd: float):
	var p1 = projectile_scene.instantiate()
	p1.position = Vector2(320, 85)
	p1.setup(Vector2.RIGHT, spd, "dodge")
	add_child(p1)
	var p2 = projectile_scene.instantiate()
	p2.position = Vector2(600, 275)
	p2.setup(Vector2.LEFT, spd, "dodge")
	add_child(p2)
	telegraph_drop(Vector2(randf_range(410, 510), 180.0), spd, "parry")

func pattern_rain(spd: float):
	var xs = [355.0, 565.0, 415.0, 505.0]
	for i in range(4):
		if is_game_over:
			return
		telegraph_drop(Vector2(xs[i], randf_range(95, 285)), spd, "parry" if i == 3 else "dodge")
		await get_tree().create_timer(0.20).timeout

# Pattern 5: Undertale "Closing Ring" (Flowey / Asgore style)
# Surrounds the player with Tsinelas closing inward, with 1 Hanger escape route!
func pattern_closing_ring() -> void:
	var count := 10 if sermon_level >= 8 else 8
	var radius := 115.0
	var parry_slot := randi() % count
	var center: Vector2 = player.position.clamp(Vector2(430, 150), Vector2(490, 210))

	for i in range(count):
		var angle := (TAU / count) * i
		var spawn_pos := center + Vector2(cos(angle), sin(angle)) * radius
		var dir := (center - spawn_pos).normalized()
		var item_type := "parry" if i == parry_slot else "dodge"
		var spd := 85.0 + (sermon_level * 4.0)
		
		var proj = projectile_scene.instantiate()
		proj.position = spawn_pos
		add_child(proj)
		proj.setup(dir, spd, item_type)

# Pattern 6: Undertale "Aimed Snipe Volley" (Undyne style)
# Spawns Tsinelas around the arena border that pause briefly, then dash straight at you!
func pattern_aimed_volley() -> void:
	var shots := 6 if sermon_level == 11 else 4
	for i in range(shots):
		if is_game_over:
			return
		var side := randi() % 4
		var spawn_pos := Vector2.ZERO
		match side:
			0: spawn_pos = Vector2(randf_range(325, 595), 40.0)  # Top edge
			1: spawn_pos = Vector2(randf_range(325, 595), 320.0) # Bottom edge
			2: spawn_pos = Vector2(320.0, randf_range(45, 315))  # Left edge
			3: spawn_pos = Vector2(600.0, randf_range(45, 315))  # Right edge

		var item_type := "parry" if (i == shots - 1) else "dodge"
		var proj = projectile_scene.instantiate()
		proj.position = spawn_pos
		add_child(proj)
		# Spawn stationary first (speed = 0) as a brief telegraph!
		proj.setup(Vector2.ZERO, 0.0, item_type)

		# After 0.35s telegraph, aim straight at the player's position and fire
		get_tree().create_timer(0.35).timeout.connect(func():
			if is_instance_valid(proj) and not proj.is_reflected and not is_game_over:
				var aim_dir: Vector2 = (player.position - proj.position).normalized()
				var spd := 210.0 + (sermon_level * 6.0)
				proj.setup(aim_dir, spd, item_type)
		)
		await get_tree().create_timer(0.22).timeout


func telegraph_drop(pos: Vector2, spd: float, type: String):
	var w = Label.new()
	w.text = "[ ! ]"
	w.position = pos - Vector2(18, 12)
	w.modulate = Color("#fcd116") if type == "parry" else Color("#ce1126")
	add_child(w)
	for i in range(6):
		if is_game_over or not is_instance_valid(w):
			if is_instance_valid(w):
				w.queue_free()
			return
		w.visible = (i % 2 == 0)
		await get_tree().create_timer(0.13).timeout
	if is_instance_valid(w):
		w.queue_free()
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
					c.queue_free()
				continue
			if c.position.distance_to(player.position) < 20.0:
				if c.item_type == "heal":
					c.queue_free()
					heal_sound.play()
					spawn_burst(player.position, Color("#2ecc71"))
					if player_hp < 5:
						player_hp += 1
						update_ui()
						spawn_text("+1 HP!", player.position + Vector2(0, -16), Color("#2ecc71"))
						dialogue_label.text = "SARAP! +1 HP (HALO-HALO / PANDESAL)!"
					else:
						spawn_text("FULL HP!", player.position + Vector2(0, -16), Color("#2ecc71"))
				elif is_parrying and c.item_type == "parry":
					c.is_reflected = true
					c.direction = (Vector2(155, 105) - c.position).normalized()
					c.speed = 480.0
					hitstop_timer = 0.05
					shake_timer = 0.16
					parry_streak += 1
					parry_sound.pitch_scale = 1.0 + (parry_streak * 0.06)
					trigger_juice_effect(1.08, 0.35, 0.16) # Quick micro-zoom & brief slow-mo punch
					parry_sound.play()
					spawn_burst(player.position, Color("#fcd116"))
					spawn_shockwave(player.position)
					flash_arena(Color(1.5, 1.5, 1.5))
					spawn_text("COUNTER!", player.position + Vector2(0, -18), Color("#fcd116"))
					if parry_streak >= 11:
						spawn_text("CRANKED 11x STREAK!!", player.position + Vector2(0, -34), Color("#ce1126"))
					elif parry_streak >= 2:
						spawn_text(str(parry_streak) + "x STREAK!", player.position + Vector2(0, -34), Color("#fff8e7"))
					if sermon_level < 11:
						sermon_level += 1
						update_ui()
						if sermon_level == 11:
							trigger_cranked_to_11()
						else:
							dialogue_label.text = sermons.pick_random()
					else:
						trigger_end_game(true)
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
	var r = ReferenceRect.new()
	r.border_color = Color("#fcd116")
	r.border_width = 2.0
	r.editor_only = false
	r.size = Vector2(16, 16)
	r.position = pos - Vector2(8, 8)
	r.z_index = 7
	add_child(r)
	var t = create_tween()
	t.set_parallel(true)
	t.tween_property(r, "size", Vector2(64, 64), 0.25)
	t.tween_property(r, "position", pos - Vector2(32, 32), 0.25)
	t.tween_property(r, "modulate:a", 0.0, 0.25)
	t.chain().tween_callback(r.queue_free)

func recoil_nanay():
	nanay_box.position = NANAY_BASE_POS + Vector2(-12, 0)
	nanay_box.modulate = Color(2.0, 2.0, 2.0)
	var t = create_tween()
	t.set_parallel(true)
	t.tween_property(nanay_box, "position", NANAY_BASE_POS, 0.2)
	t.tween_property(nanay_box, "modulate", Color(1.4, 0.6, 0.6) if sermon_level == 11 else Color.WHITE, 0.2)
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
	
func trigger_cranked_to_11():
	background.color = Color("#360b0b")
	nanay_box.modulate = Color(1.4, 0.6, 0.6)
	dialogue_label.text = "SERMON LEVEL 11!! PARRY ONE MORE GOLDEN TSINELAS TO ESCAPE!!"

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
	if not is_game_over and bgm_player:
		var target = bgm_phase1 if sermon_level <= 5 else (bgm_phase2 if sermon_level <= 10 else bgm_phase3)
		if bgm_player.stream != target:
			bgm_player.stream = target
			bgm_player.play()


func trigger_end_game(won: bool):
	is_game_over = true
	camera.offset = Vector2.ZERO
	player.visible = true
	restart_btn.visible = true
	if bgm_player:
		bgm_player.stop()
	for c in get_children():
		if c is Area2D:
			c.queue_free()
	if won:
		trigger_juice_effect(1.22, 0.15, 0.65) # Cinematic anime-style finish!
		win_sound.play()
		background.color = Color("#0d2618")
		nanay_box.modulate = Color.WHITE
		spawn_burst(player.position, Color("#fcd116"), 28)
		dialogue_label.text = "NAKALABAS KA NG BAHAY! YOU ESCAPED NANAY'S SERMON!"
	else:
		dialogue_label.text = "GROUNDED KA NA! (You ran out of HP!)"



func update_player_animation(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		if abs(dir.x) > abs(dir.y):
			if dir.x < 0:
				$Player/PlayerSprite.play("walkleft")
			else:
				$Player/PlayerSprite.play("walkright")
		elif dir.y > 0:
			$Player/PlayerSprite.play("walkdown")
		else:
			$Player/PlayerSprite.play("walkup")
	else:
		$Player/PlayerSprite.play("idle")

func trigger_juice_effect(target_zoom: float = 1.12, time_scale: float = 0.25, duration: float = 0.22) -> void:
	# Slow down time briefly (0.25 = quarter speed)
	Engine.time_scale = time_scale
	
	# Zoom camera in slightly toward the action, then snap back to 1.0
	var tw := create_tween()
	tw.set_ignore_time_scale(true) # Runs at normal speed even during slow-mo!
	tw.set_parallel(true)
	tw.tween_property(camera, "zoom", Vector2(target_zoom, target_zoom), duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	# Restore normal speed and zoom after duration
	var reset_tw := create_tween()
	reset_tw.set_ignore_time_scale(true)
	reset_tw.tween_interval(duration * 0.5)
	reset_tw.tween_property(Engine, "time_scale", 1.0, duration * 0.5)
	reset_tw.parallel().tween_property(camera, "zoom", Vector2.ONE, duration * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

class_name AttackPatterns
extends Node
# nanay's attacks. main just calls run_next_pattern() and this handles
# the shuffled deck, telegraph lines and spawning the projectiles.

const PROJECTILE_SCENE := preload("res://projectile.tscn")

var host: Control
var state: GameState
var player: Node2D

var is_busy: bool = false
var pattern_queue: Array[int] = []
var last_pattern: int = -1


func setup(p_host: Control, p_state: GameState, p_player: Node2D) -> void:
	host = p_host
	state = p_state
	player = p_player


# how many projectiles are flying around (candies don't count)
func count_active_projectiles() -> int:
	var count := 0
	for c in host.get_children():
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
	host.add_child(line)

	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(line, "modulate:a", 0.07, duration)
	tw.tween_callback(func():
		if is_instance_valid(line):
			line.queue_free()
	)


func run_next_pattern() -> void:
	is_busy = true
	var heal_chance := 0.40 if state.is_cranked() else 0.20
	
	if randf() < heal_chance:
		var heal = PROJECTILE_SCENE.instantiate()
		heal.position = Vector2(randf_range(335, 585), randf_range(55, 305))
		heal.setup(Vector2.ZERO, 0.0, "heal")
		host.add_child(heal)

	# shuffled deck so you never get the same pattern twice in a row
	if pattern_queue.is_empty():
		var deck: Array[int] = [0, 1, 2, 3, 4, 5]
		deck.shuffle()
		if deck[0] == last_pattern:
			deck.append(deck.pop_front())
		pattern_queue = deck
	last_pattern = pattern_queue.pop_front()
	var spd := state.get_base_projectile_speed()

	match last_pattern:
		0: await pattern_burst(spd)
		1: await pattern_wall(spd * 0.88)
		2: await pattern_pincher(spd)
		3: await pattern_rain(spd)
		4: await pattern_closing_ring()
		_: await pattern_aimed_volley()

	while not state.attacks_stopped() and count_active_projectiles() > 0:
		await get_tree().process_frame
	is_busy = false


func pattern_burst(spd: float) -> void:
	var shots := 7 if state.is_cranked() else (4 if state.get_phase_index() == 2 else 3)
	if state.is_overdrive(): shots += 3
	var tele_dur := state.get_telegraph_duration()
	var y := randf_range(65, 295)
	for i in range(shots):
		if state.attacks_stopped(): return
		var r := (i % 2 == 0)
		var pos := Vector2(600 if r else 320, clampf(y + (i * 14 - 14), 48, 312))
		var dir := Vector2.LEFT if r else Vector2.RIGHT
		var t := "parry" if i == shots - 1 else "dodge"
		spawn_line_telegraph(pos, dir, 280.0, tele_dur, get_telegraph_color(t))
		await get_tree().create_timer(tele_dur).timeout
		if state.attacks_stopped(): return
		var p = PROJECTILE_SCENE.instantiate()
		p.position = pos
		p.setup(dir, spd * 1.05, t)
		host.add_child(p)
		await get_tree().create_timer(0.12 if state.is_cranked() else 0.18).timeout


func pattern_wall(spd: float) -> void:
	var side := randi() % 4
	var gold := randi_range(1, 3)
	var tele_dur := state.get_telegraph_duration()
	var queued: Array[Dictionary] = []
	for i in range(5):
		var t := "parry" if i == gold else "dodge"
		var off := 58.0 + (i * 60.0)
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
	if state.attacks_stopped(): return
	for item in queued:
		var p = PROJECTILE_SCENE.instantiate()
		p.position = item["pos"]
		p.rotation = item["rot"]
		p.setup(item["dir"], spd, item["type"])
		host.add_child(p)


func pattern_pincher(spd: float) -> void:
	var lp := Vector2(320, 85)
	var rp := Vector2(600, 275)
	var tele_dur := state.get_telegraph_duration()
	spawn_line_telegraph(lp, Vector2.RIGHT, 280.0, tele_dur, Color("#ce1126"))
	spawn_line_telegraph(rp, Vector2.LEFT, 280.0, tele_dur, Color("#ce1126"))
	telegraph_drop(Vector2(randf_range(410, 510), 180.0), spd, "parry")
	if state.is_cranked():
		telegraph_drop(Vector2(randf_range(370, 550), 140.0), spd, "dodge")
	await get_tree().create_timer(tele_dur).timeout
	if state.attacks_stopped(): return
	for pair in [[lp, Vector2.RIGHT], [rp, Vector2.LEFT]]:
		var p = PROJECTILE_SCENE.instantiate()
		p.position = pair[0]
		p.setup(pair[1], spd, "dodge")
		host.add_child(p)


func pattern_rain(spd: float) -> void:
	var xs := [355.0, 565.0, 415.0, 505.0, 460.0]
	var drops := 5 if state.is_cranked() else 4
	for i in range(drops):
		if state.attacks_stopped(): return
		telegraph_drop(Vector2(xs[i], randf_range(95, 285)), spd, "parry" if i == drops - 1 else "dodge")
		await get_tree().create_timer(0.14 if state.is_cranked() else 0.20).timeout


func pattern_closing_ring() -> void:
	var count := 12 if state.is_cranked() else (8 if state.get_phase_index() == 2 else 6)
	if state.is_overdrive(): count += 2
	var radius := 76.0
	var parry_slot := randi() % count
	var center: Vector2 = player.position.clamp(Vector2(415, 135), Vector2(505, 225))
	var ring_angle := randf_range(0.0, TAU)
	var spin_dir := 1.0 if randf() < 0.5 else -1.0
	var ring_projs: Array[Dictionary] = []

	var prev_time_scale := Engine.time_scale
	Engine.time_scale = 0.55

	for i in range(count):
		if state.attacks_stopped():
			Engine.time_scale = prev_time_scale
			return
		var slot_offset := (TAU / count) * i
		var t_str := "parry" if i == parry_slot else "dodge"
		var proj = PROJECTILE_SCENE.instantiate()
		proj.position = center + Vector2(cos(ring_angle + slot_offset), sin(ring_angle + slot_offset)) * radius
		host.add_child(proj)
		proj.setup(Vector2.ZERO, 0.0, t_str)
		ring_projs.append({"node": proj, "slot_offset": slot_offset, "type": t_str})
		await get_tree().create_timer(0.12 if state.is_cranked() else 0.14, true, false, true).timeout

	Engine.time_scale = 1.0
	if state.attacks_stopped(): return

	var spin_elapsed := 0.0
	var spin_duration := 3.0
	var spin_speed := spin_dir * (3.2 if state.is_cranked() else 2.4)
	while spin_elapsed < spin_duration and not state.attacks_stopped():
		var dt := get_process_delta_time()
		spin_elapsed += dt
		ring_angle += spin_speed * dt
		for entry in ring_projs:
			if is_instance_valid(entry["node"]) and not entry["node"].is_reflected:
				var a: float = ring_angle + entry["slot_offset"]
				entry["node"].position = center + Vector2(cos(a), sin(a)) * radius
		await get_tree().process_frame

	if state.attacks_stopped(): return
	await get_tree().create_timer(0.35 if state.is_cranked() else 0.45).timeout
	if state.attacks_stopped(): return

	var tele_dur := state.get_telegraph_duration()
	for entry in ring_projs:
		if is_instance_valid(entry["node"]) and not entry["node"].is_reflected:
			var out_angle: float = ring_angle + entry["slot_offset"]
			var out_dir := Vector2(cos(out_angle), sin(out_angle)).normalized()
			entry["dir"] = out_dir
			spawn_line_telegraph(entry["node"].position, out_dir, 280.0, tele_dur, get_telegraph_color(entry["type"]))

	await get_tree().create_timer(tele_dur).timeout
	if state.attacks_stopped(): return

	var burst_spd := state.get_base_projectile_speed()
	for entry in ring_projs:
		if is_instance_valid(entry["node"]) and not entry["node"].is_reflected and entry.has("dir"):
			entry["node"].setup(entry["dir"], burst_spd, entry["type"])


func pattern_aimed_volley() -> void:
	var shots := 10 if state.is_cranked() else (5 if state.get_phase_index() == 2 else 4)
	if state.is_overdrive(): shots += 4
	var tele_dur := state.get_telegraph_duration()
	for i in range(shots):
		if state.attacks_stopped(): return
		var pos := Vector2.ZERO
		match randi() % 4:
			0: pos = Vector2(randf_range(325, 595), 40.0)
			1: pos = Vector2(randf_range(325, 595), 320.0)
			2: pos = Vector2(320.0, randf_range(45, 315))
			_: pos = Vector2(600.0, randf_range(45, 315))
		var t := "parry" if (i == shots - 1) else "dodge"
		var proj = PROJECTILE_SCENE.instantiate()
		proj.position = pos
		host.add_child(proj)
		proj.setup(Vector2.ZERO, 0.0, t)
		var aim_dir: Vector2 = (player.position - pos).normalized()
		spawn_line_telegraph(pos, aim_dir, 280.0, tele_dur, get_telegraph_color(t))
		var proj_ref: WeakRef = weakref(proj)
		get_tree().create_timer(tele_dur).timeout.connect(func():
			var waiting = proj_ref.get_ref()
			if waiting and not waiting.is_reflected and not state.attacks_stopped():
				waiting.setup(aim_dir, state.get_base_projectile_speed() * 1.15, t)
		)
		await get_tree().create_timer(0.16 if state.is_cranked() else 0.24).timeout


func telegraph_drop(pos: Vector2, spd: float, type: String) -> void:
	var col := get_telegraph_color(type)
	var fall_time := 0.58 if state.is_cranked() else 0.78

	var gap_circle := Line2D.new()
	gap_circle.position = pos
	gap_circle.width = 4.0
	gap_circle.default_color = Color(col.r, col.g, col.b, 0.45)
	gap_circle.closed = true
	gap_circle.z_index = 4
	for s in range(24):
		var a := (TAU / 24.0) * s
		gap_circle.add_point(Vector2(cos(a), sin(a)) * 34.0)
	host.add_child(gap_circle)

	var shrink_tw := create_tween()
	shrink_tw.tween_property(gap_circle, "scale", Vector2(0.08, 0.08), fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await get_tree().create_timer(fall_time).timeout
	if is_instance_valid(gap_circle):
		gap_circle.queue_free()
	if state.attacks_stopped():
		return

	var p = PROJECTILE_SCENE.instantiate()
	p.position = Vector2(pos.x, 40.0)
	p.rotation = deg_to_rad(90)
	p.setup(Vector2.DOWN, spd, type, pos.y)
	host.add_child(p)

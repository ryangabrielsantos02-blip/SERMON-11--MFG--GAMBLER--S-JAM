class_name GameState
extends RefCounted
# everything about the current run: hp, score, sermon level, timers
# and the difficulty numbers that depend on them. no nodes in here.

const CRANKED_RAMP_TIME := 20.0   # seconds at sermon 11 until the attacks reach full speed
const ESCAPE_TIME := 20.0         # seconds at sermon 11 before the door opens
const OVERDRIVE_TIME := 100.0     # seconds at sermon 11 before it gets even harder
const MAX_SERMON := 11
const MAX_HP := 5

var player_hp: int = MAX_HP
var sermon_level: int = 1
var parry_streak: int = 0
var score: int = 0
var run_time: float = 0.0
var survive_time: float = 0.0     # seconds survived at sermon 11 (endless)
var cranked_score_tick: float = 0.0

var is_game_over: bool = false
var truce: bool = false             # no attacks while the exit door is open
var showing_controls: bool = true
var battle_started: bool = false


func is_cranked() -> bool:
	return sermon_level == MAX_SERMON

func is_exit_open() -> bool:
	return is_cranked() and survive_time >= ESCAPE_TIME

func attacks_stopped() -> bool:
	return is_game_over or truce

func is_overdrive() -> bool:
	return is_cranked() and survive_time >= OVERDRIVE_TIME

func get_phase_index() -> int:
	if sermon_level <= 5:
		return 1
	elif sermon_level <= 10:
		return 2
	return 3

# 0 at the start of sermon 11, 1 after the ramp time (then it stays at max)
func get_cranked_ramp() -> float:
	if not is_cranked():
		return 0.0
	return clampf(survive_time / CRANKED_RAMP_TIME, 0.0, 1.0)

func get_telegraph_duration() -> float:
	match get_phase_index():
		1: return 0.60
		2: return 0.48
		_: return 0.18 if is_overdrive() else lerpf(0.30, 0.20, get_cranked_ramp())

func get_base_projectile_speed() -> float:
	match get_phase_index():
		1: return 135.0 + (sermon_level * 8.0)
		2: return 185.0 + ((sermon_level - 5) * 11.0)
		_: return 280.0 + get_cranked_ramp() * 100.0 + (70.0 if is_overdrive() else 0.0)

# how long to wait between attack patterns
func get_spawn_delay() -> float:
	match get_phase_index():
		1: return 1.65 - (sermon_level * 0.08)
		2: return 1.15 - ((sermon_level - 5) * 0.06)
		_: return 0.06 if is_overdrive() else lerpf(0.35, 0.12, get_cranked_ramp())


func add_score(points: int) -> void:
	score += max(0, points)

func reset_timers() -> void:
	run_time = 0.0
	survive_time = 0.0

# called when sermon 11 starts
func start_cranked_timer() -> void:
	survive_time = 0.0
	cranked_score_tick = 0.0

# runs every frame of the fight. at sermon 11 it counts survive time up, no end
func tick(delta: float) -> void:
	run_time += delta
	if not is_cranked():
		return
	survive_time += delta
	cranked_score_tick += delta
	if cranked_score_tick >= 1.0:
		cranked_score_tick -= 1.0
		score += 20

# returns true if the level actually went up
func level_up() -> bool:
	if sermon_level < MAX_SERMON:
		sermon_level += 1
		return true
	return false

# returns true if hp went up (false when already full)
func heal() -> bool:
	if player_hp < MAX_HP:
		player_hp += 1
		return true
	return false

func take_hit() -> void:
	player_hp -= 1
	parry_streak = 0

func is_dead() -> bool:
	return player_hp <= 0

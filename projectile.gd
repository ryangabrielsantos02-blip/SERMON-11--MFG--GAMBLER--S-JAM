extends Area2D

const TEX_TSINELAS = preload("res://art/items/tsinelas.png")
const TEX_HANGER = preload("res://art/items/hanger.png")
const TEX_CANDY = preload("res://art/items/candy.png")

var direction: Vector2 = Vector2.LEFT
var speed: float = 160.0
var item_type: String = "dodge" # "dodge", "parry", or "heal"
var is_reflected: bool = false
var target_y: float = -1.0
var life_timer: float = 6.0 # Healing items stay on the floor for 6 seconds!
var trail_timer: float = 0.0
var bob_time: float = 0.0

func setup(dir: Vector2, spd: float, type: String, land_y: float = -1.0):
	direction = dir
	speed = spd
	item_type = type
	target_y = land_y
	
	var base_scale := 1.5 
	match item_type:
		"dodge":
			$Visual.texture = TEX_TSINELAS
			$Visual.scale = Vector2(1.15, 0.9) * base_scale
		"parry":
			$Visual.texture = TEX_HANGER
			$Visual.scale = Vector2(1.15, 0.9) * base_scale
		"heal":
			$Visual.texture = TEX_CANDY
			$Visual.rotation = 0.0
			$Visual.scale = Vector2.ONE * base_scale


func _process(delta):
	# Stationary healing item on the arena floor
	if item_type == "heal":
		life_timer -= delta
		bob_time += delta * 6.0
		$Visual.position.y = sin(bob_time) * 2.0 # Gentle 2px hover bob
		
		# Blink gently when it's about to disappear (last 1.5s)
		if life_timer < 1.5:
			visible = Engine.get_frames_drawn() % 8 < 4
		if life_timer <= 0.0:
			queue_free()
		return

	# Moving projectiles (Tsinelas & Hanger)
	position += direction * speed * delta
	$Visual.rotation += (20.0 if is_reflected else 14.0) * delta
	
	# Spawn flying motion trail every 0.035 seconds
	trail_timer -= delta
	if trail_timer <= 0.0:
		spawn_flying_trail()
		trail_timer = 0.025 if is_reflected else 0.04
	
	if target_y > 0.0 and not is_reflected:
		if position.y >= target_y:
			queue_free()
			return
			
	if not is_reflected:
		if position.x < 316.0 or position.x > 604.0 or position.y < 36.0 or position.y > 324.0:
			queue_free()
	else:
		if position.x < 140.0 or position.y < -20.0 or position.y > 400.0:
			queue_free()

func spawn_flying_trail() -> void:
	if get_parent() == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = $Visual.texture
	ghost.global_position = $Visual.global_position
	ghost.rotation = $Visual.rotation
	ghost.scale = $Visual.scale * 0.85
	
	# Sun Gold trail when reflected back at Nanay, Crimson/Blue tint when incoming
	if is_reflected:
		ghost.modulate = Color("#fcd116", 0.65)
	elif item_type == "parry":
		ghost.modulate = Color("#0038a8", 0.45)
	else:
		ghost.modulate = Color("#ce1126", 0.45)
		
	get_parent().add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.14)
	tw.tween_callback(ghost.queue_free)

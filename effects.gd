class_name Effects
extends Node
# all the little visual stuff: bursts, bubbles, floating text, banners, juice.
# everything gets added to `host` (the main scene) so it draws with the game.

var host: Control
var camera: Camera2D
var arena_box: Control


func setup(p_host: Control, p_camera: Camera2D, p_arena_box: Control) -> void:
	host = p_host
	camera = p_camera
	arena_box = p_arena_box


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
	host.add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 12.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(lbl.queue_free)


func spawn_text(msg: String, pos: Vector2, col: Color) -> void:
	var l := Label.new()
	l.text = msg
	l.modulate = col
	l.position = pos - Vector2(36, 0)
	l.z_index = 10
	host.add_child(l)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(l, "position:y", l.position.y - 26.0, 0.75)
	t.tween_property(l, "modulate:a", 0.0, 0.75)
	t.chain().tween_callback(l.queue_free)


func spawn_burst(pos: Vector2, col: Color, amt: int = 16) -> void:
	var p := CPUParticles2D.new()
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
	host.add_child(p)
	get_tree().create_timer(0.5).timeout.connect(p.queue_free)


# ghost trail: a flat-colored copy of the player's current frame.
# blue normally, gold at sermon 11
const GHOST_CODE := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a);
}
"""
var _ghost_shader: Shader


func spawn_afterimage(sprite: AnimatedSprite2D, cranked: bool) -> void:
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return
	if _ghost_shader == null:
		_ghost_shader = Shader.new()
		_ghost_shader.code = GHOST_CODE

	var col := Color("#fcd116") if cranked else Color("#0038a8")
	var mat := ShaderMaterial.new()
	mat.shader = _ghost_shader
	mat.set_shader_parameter("tint", Color(col.r, col.g, col.b, 0.5))

	var g := Sprite2D.new()
	g.texture = tex
	g.centered = sprite.centered
	g.offset = sprite.offset
	g.flip_h = sprite.flip_h
	g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	g.material = mat
	host.add_child(g)
	g.global_position = sprite.global_position
	g.global_scale = sprite.global_scale
	# sit right behind the player, above the room
	host.move_child(g, sprite.get_parent().get_index())

	var t := create_tween()
	t.tween_property(mat, "shader_parameter/tint", Color(col.r, col.g, col.b, 0.0), 0.28)
	t.tween_callback(g.queue_free)


func spawn_shockwave(pos: Vector2) -> void:
	var bubble := Node2D.new()
	bubble.position = pos
	bubble.z_index = 7
	bubble.scale = Vector2(0.3, 0.3)
	host.add_child(bubble)

	var pts := PackedVector2Array()
	for s in range(32):
		var a := (TAU / 32.0) * s
		pts.append(Vector2(cos(a), sin(a)) * 30.0)

	# faint gold inside
	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.color = Color(1.0, 0.82, 0.09, 0.22)
	bubble.add_child(fill)

	# the outline
	var ring := Line2D.new()
	ring.points = pts
	ring.closed = true
	ring.width = 2.0
	ring.default_color = Color("#fff8e7")
	bubble.add_child(ring)

	# little shine so it reads as a bubble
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


func flash_arena(col: Color) -> void:
	arena_box.modulate = col
	create_tween().tween_property(arena_box, "modulate", Color.WHITE, 0.2)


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

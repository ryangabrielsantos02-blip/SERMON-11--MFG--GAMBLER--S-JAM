class_name Hud
extends Node
# what the player reads on screen: hearts, sermon level, score/timer line,
# and nanay's portrait (phase animation + the little recoil when she gets hit).

const NANAY_BASE_POS := Vector2(30, 30)
const NANAY_BASE_SCALE := Vector2(1.281, 1.305)

var state: GameState
var nanay_box: Control
var nanay_sprite: AnimatedSprite2D
var hearts: Node
var sermon_label: Label
var stats_label: Label


func setup(p_state: GameState, p_nanay_box: Control, p_hearts: Node, p_sermon_label: Label, p_stats_label: Label) -> void:
	state = p_state
	nanay_box = p_nanay_box
	hearts = p_hearts
	sermon_label = p_sermon_label
	stats_label = p_stats_label
	nanay_sprite = nanay_box.get_node_or_null("NanaySprite")
	if nanay_sprite:
		nanay_sprite.scale = NANAY_BASE_SCALE


# redraws everything. call it after hp or the sermon level changes
func refresh() -> void:
	if hearts:
		var slots := hearts.get_children()
		for i in range(slots.size()):
			var heart_anim: AnimatedSprite2D = slots[i].get_child(0)
			if i < state.player_hp:
				heart_anim.play("full")
			else:
				heart_anim.play("empty")

	sermon_label.text = "SERMON LEVEL: " + str(state.sermon_level) + " / 11"
	update_text()

	# which nanay animation for this level
	var target_anim := "phase1"
	if state.sermon_level >= 11:
		target_anim = "phase3"
	elif state.sermon_level >= 6:
		target_anim = "phase2"

	if nanay_sprite and nanay_sprite.animation != target_anim:
		nanay_sprite.play(target_anim)
		# quick bounce on phase change, then back to normal size
		nanay_sprite.scale = NANAY_BASE_SCALE * 1.06
		create_tween().tween_property(nanay_sprite, "scale", NANAY_BASE_SCALE, 0.2).set_trans(Tween.TRANS_BACK)


# hud text: sermon, score and the timer (cheap, called every frame in battle)
func update_text() -> void:
	var line := "SERMON: " + str(state.sermon_level) + " / 11   SCORE: " + str(state.score) + "   "
	if state.is_cranked():
		line += "SURVIVE: " + str(snappedf(state.cranked_timer, 0.1)) + "s"
		stats_label.add_theme_color_override("font_color", Color("#ce1126"))
	else:
		line += "TIME: " + str(snappedf(state.run_time, 0.1)) + "s"
		stats_label.add_theme_color_override("font_color", Color("#fff8e7"))
	stats_label.text = line


func recoil_nanay() -> void:
	nanay_box.position = NANAY_BASE_POS + Vector2(-12, 0)
	nanay_box.modulate = Color(2.0, 2.0, 2.0)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(nanay_box, "position", NANAY_BASE_POS, 0.2)
	t.tween_property(nanay_box, "modulate", Color.WHITE, 0.2)


func reset_nanay_tint() -> void:
	nanay_box.modulate = Color.WHITE

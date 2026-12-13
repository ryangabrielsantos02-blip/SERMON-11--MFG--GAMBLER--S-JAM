class_name NanayDialogue
extends Node
# everything nanay says: the sermon lines, the typing effect and the talking blips.

var sermons = [

	"STILL ON THAT COMPUTER?! The plates miss you na!",
	"DO YOU KNOW WHAT TIME IT IS?! Even the rooster is confused!",
	"IF I SEE THAT ONE MORE TIME, it's going on a vacation!",
	"YOU DID EVERYTHING EXCEPT WHAT I ASKED today!",
	"DON'T GIVE ME THAT ATTITUDE! I'm still the boss here ha!",
	"ZERO CHORES DONE, 100% SCREEN TIME! Unbelievable!"
	
]

# endless mode, after the exit door is gone. goes through them in order, then repeats
var endless_lines = [
	"You had your chance to leave. Now SIT!",
	"And ANOTHER thing! Your room looks like a typhoon hit it!",
	"Your cousin washes the dishes WITHOUT being asked!",
	"When I was your age, we had NO wifi and we were fine!",
	"Do you think money grows on the mango tree?!",
	"Don't you roll your eyes at me! I saw that!",
	"You really want it ha!? JUST YOU WAIT!",
	"I'm not angry. I'm just... NO, I AM ANGRY!"
]
var _endless_index: int = 0

var label: Label
var voice  # AudioStreamPlayer, or null if the node isn't in the scene
var state: GameState

var _tween: Tween
var _last_blip_chars: int = 0
var _golden_shown: bool = false
var _standing_line: String = ""
var _line_id: int = 0


func setup(p_label: Label, p_voice, p_state: GameState) -> void:
	label = p_label
	voice = p_voice
	state = p_state


# types the line out over `duration` seconds, with a talking blip if voiced.
# duration 0 = show it right away. remember = this becomes the line the box
# goes back to after a hit message.
func say(msg: String, duration: float = 0.55, voiced: bool = true, remember: bool = true) -> void:
	if remember:
		_line_id += 1
		_standing_line = msg
	if is_instance_valid(_tween):
		_tween.kill()
	label.text = msg
	if duration <= 0.0:
		label.visible_ratio = 1.0
		return
	label.visible_ratio = 0.0
	_last_blip_chars = 0
	_tween = create_tween()
	# slow-mo from the juice effect shouldn't stretch the typing
	_tween.set_ignore_time_scale(true)
	# voiced lines need about 0.03s per letter, or the blips run together
	var type_time := maxf(duration, msg.length() * 0.03) if voiced else duration
	_tween.tween_method(_type_step.bind(msg, voiced), 0.0, 1.0, type_time)


func say_sermon() -> void:
	say(sermons.pick_random(), 0.55)


func say_endless() -> void:
	say(endless_lines[_endless_index % endless_lines.size()], 0.55)
	_endless_index += 1


# only says this the first time, after that the box just stays on it
func say_golden_counter_once() -> void:
	if _golden_shown:
		return
	_golden_shown = true
	say("GOLDEN COUNTER! KEEP SURVIVING!", 0.45, false)


# "SAPUL KA!" shows for a moment, then nanay's last line comes back (no typing, no sound)
func flash_hit(msg: String) -> void:
	say(msg, 0.35, false, false)
	var id := _line_id
	get_tree().create_timer(1.2).timeout.connect(func():
		if id == _line_id and not state.is_game_over and _standing_line != "":
			say(_standing_line, 0.0, false, false)
	)


func _type_step(ratio: float, msg: String, voiced: bool) -> void:
	label.visible_ratio = ratio
	var shown := int(ratio * msg.length())
	# one blip every three letters, skip spaces
	if voiced and voice and int(shown / 3.0) > int(_last_blip_chars / 3.0):
		if shown > 0 and msg[shown - 1] != " ":
			voice.pitch_scale = randf_range(0.9, 1.1)
			voice.play()
	_last_blip_chars = shown

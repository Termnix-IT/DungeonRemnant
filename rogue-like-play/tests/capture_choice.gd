extends SceneTree

# The hand of boons drawn for real over a fight, in the states a run brings
# it to: the first level (three new boons, one of
# which evolves with another, none held), a run under way (a
# rank to raise and an evolution on offer, rerolls left), four cards with
# more levels waiting, an event's hand that may be declined, every boon held,
# the hand still being dealt, a card just taken, and the run under way with a
# gamepad and in English. The run under way is also drawn at 1280x720 and
# 1920x1080, the rest at 1600x900. Images go to
# .godot/choice_<state>_<width>.png. Look at them: whether the cards lead,
# what each does and gains reads at a glance, which is chosen, and any cut
# text. Needs a rendering display driver:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/choice-capture.log --script res://tests/capture_choice.gd

const HELD := {&"thunder_blade": 1, &"whirlwind": 1, &"blade_speed": 3, &"long_reach": 2, &"life_feast": 1, &"gale_step": 2, &"shockwave": 1}

var area: BattleArea
var shots := {}


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	TranslationServer.set_locale("ja")
	_size(Vector2i(1600, 900))
	await _enter({})
	await _deal([&"hellfire", &"shockwave", &"gale_step"], 2, 1, 0)
	await _grab("first")
	_leave()
	await _enter(HELD)
	_present(_hand(), 9, 1, "", 2, false)
	await _real(0.2)
	await _grab("dealing")
	await _real(1.0)
	await _grab("run")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_size(size)
		await _real(0.2)
		await _grab("run")
	_size(Vector2i(1600, 900))
	area.choice.buttons[1].grab_focus()
	await _real(0.4)
	await _grab("focus")
	Input.parse_input_event(_pad(true))
	await _real(0.3)
	await _grab("pad")
	Input.parse_input_event(_pad(false))
	# A key again, so the guide names keys from here on.
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F12
	key.keycode = KEY_F12
	key.pressed = true
	Input.parse_input_event(key)
	await _real(0.1)
	area.choice._select(1)
	await _real(0.12)
	await _grab("taken")
	await _real(1.0)
	await _deal([&"blade_speed", &"gale_step", &"hellfire", &"riposte"], 12, 3, 1)
	await _grab("four")
	area.choice.dismiss()
	_present(_hand(), 9, 1, tr("旅立ちの加護　強化を1つ選ぶ"), 0, true)
	await _real(1.2)
	await _grab("decline")
	_leave()
	var every := {}
	for boon in RunState.BOONS:
		every[boon.id] = maxi(1, boon.max_level - 1)
	await _enter(every)
	await _deal([&"blade_speed", &"shockwave", &"chain_lightning"], 30, 1, 0)
	await _grab("every")
	_leave()
	TranslationServer.set_locale("en")
	await _enter(HELD)
	_present(_hand(), 9, 1, "", 2, false)
	await _real(1.2)
	await _grab("en")
	_leave()
	var result := OK
	for file_name: String in shots:
		result |= (shots[file_name] as Image).save_png("res://.godot/choice_%s.png" % file_name)
	print("Captured the choice: ", ", ".join(shots.keys()))
	quit(0 if result == OK else 1)


# A rank to raise, a boon whose partner is held, and a new one.
func _hand() -> Array[BoonData]:
	var build := area.run.build
	var hand: Array[BoonData] = [build.find(&"blade_speed")]
	for boon in RunState.BOONS:
		var partner := build.partner(boon.id)
		if hand.size() == 1 and build.rank(boon.id) == 0 and not partner.is_empty() and build.rank(partner) > 0:
			hand.append(boon)
	for boon in RunState.BOONS:
		if hand.size() < 3 and build.rank(boon.id) == 0 and not hand.has(boon):
			hand.append(boon)
	return hand


# The boons named that exist, filled up with new ones: three, or four when
# four are named.
func _deal(ids: Array, level: int, pending: int, rerolls: int) -> void:
	var hand: Array[BoonData] = []
	var count := 3 if ids.size() == 3 else 4
	for boon in RunState.BOONS:
		if ids.has(boon.id) and hand.size() < count:
			hand.append(boon)
	for boon in RunState.BOONS:
		if hand.size() < count and not hand.has(boon):
			hand.append(boon)
	_present(hand, level, pending, "", rerolls, false)
	await _real(1.2)


func _present(hand: Array[BoonData], level: int, pending: int, title: String, rerolls: int, may_decline: bool) -> void:
	paused = true
	area.choice.show_vitals(area.hero.health.hp, area.hero.health.max_hp)
	area.choice.present_boons(hand, area.run.build, level, pending, title, rerolls, may_decline)


func _enter(boons: Dictionary) -> void:
	var run := RunState.new(9)
	run.skills = [MetaProgress.SKILLS[0], MetaProgress.SKILLS[1]]
	run.special = MetaProgress.SPECIALS[0]
	for id: StringName in boons:
		run.build.restore(id, boons[id])
	area = BattleArea.new()
	area.setup(load("res://data/areas/echo_corridor.tres"), run, 9)
	root.add_child(area)
	area.hero.controlled = false
	await _real(1.0)
	area.hero.health.hp = 62


func _leave() -> void:
	area.hit_stop.release()
	paused = false
	area.free()
	area = null


func _pad(pressed: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_DPAD_DOWN
	event.pressed = pressed
	return event


func _size(size: Vector2i) -> void:
	DisplayServer.window_set_size(size)
	root.size = size


func _real(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _grab(state: String) -> void:
	await RenderingServer.frame_post_draw
	shots["%s_%d" % [state, root.size.x]] = root.get_texture().get_image()

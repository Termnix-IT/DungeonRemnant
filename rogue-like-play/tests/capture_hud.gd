extends SceneTree

# The fight's HUD drawn for real in the states a run brings it to: an area
# just entered by a new player, a run well under way (two skills coming
# back, a special part filled, many boons, health lost) on each kind of goal
# (time, foes, waves), little health left with the special full, every boon
# held at once, a skill just come back, and a boss with part of its health
# gone, some echo just gained. The first is at
# 1600x900; the run under way and the boss also at 1280x720 and 1920x1080,
# the run under way in English and with a gamepad's buttons too. Images go to
# .godot/hud_<state>_<width>.png. Look at them: what leads the eye, whether
# health, goal and what is ready read at a glance, cut text, and that the
# ground round her is clear. Needs a rendering display driver:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/hud-capture.log --script res://tests/capture_hud.gd

const BUILD := {
	&"thunder_blade": 3,
	&"chain_lightning": 2,
	&"whirlwind": 1,
	&"shockwave": 3,
	&"hellfire": 2,
	&"blade_speed": 4,
	&"follow_up": 1,
	&"long_reach": 2,
	&"life_feast": 1,
	&"gale_step": 2,
	&"aftershock": 1,
	&"spirit_blade": 1,
}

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
	_enter("ember_waste", RunState.new(9))
	await _real(3.4)
	await _grab("new")
	_leave()
	# A run under way, on time.
	_enter("echo_corridor", _seasoned())
	await _real(0.6)
	area.elapsed = 118.0
	_wear(62, 0.64)
	await _real(1.6)
	await _all_sizes("time")
	# The first skill coming back: its ring flares.
	area.hero.motor.skill_cooldowns_left[0] = 0.0
	await _real(0.09)
	await _grab("ready")
	area.hero.controlled = true
	Input.parse_input_event(_pad_press(true))
	await _real(0.3)
	await _grab("time_pad")
	Input.parse_input_event(_pad_press(false))
	var mouse := InputEventMouseMotion.new()
	mouse.position = Vector2(800, 450)
	mouse.relative = Vector2(40, 0)
	Input.parse_input_event(mouse)
	await _real(0.2)
	area.hero.controlled = false
	_leave()
	# The same in English: the keys are named as the HUD is built.
	TranslationServer.set_locale("en")
	_enter("echo_corridor", _seasoned())
	await _real(0.6)
	area.elapsed = 118.0
	_wear(62, 0.64)
	await _real(1.6)
	await _grab("time_en")
	_leave()
	TranslationServer.set_locale("ja")
	# On foes to fell, little health left, the special full.
	_enter("mossy_road", _seasoned())
	await _real(0.6)
	area.kills = 143
	area.run.echo += 40
	_wear(19, 1.0)
	await _real(1.6)
	await _grab("danger")
	_leave()
	# On waves, with every boon there is.
	var run := _seasoned()
	for boon in RunState.BOONS:
		run.build.restore(boon.id, boon.max_level)
	_enter("pillar_arena", run)
	await _real(3.4)
	await _grab("full")
	_leave()
	# A boss with part of its health gone.
	_enter("guardian_hall", _seasoned())
	while area.staging or area.boss_foe == null:
		await process_frame
	area.boss_foe.receive(DamageInfo.make(area.boss_foe.data.max_hp * 0.36, Vector2.UP))
	area.run.echo += 60
	_wear(71, 0.4)
	await _real(1.2)
	await _all_sizes("boss")
	_leave()
	var result := OK
	for file_name: String in shots:
		result |= (shots[file_name] as Image).save_png("res://.godot/hud_%s.png" % file_name)
	print("Captured the HUD: ", ", ".join(shots.keys()))
	quit(0 if result == OK else 1)


# A run some areas in: levels, boons, echo, two skills and a special.
func _seasoned() -> RunState:
	var run := RunState.new(9)
	run.skills = [MetaProgress.SKILLS[0], MetaProgress.SKILLS[1]]
	run.special = MetaProgress.SPECIALS[0]
	run.echo = 1240
	run.kills = 386
	for id: StringName in BUILD:
		run.build.restore(id, BUILD[id])
	run.progression.level = 14
	run.progression.exp = roundi(run.progression.required_exp() * 0.58)
	return run


# Health lost, the special part filled, and the first skill coming back.
func _wear(hp: int, special: float) -> void:
	var hero := area.hero
	hero.health.hp = hp
	hero.special_charge = hero.special.charge * special
	hero.motor.skill_cooldowns[0] = 6.0
	hero.motor.skill_cooldowns_left[0] = 5.2


func _pad_press(pressed: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_DPAD_DOWN
	event.pressed = pressed
	return event


func _all_sizes(state: String) -> void:
	await _grab(state)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_size(size)
		await _real(0.2)
		await _grab(state)
	_size(Vector2i(1600, 900))
	await _real(0.2)


func _enter(name: String, run: RunState) -> void:
	area = BattleArea.new()
	area.setup(load("res://data/areas/%s.tres" % name), run, 9)
	root.add_child(area)
	area.hero.controlled = false


func _leave() -> void:
	area.hit_stop.release()
	paused = false
	area.free()
	area = null


func _size(size: Vector2i) -> void:
	DisplayServer.window_set_size(size)
	root.size = size


# Real seconds, whatever the world's pace and whether it is stopped.
func _real(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _grab(state: String) -> void:
	await RenderingServer.frame_post_draw
	shots["%s_%d" % [state, root.size.x]] = root.get_texture().get_image()

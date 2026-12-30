extends SceneTree

# The help and the practice ground drawn for real. Parts, each of which can
# run beside the others (all of them, one after another, without a name):
#   moves    the six moves, each at a telling moment, at 1600x900
#   words    the other topics: the statuses, a level, an elite, the places
#   sizes    a move and a place at 1280x720 and 1920x1080, a place coming
#            over the fight, and the keys of a gamepad
#   english  every topic in English
#   practice the practice ground: as it opens, with a swarm called in, a
#            level's cards, the question on leaving, the help it comes back to
#   run      the help over a run, from its menu
# Images go to .godot/help_<state>_<width>.png. Look at them: whether what the
# topic is about is plain to see clear of the column and the words, whether
# the words read over it, which row is chosen, cut text, and that the practice
# ground reads as the fight. Needs a rendering display driver:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/help-<part>.log --script res://tests/capture_help.gd -- <part>

const SIZES: Array[Vector2i] = [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1920, 1080)]
const PARTS := ["moves", "words", "sizes", "english", "practice", "run"]
# When each scene shows what it is about (seconds into the scene).
const MOMENTS := {&"move": 1.0, &"strike": 1.45, &"charge": 2.0, &"dash": 1.55, &"skill": 0.95, &"special": 1.5, &"shock": 1.7, &"burn": 1.3, &"shards": 3.45, &"elite": 1.9}
var shots := {}
var main: Node
var hub
var help: HelpView


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	_size(SIZES[0])
	main = load("res://game/main.tscn").instantiate()
	main.show_prologue = false
	main.show_opening = false
	main.saving_enabled = false
	main.meta.echo = 240
	root.add_child(main)
	hub = main.get_node("Hub")
	hub.refresh(main.meta)
	help = hub.settings_page.help_view
	var asked := OS.get_cmdline_user_args()
	for part: String in PARTS:
		if asked.is_empty() or asked.has(part):
			await call("_" + part)
			TranslationServer.set_locale("ja")
			_size(SIZES[0])
	var result := OK
	for file_name: String in shots:
		result |= (shots[file_name] as Image).save_png("res://.godot/%s.png" % file_name)
	print("Captured the help: ", ", ".join(shots.keys()))
	quit(0 if result == OK else 1)


func _moves() -> void:
	for topic: Array in HelpView.TOPICS:
		if topic[2] == HelpView.MOVES:
			await _on(topic[0], "help_%s_1600" % topic[0])


func _words() -> void:
	for topic: Array in HelpView.TOPICS:
		if topic[2] != HelpView.MOVES:
			await _on(topic[0], "help_%s_1600" % topic[0])


func _sizes() -> void:
	for size in [SIZES[1], SIZES[2]]:
		_size(size)
		await _wait(0.3)
		for id: StringName in [&"dash", &"curse", &"echo"]:
			await _on(id, "help_%s_%d" % [id, size.x])
	_size(SIZES[0])
	await _on(&"special", "help_special_1600")
	help.choose(HelpView.index_of(&"echo"))
	await _wait(HelpView.WAIT + HelpView.PLACE_TIME * 0.5)
	await _grab("help_coming_1600")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_DPAD_DOWN
	button.pressed = true
	root.push_input(button)
	await _on(&"dash", "help_pad_1600")


func _english() -> void:
	TranslationServer.set_locale("en")
	hub.show_page("home")
	hub.refresh(main.meta)
	for topic: Array in HelpView.TOPICS:
		await _on(topic[0], "help_%s_english_1600" % topic[0])


func _practice() -> void:
	hub.open_help(&"strike")
	await _wait(UIMotion.WINDOW_TIME + 0.4)
	main.open_practice()
	await _wait(1.4)
	var room: PracticeRoom = main.practice
	await _grab("help_practice_open_1600")
	room.hero.controlled = false
	room._crowd(2)
	await _wait(2.6)
	await _fight(room, 2.4)
	await _grab("help_practice_swarm_1600")
	_size(SIZES[2])
	await _fight(room, 0.8)
	await _grab("help_practice_swarm_1920")
	_size(SIZES[0])
	await _fight(room, 0.3)
	room._on_gems(room.run.progression.required_exp() - room.run.progression.exp)
	for frame in 400:
		await process_frame
		if room.choice.visible and room.choice.armed:
			break
	await _wait(0.4)
	await _grab("help_practice_level_1600")
	room.choice._select(0)
	await _wait(0.8)
	room.open_menu()
	await _wait(0.5)
	await _grab("help_practice_menu_1600")
	room.menu.abort_requested.emit()
	await _wait(0.5)
	await _grab("help_practice_leave_1600")
	room.prompt.confirmed.emit()
	await _wait(1.0)
	await _grab("help_practice_back_1600")
	hub.settings_page.close_help()
	hub.show_page("home")


# Over a run, from its menu: no practice ground from here.
func _run() -> void:
	main.run_seed = 4
	hub.show_page("sortie")
	hub.sortie_page.set_out()
	while main.transition.visible:
		await process_frame
	await _wait(0.3)
	main.active_run.open_map_menu()
	main.active_run.map_menu.open_controls()
	help = main.active_run.map_menu.settings_page.help_view
	await _wait(UIMotion.WINDOW_TIME + 0.8)
	await _grab("help_in_run_1600")


# A topic with its scene at the moment that tells it, or its place at rest.
func _on(id: StringName, file_name: String) -> void:
	hub.open_help(id)
	if HelpView.shows_fight(id):
		await _stage_at(help.stage, MOMENTS[id])
	else:
		await _wait(1.0)
	await _grab(file_name)


func _size(size: Vector2i) -> void:
	DisplayServer.window_set_size(size)
	root.size = size


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


# Waits until the stage's scene has played `time` seconds.
func _stage_at(stage: FightStage, time: float) -> void:
	for frame in 1200:
		await process_frame
		if stage.area != null and stage.area._clock >= time and stage.area._clock < time + 0.5:
			return


# She fights the nearest foe for a while, as a player would.
func _fight(room: PracticeRoom, seconds: float) -> void:
	var until := Time.get_ticks_msec() + roundi(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		var aim := Vector2.RIGHT
		var near := INF
		for foe in room.foes:
			var gap: Vector2 = foe.global_position - room.hero.global_position
			if gap.length() < near:
				near = gap.length()
				aim = gap.normalized()
		room.hero.step(HeroInput.make(aim if near > 60.0 else Vector2.ZERO, aim, true), 1.0 / 60.0)
		await physics_frame


func _grab(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	shots[file_name] = root.get_texture().get_image()

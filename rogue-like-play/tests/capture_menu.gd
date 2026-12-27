extends SceneTree

# The run's menu drawn for real over a stopped fight: a run well under way
# (many boons, a difficulty step, a curse) at 1600x900, 1280x720 and
# 1920x1080 and in English, a boon turned to, one that evolves, the lesser
# ways lit, the run just begun with no boon taken, every boon held at once with
# all the curses, before the boss, over the route's gates, in the practice
# ground, and the question leaving asks. Images go to
# .godot/menu_<state>_<width>.png. Needs a rendering display driver:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/menu-capture.log --script res://tests/capture_menu.gd

const CHAPTER := "res://data/chapters/gale_woods.tres"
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
	await _open("echo_corridor", _run(BUILD, 2, 3, [&"frailty"]))
	await _grab("run")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_size(size)
		await _real(0.2)
		await _grab("run")
	_size(Vector2i(1600, 900))
	await _real(0.2)
	area.menu.boons.cells[4].grab_focus()
	await _real(0.4)
	await _grab("boon")
	for cell in area.menu.boons.cells:
		if not area.run.build.partner(cell.get_meta(&"boon")[0].id).is_empty():
			cell.grab_focus()
	await _real(0.4)
	await _grab("evolves")
	area.menu.settings_button.grab_focus()
	await _real(0.4)
	await _grab("settings_lit")
	area.menu.abort_button.grab_focus()
	await _real(0.4)
	await _grab("leave_lit")
	area.menu.abort_requested.emit()
	await _real(0.8)
	await _grab("leave")
	_close()
	await _open("ember_waste", _run({}, 0, 0, []))
	await _grab("empty")
	_close()
	var every := {}
	for boon in RunState.BOONS:
		every[boon.id] = boon.max_level
	await _open("pillar_arena", _run(every, 3, 5, [&"frailty", &"sluggish", &"thirst"]))
	await _grab("full")
	_close()
	var director := RunDirector.new()
	director.seed_value = 10
	director.chapter = load(CHAPTER)
	root.add_child(director)
	for id: StringName in BUILD.keys().slice(0, 4):
		director.run.build.restore(id, BUILD[id])
	director.show_map()
	await _real(2.0)
	director.open_map_menu()
	await _real(0.6)
	await _grab("map")
	director.free()
	var room := PracticeRoom.new()
	room.settings = GameSettings.new()
	root.add_child(room)
	await _real(1.0)
	room.open_menu()
	await _real(0.6)
	await _grab("practice")
	paused = false
	room.free()
	TranslationServer.set_locale("en")
	await _open("echo_corridor", _run(BUILD, 2, 3, [&"frailty"]))
	await _grab("english")
	_close()
	TranslationServer.set_locale("ja")
	var result := OK
	for file_name: String in shots:
		result |= (shots[file_name] as Image).save_png("res://.godot/menu_%s.png" % file_name)
	print("Captured the menu: ", ", ".join(shots.keys()))
	quit(0 if result == OK else 1)


# A run `layer` areas in, holding `build`, on a difficulty step and cursed.
func _run(build: Dictionary, layer: int, step: int, curses: Array[StringName]) -> RunState:
	var run := RunState.new(9)
	run.route = RouteMap.generate(load(CHAPTER), run.rng)
	run.layer = layer
	run.step = step
	run.skills = [MetaProgress.SKILLS[0], MetaProgress.SKILLS[1]]
	run.special = MetaProgress.SPECIALS[0]
	for id: StringName in build:
		run.build.restore(id, build[id])
	if not build.is_empty():
		run.progression.level = 14
		run.echo = 1240
	run.curses.assign(curses)
	return run


# The fight entered and well begun, then its menu opened.
func _open(name: String, run: RunState) -> void:
	area = BattleArea.new()
	area.setup(load("res://data/areas/%s.tres" % name), run, 9)
	root.add_child(area)
	area.hero.controlled = false
	await _real(3.4)
	area.open_menu()
	await _real(0.8)


func _close() -> void:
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

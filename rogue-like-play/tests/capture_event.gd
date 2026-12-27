extends SceneTree

# The stops without a fight drawn for real over the route's gates: each of the
# five as a run well under way finds it, the merchant with nothing left to
# sell her, a trade turned to, the cards it opens, the spring and the shelf
# with nothing to give, and at 1280x720,
# 1920x1080 and in English. Images go to .godot/event_<state>_<width>.png.
# Needs a rendering display driver:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/event-capture.log --script res://tests/capture_event.gd

const CHAPTER := "res://data/chapters/abyss_of_echoes.tres"
const BUILD := {&"thunder_blade": 1, &"whirlwind": 1, &"hellfire": 2, &"blade_speed": 4}

var director: RunDirector


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	TranslationServer.set_locale("ja")
	_size(Vector2i(1600, 900))
	for stop: String in ["merchant", "altar", "curse", "shelf", "spring"]:
		await _stop(stop, 130, 62, [&"frailty"] if stop == "spring" else [])
		await _grab(stop)
	await _stop("merchant", 130, 62, [])
	director.event_view.buttons[1].grab_focus()
	await _real(0.4)
	await _grab("merchant_heal")
	director.event_view.buttons[0].pressed.emit()
	await _real(1.5)
	await _grab("cards")
	await _stop("merchant", 12, 0, [])
	await _grab("merchant_dear")
	await _stop("spring", 200, 40, [&"frailty", &"sluggish", &"thirst"])
	await _grab("spring_full")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_size(size)
		await _real(0.2)
		await _grab("spring_full")
	_size(Vector2i(1600, 900))
	await _stop("spring", 200, 0, [], {})
	await _grab("spring_empty")
	await _stop("shelf", 0, 0, [], {})
	await _grab("shelf_empty")
	TranslationServer.set_locale("en")
	await _stop("shelf", 130, 62, [&"frailty"])
	await _grab("english")
	await _stop("curse", 130, 62, [&"frailty"])
	await _grab("english_curse")
	director.free()
	quit()


# A run that has come to this stop with this much echo, health and curses.
func _stop(kind: String, echo: int, hp: int, curses: Array, build: Dictionary = BUILD) -> void:
	if director != null:
		director.free()
	director = RunDirector.new()
	director.seed_value = 10
	director.chapter = load(CHAPTER)
	root.add_child(director)
	for id: StringName in build:
		director.run.build.restore(id, build[id])
	for curse: StringName in curses:
		director.run.take_curse(curse)
	director.run.echo = echo
	director.run.hp = hp
	var way: RouteMap.Waypoint = director.run.route.layers[0][0]
	way.area = load("res://data/areas/event_%s.tres" % kind)
	director.show_map()
	await _real(RouteGates.RISE_TIME + 0.5)
	director.map_view._choose(way)
	while not director.event_view.visible:
		await process_frame
	await _real(1.0)


func _size(size: Vector2i) -> void:
	DisplayServer.window_set_size(size)
	root.size = size


func _real(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _grab(state: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/event_%s_%d.png" % [state, root.size.x])

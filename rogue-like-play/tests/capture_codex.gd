extends SceneTree

# The bestiary drawn for real, state by state. "foes": the first foe as the
# page opens (at 1600x900, 1280x720 and 1920x1080), then a foe met of the
# crowd, one mid-turn, one not met (a black shape, nothing told), an elite,
# a boss, the one with the most told of it, and that one in English.
# "fights": a foe hunting, standing beside her, an elite's blow from its
# warning to its landing and from close by, and a boss's attacks. Images go
# to .godot/codex_<state>_<width>.png. Look at them: whether the foe leads
# the eye, whether the words read over the place, that a foe not met shows
# no painted detail, that the fight melts into the place, and any cut text.
# Needs a rendering display driver; both parts can run side by side:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/codex-foes.log --script res://tests/capture_codex.gd -- foes
#   godot --path . --rendering-method gl_compatibility --log-file .godot/codex-fights.log --script res://tests/capture_codex.gd -- fights

const SIZES: Array[Vector2i] = [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1920, 1080)]
const MET: Array[StringName] = [
	&"wandering_sentinel", &"dashing_rat", &"mud_swell", &"crystal_turret", &"brood_nest", &"moss_sentinel", &"gale_rat",
	&"skeleton", &"wisp", &"blood_rat", &"raging_charger", &"gale_warden", &"ruin_king", &"gale_wolf_king",
]
var shots := {}
var hub
var codex: HubCodex


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	var main: Node = load("res://game/main.tscn").instantiate()
	main.show_prologue = false
	main.show_opening = false
	main.saving_enabled = false
	for id in MET:
		main.meta.met[id] = true
	# Two of them met since the bestiary was last opened: marked new.
	main.meta.noted = main.meta.met.duplicate()
	main.meta.noted.erase(&"gale_rat")
	main.meta.noted.erase(&"ruin_king")
	root.add_child(main)
	hub = main.get_node("Hub")
	hub.refresh(main.meta)
	codex = hub.codex_page
	if "fights" in OS.get_cmdline_user_args():
		await _fights()
	else:
		await _foes(main.meta)
	var result := OK
	for file_name: String in shots:
		result |= (shots[file_name] as Image).save_png("res://.godot/%s.png" % file_name)
	print("Captured the bestiary: ", ", ".join(shots.keys()))
	quit(0 if result == OK else 1)


func _foes(meta: MetaProgress) -> void:
	for size in SIZES:
		await _open(size)
		await _grab("codex_open_%d" % size.x)
	await _open(SIZES[0])
	_show("moss_sentinel")
	await create_timer(0.7).timeout
	await _grab("codex_met_1600")
	_show("gale_rat")
	await create_timer(0.08).timeout
	await _grab("codex_turning_1600")
	for id: String in ["spore_swell", "raging_charger", "gale_wolf_king"]:
		_show(id)
		await create_timer(0.7).timeout
		await _grab("codex_%s_1600" % {"spore_swell": "unmet", "raging_charger": "elite", "gale_wolf_king": "boss"}[id])
	meta.met[&"master_of_echoes"] = true
	_show("master_of_echoes")
	await create_timer(0.7).timeout
	await _grab("codex_most_1600")
	TranslationServer.set_locale("en")
	hub.show_page("home")
	hub.refresh(meta)
	await _open(SIZES[1])
	await _grab("codex_english_1280")


func _fights() -> void:
	await _open(SIZES[0])
	_show("dashing_rat")
	codex.choose_motion(1)
	await create_timer(2.6).timeout
	await _grab("codex_watch_hunt_1600")
	codex.choose_motion(2)
	await create_timer(0.8).timeout
	await _grab("codex_watch_still_1600")
	_show("raging_charger")
	codex.choose_motion(3)
	await create_timer(0.8 + 0.35).timeout
	await _grab("codex_watch_warning_1600")
	await create_timer(0.5).timeout
	await _grab("codex_watch_blow_1600")
	codex.toggle_close()
	await create_timer(1.0).timeout
	await _grab("codex_watch_close_1600")
	codex.toggle_close()
	_show("ruin_king")
	codex.choose_motion(5)
	await create_timer(0.8 + 0.7).timeout
	await _grab("codex_watch_boss_1600")
	await _open(SIZES[2])
	_show("gale_wolf_king")
	codex.choose_motion(4)
	await create_timer(0.8 + 0.5).timeout
	await _grab("codex_watch_boss_1920")


func _open(size: Vector2i) -> void:
	DisplayServer.window_set_size(size)
	root.size = size
	await create_timer(0.3).timeout
	hub.show_page("codex")
	await create_timer(UIMotion.WINDOW_TIME + 0.6).timeout


func _show(id: String) -> void:
	codex.go_to(FoeCatalog.FOES.find(load("res://data/foes/%s.tres" % id)))


func _grab(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	shots[file_name] = root.get_texture().get_image()

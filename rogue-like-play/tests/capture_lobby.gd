extends SceneTree

# The lobby drawn for real, each of its names chosen in turn, at 1600x900,
# 1280x720 and 1920x1080, in Japanese and in English; then, at 1600x900, a
# line of hers, nothing to tell (no echo, no news), the names on their way in,
# one name growing as another lets go, and the upgrades' page with the echo in
# its corner. Images go to .godot/lobby_<what>.png. Look at them: which name is
# read first, whether the hall behind it answers, and any words cut or crossed.
# Needs a rendering display driver; a part of it alone with ja, en or moments:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/lobby-capture.log --script res://tests/capture_lobby.gd [-- ja|en|moments]

const SIZES: Array[Vector2i] = [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1920, 1080)]
var part := ""


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	var asked := OS.get_cmdline_user_args()
	part = asked[0] if not asked.is_empty() else ""
	for language in ["ja", "en"]:
		if part in ["", language]:
			await _entries(language)
	if part in ["", "moments"]:
		await _moments()
	quit()


# The base is built in the language it is opened in.
func _open(language: String) -> Node:
	TranslationServer.set_locale(language)
	var main: Node = load("res://game/main.tscn").instantiate()
	main.show_prologue = false
	main.show_opening = false
	main.saving_enabled = false
	main.meta.echo = 240
	main.meta.runs = 6
	for upgrade in MetaProgress.UPGRADES:
		if upgrade.effect == &"skill_unlock":
			main.meta.ranks[upgrade.id] = 1
			break
	main.meta.met[&"dashing_rat"] = true
	main.meta.met[&"wandering_sentinel"] = true
	root.add_child(main)
	main.get_node("Hub").refresh(main.meta)
	return main


func _size(to: Vector2i) -> void:
	DisplayServer.window_set_size(to)
	root.size = to
	await _wait(0.2)


func _entries(language: String) -> void:
	var main := _open(language)
	var hub = main.get_node("Hub")
	for size in SIZES:
		await _size(size)
		for index in HubLobby.ENTRIES.size():
			hub.home_page.buttons[index].grab_focus()
			await _wait(HubHall.FOCUS_TIME * 2.0 + 0.1)
			await _grab("%s_%s_%d" % [HubLobby.ENTRIES[index][0], language, size.x])
	main.free()


func _moments() -> void:
	var main := _open("ja")
	var hub = main.get_node("Hub")
	var lobby: HubLobby = hub.home_page
	await _size(SIZES[0])
	lobby.talk()
	await _wait(0.5)
	await _grab("talk")
	lobby.present(false)
	await _wait(HubLobby.MENU_IN * 0.3)
	await _grab("coming")
	await _wait(1.0)
	lobby.buttons[1].grab_focus()
	await _wait(UIMotion.SELECT_TIME * 0.4)
	await _grab("turning")
	main.meta.echo = 12450
	hub.refresh(main.meta)
	hub.show_page("upgrade")
	await _wait(UIMotion.WINDOW_TIME + 0.5)
	await _grab("upgrade_page")
	main.meta.echo = 0
	main.meta.met.clear()
	main.meta.ranks.clear()
	hub.refresh(main.meta)
	hub.show_page("home")
	await _wait(UIMotion.WINDOW_TIME + 0.5)
	await _grab("quiet")
	main.free()


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _grab(what: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/lobby_%s.png" % what)
	# Saving holds the frame up: a wait begun in it would run out before the
	# scene has moved.
	await process_frame
	await process_frame

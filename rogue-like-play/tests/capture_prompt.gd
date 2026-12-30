extends SceneTree

# The question asked before leaving (ChoicePrompt), in each of its places, as
# the player sees it: .godot/prompt_<place>_<width>.png. Run with a real
# display, a part at a time:
#   godot --path . --rendering-method gl_compatibility --script res://tests/capture_prompt.gd -- <part>
# base (the lobby and the settings), run (the gates and the fight, at every
# size), words (few and many boons, no echo, English).

const SIZES := [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1920, 1080)]

var main: Node
var hub: Node


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	_size(SIZES[0])
	main = load("res://game/main.tscn").instantiate()
	main.show_prologue = false
	main.show_opening = false
	main.saving_enabled = false
	main.meta.echo = 240
	root.add_child(main)
	hub = main.get_node("Hub")
	hub.refresh(main.meta)
	await _wait(0.8)
	match OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "run":
		"base":
			await _base()
		"run":
			await _run()
		"words":
			await _words()
	quit()


func _base() -> void:
	for size in SIZES:
		_size(size)
		await _wait(0.3)
		hub.ask_quit()
		await _wait(0.9)
		await _grab("lobby_%d" % size.x)
		hub.quit_prompt.canceled.emit()
		await _wait(0.9)
	_size(SIZES[0])
	await _wait(0.2)
	await _grab("lobby_back_1600")
	hub.show_page("settings")
	hub.settings_page.choose(HubSettings.QUIT_ROW)
	await _wait(0.6)
	hub.settings_page.accept()
	await _wait(0.9)
	await _grab("settings_1600")
	hub.settings_page.quit_prompt.canceled.emit()
	await _wait(0.9)
	await _grab("settings_back_1600")


func _set_out() -> RunDirector:
	main.run_seed = 4
	hub.show_page("sortie")
	hub.sortie_page.set_out()
	while main.transition.visible:
		await process_frame
	await _wait(0.9)
	var run: RunDirector = main.active_run
	run.run.echo = 84
	run.run.progression.level = 7
	_hold(run, 7)
	return run


# The first `count` boons, held.
func _hold(run: RunDirector, count: int) -> void:
	for boon: BoonData in run.run.build.pool.slice(0, count):
		run.run.build.restore(boon.id, 1)


func _enter(run: RunDirector) -> void:
	run.map_view._choose(run.map_view.current[0])
	while run.area == null:
		await process_frame
	await _wait(3.5)


func _run() -> void:
	var run := await _set_out()
	run.open_map_menu()
	run._ask_abandon()
	await _wait(0.9)
	await _grab("map_1600")
	run.map_prompt.canceled.emit()
	await _wait(0.2)
	run.map_menu.resume()
	await _enter(run)
	run.area.open_menu()
	for size in SIZES:
		_size(size)
		await _wait(0.2)
		run.area._ask_abandon()
		await _wait(0.9)
		await _grab("fight_%d" % size.x)
		run.area.prompt.accept_button.grab_focus()
		await _wait(0.9)
		await _grab("fight_leave_%d" % size.x)
		run.area.prompt.canceled.emit()
		run.area.menu.open_settings()
		run.area.menu.settings_page.ask_quit()
		await _wait(0.9)
		run.area.menu.settings_page.quit_prompt.accept_button.grab_focus()
		await _wait(0.9)
		await _grab("quit_%d" % size.x)
		run.area.menu.settings_page.quit_prompt.canceled.emit()
		await _wait(0.3)
		await _grab("quit_back_%d" % size.x)
		run.area.menu.back()


func _words() -> void:
	var run := await _set_out()
	await _enter(run)
	run.area.open_menu()
	run.run.echo = 0
	await _ask(run, "no_echo")
	run.run.echo = 12840
	_hold(run, 24)
	await _ask(run, "many")
	TranslationServer.set_locale("en")
	await _ask(run, "english")
	run.area.menu.open_settings()
	run.area.menu.settings_page.ask_quit()
	await _wait(0.9)
	await _grab("english_quit_1600")


func _ask(run: RunDirector, state: String) -> void:
	run.area._ask_abandon()
	await _wait(0.9)
	await _grab("%s_1600" % state)
	run.area.prompt.canceled.emit()
	await _wait(0.2)


func _size(size: Vector2i) -> void:
	DisplayServer.window_set_size(size)
	root.size = size


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _grab(state: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/prompt_%s.png" % state)

extends SceneTree

# The settings drawn for real, state by state. Parts, each of which can run
# beside the others (all of them, one after another, without a name):
#   sizes   the page as it opens and the shake as it is struck, at 1600x900,
#           1280x720 and 1920x1080
#   rows    a volume turned down, everything silenced, the shake before its
#           blow and off, the screen, the language, the help's row, the end
#   hud     the controls guide and the boons over the field, on and off, and
#           the moment the field starts over
#   english the volumes, the shake, the guide and the end of the game in English
#   run     the page over a run from the dungeon's menu: a volume, the
#           boons, the end of the game
# Images go to .godot/settings_<state>_<width>.png. Look at them: whether the
# row under the cursor stands out, whether the field shows what the setting
# does, whether the words read on the hall and over the field, and any cut
# text. Needs a rendering display driver:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/settings-<part>.log --script res://tests/capture_settings.gd -- <part>

const SIZES: Array[Vector2i] = [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1920, 1080)]
const PARTS := ["sizes", "rows", "hud", "english", "run"]
# When the beast's slam lands on her in the shake's scene.
var struck: float = 0.5 + StageScenes.CHARGER.attacks[0].windup + 0.06
var shots := {}
var main: Node
var hub
var page: HubSettings


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	var asked := Array(OS.get_cmdline_user_args())
	main = load("res://game/main.tscn").instantiate()
	main.show_prologue = false
	main.show_opening = false
	main.saving_enabled = false
	main.meta.echo = 240
	root.add_child(main)
	hub = main.get_node("Hub")
	hub.refresh(main.meta)
	page = hub.settings_page
	_window(SIZES[0])
	for part: String in PARTS:
		if asked.is_empty() or asked.has(part):
			await call("_" + part)
	var result := OK
	for file_name: String in shots:
		result |= (shots[file_name] as Image).save_png("res://.godot/%s.png" % file_name)
	print("Captured the settings: ", ", ".join(shots.keys()))
	quit(0 if result == OK else 1)


func _sizes() -> void:
	for size in SIZES:
		_window(size)
		await create_timer(0.3).timeout
		await _open()
		await _grab("settings_open_%d" % size.x)
		page.choose(HubSettings.SHAKE_ROW)
		await _stage_at(struck)
		await _grab("settings_shake_%d" % size.x)
	_window(SIZES[0])


func _rows() -> void:
	await _open()
	page.put(1, 55)
	await _on(1, "volume")
	page.put(1, 80)
	page.put(0, 0)
	await _on(0, "muted")
	page.put(0, 100)
	page.choose(HubSettings.SHAKE_ROW)
	await _stage_at(1.0)
	await _grab("settings_shake_warning_1600")
	page.put(HubSettings.SHAKE_ROW, 2)
	await _stage_at(struck)
	await _grab("settings_shake_off_1600")
	page.put(HubSettings.SHAKE_ROW, 0)
	await _on(HubSettings.DISPLAY_ROW, "screen")
	await _on(HubSettings.LANGUAGE_ROW, "language")
	await _on(HubSettings.HELP_ROW, "help")
	await _on(HubSettings.QUIT_ROW, "quit")


func _hud() -> void:
	await _open()
	page.choose(HubSettings.CONTROLS_ROW)
	await _stage_at(1.0)
	await _grab("settings_guide_1600")
	page.put(HubSettings.CONTROLS_ROW, 1)
	await _on(HubSettings.CONTROLS_ROW, "guide_off")
	page.put(HubSettings.CONTROLS_ROW, 0)
	await _on(HubSettings.BOONS_ROW, "boons")
	page.put(HubSettings.BOONS_ROW, 1)
	await _on(HubSettings.BOONS_ROW, "boons_off")
	page.put(HubSettings.BOONS_ROW, 0)
	# The scene starting over: the last picture fades over the new one.
	await _stage_at(4.95)
	for frame in 40:
		await process_frame
		if page.stage.area._clock < 1.0:
			break
	await create_timer(FightStage.DISSOLVE * 0.4).timeout
	await _grab("settings_dissolve_1600")


func _english() -> void:
	TranslationServer.set_locale("en")
	hub.show_page("home")
	hub.refresh(main.meta)
	await _open()
	await _grab("settings_english_1600")
	page.choose(HubSettings.CONTROLS_ROW)
	await _stage_at(1.0)
	await _grab("settings_english_guide_1600")
	await _on(HubSettings.QUIT_ROW, "english_quit")
	TranslationServer.set_locale("ja")


# Over a run, from the dungeon's menu: no veil of its own, no language.
func _run() -> void:
	main.run_seed = 4
	hub.show_page("sortie")
	hub.sortie_page.set_out()
	await create_timer(1.6).timeout
	var menu: DungeonMenu = main.active_run.map_menu
	main.active_run.open_map_menu()
	menu.open_settings()
	page = menu.settings_page
	await create_timer(UIMotion.WINDOW_TIME + 0.6).timeout
	await _grab("settings_run_1600")
	page.choose(HubSettings.BOONS_ROW)
	await _stage_at(1.0)
	await _grab("settings_run_boons_1600")
	await _on(HubSettings.QUIT_ROW, "run_quit")


func _window(size: Vector2i) -> void:
	DisplayServer.window_set_size(size)
	root.size = size


func _open() -> void:
	hub.show_page("settings")
	await create_timer(UIMotion.WINDOW_TIME + 0.7).timeout


# A row as it stands once the cursor has rested on it.
func _on(row: int, state: String) -> void:
	page.choose(row)
	await create_timer(0.8).timeout
	await _grab("settings_%s_1600" % state)


# Waits until the field has come up and its scene has played `time` seconds.
func _stage_at(time: float) -> void:
	for frame in 900:
		await process_frame
		if page.field >= 1.0 and page.stage.area != null and page.stage.area._clock >= time:
			return


func _grab(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	shots[file_name] = root.get_texture().get_image()

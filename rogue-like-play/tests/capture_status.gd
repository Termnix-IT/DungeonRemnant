extends SceneTree

# The status page drawn for real, state by state: the first skill's slot as
# it opens (at 1600x900, 1280x720 and 1920x1080), then at 1600x900 the cursor
# on a skill set in the other slot (the two would change places), on a free
# skill, on one not learned, the slots flaring just after an equip, a weapon
# beside the one held, the special's slot with nothing learned and with a
# move, an empty slot, her figures, and the page in English, where the hub is
# built anew as the game does for another language. Images go to
# .godot/status_<state>_<width>.png. Look at them: what the eye meets first,
# whether the move is seen whole in the window, which slot and thing are
# chosen, and any cut or touching text. Needs a rendering display driver:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/status-capture.log --script res://tests/capture_status.gd

const SIZES: Array[Vector2i] = [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1920, 1080)]
# When a skill has just been let go on the stage.
const IN_USE := 0.98
var shots := {}


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	var main := _main()
	var hub = main.get_node("Hub")
	var status: HubStatus = hub.status_page
	for size in SIZES:
		DisplayServer.window_set_size(size)
		root.size = size
		await create_timer(0.3).timeout
		hub.show_page("status")
		await create_timer(UIMotion.WINDOW_TIME + 0.7).timeout
		await _grab("status_build_%d" % size.x)
	DisplayServer.window_set_size(SIZES[0])
	root.size = SIZES[0]
	hub.show_page("status")
	await create_timer(UIMotion.WINDOW_TIME + 0.5).timeout
	for pair: Array in [[&"thunder_flash", "swap"], [&"swallow_cut", "replace"], [&"blaze_ring", "unknown"]]:
		await _show(status, pair[0], IN_USE)
		await _grab("status_%s_1600" % pair[1])
	# The slots flaring: just after an equip was saved.
	await _show(status, &"swallow_cut", 0.3)
	status.seal()
	await create_timer(0.12).timeout
	await _grab("status_moment_1600")
	status.turn_to(HubStatus.ATTACK_SLOT)
	await _show(status, &"spear", 3.2)
	await _grab("status_weapon_1600")
	status.turn_to(HubStatus.SPECIAL_SLOT)
	await create_timer(0.6).timeout
	await _grab("status_sealed_1600")
	main.meta.ranks["learn_echo_burst"] = 1
	main.meta.loadout = [&"slam", &""] as Array[StringName]
	hub.refresh(main.meta)
	await _show(status, &"echo_burst", 1.75)
	await _grab("status_special_1600")
	status.turn_to(2)
	await create_timer(IN_USE).timeout
	await _grab("status_empty_1600")
	status.toggle_details()
	await create_timer(0.6).timeout
	await _grab("status_figures_1600")
	# In English: the longer words keep to their places, and nothing is cut.
	main.free()
	TranslationServer.set_locale("en")
	main = _main()
	hub = main.get_node("Hub")
	status = hub.status_page
	hub.show_page("status")
	await create_timer(UIMotion.WINDOW_TIME + 0.2).timeout
	await _show(status, &"thunder_flash", IN_USE)
	await _grab("status_english_1600")
	status.turn_to(HubStatus.ATTACK_SLOT)
	await _show(status, &"spear", 1.0)
	await _grab("status_english_weapon_1600")
	status.toggle_details()
	await create_timer(0.6).timeout
	await _grab("status_english_figures_1600")
	var result := OK
	for file_name: String in shots:
		result |= (shots[file_name] as Image).save_png("res://.godot/%s.png" % file_name)
	print("Captured the status: ", ", ".join(shots.keys()))
	quit(0 if result == OK else 1)


func _grab(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	shots[file_name] = root.get_texture().get_image()


func _main() -> Node:
	var main: Node = load("res://game/main.tscn").instantiate()
	main.show_prologue = false
	main.show_opening = false
	main.saving_enabled = false
	main.meta.echo = 240
	for id: String in ["echo_lantern", "sturdy_body", "double_dash", "learn_thunder_flash", "learn_swallow_cut", "learn_spear"]:
		main.meta.ranks[id] = 1
	main.meta.loadout = [&"slam", &"thunder_flash"] as Array[StringName]
	root.add_child(main)
	main.get_node("Hub").refresh(main.meta)
	return main


# The cursor on a thing, and `time` seconds of it in use.
func _show(status: HubStatus, id: StringName, time: float) -> void:
	status.move_cursor(status.entry_ids().find(id))
	await create_timer(HubStatus.WATCH_WAIT + time).timeout

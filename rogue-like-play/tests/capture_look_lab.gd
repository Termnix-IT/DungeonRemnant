extends SceneTree

# The looks on trial (world/areas/look_lab.tscn) as stills of one held
# moment: the posed scene is stopped once, at the instant its blow lands,
# with the clock, the effects and the view fixed, and only the looks are
# changed from still to still. So whatever differs between two stills of a
# place is the look's doing. In the first place each look is drawn alone,
# then all together, then the shock at three moments of its life, close views
# of the rigs, and the screen with its HUD; in the other six, the scene as it
# is and with every look but the shock. Turned all off again, the scene must
# be the one it began as (to a step in 255: a rig's skin rounds either way).
#
# Images go to .godot/look_lab/<renderer>_<place>_<look>.png at 1600x900.
# Needs a rendering display driver; the game's own renderer first, then the
# one older PCs fall back to:
#   godot --path . --log-file .godot/look-lab-capture.log --script res://tests/capture_look_lab.gd
#   godot --path . --rendering-method gl_compatibility --log-file .godot/look-lab-capture.log --script res://tests/capture_look_lab.gd

const SCENE := "res://world/areas/look_lab.tscn"
const FOLDER := "res://.godot/look_lab"
const PLACES: Array[String] = ["slate", "moss", "ember", "sanctum", "grove", "crypt", "abyss"]
const LOOKS: Array[String] = ["foe_light", "hit_core", "stone_relief", "shock"]
const CLOSE_ZOOM := 2.6
var lab: Node2D
var method := ""
var failed := false


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	root.size = Vector2i(1600, 900)
	method = RenderingServer.get_current_rendering_method()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for place in PLACES.size():
		await _open(place)
		var name := PLACES[place]
		var before := await _still(name + "_now", [])
		if place == 0:
			for look in LOOKS:
				await _still("%s_%s" % [name, look], [look])
			await _still(name + "_all", LOOKS)
			await _shock_moments(name)
			await _close_views(name)
			await _with_hud(name)
		else:
			await _still(name + "_all", LOOKS.slice(0, 3))
		var after := await _still("", [])
		if before.compute_image_metrics(after, false)["max"] > 1.0:
			after.save_png("%s/%s_%s_off_again.png" % [FOLDER, method, name])
			push_error("%s: with every look off again, the scene is not what it was" % name)
			failed = true
		paused = false
		lab.free()
	print("Captured the looks on trial with %s: %s" % [method, ProjectSettings.globalize_path(FOLDER)])
	quit(1 if failed else 0)


# The posed scene in one of the places, stopped as its blow lands.
func _open(place: int) -> void:
	seed(7)
	lab = load(SCENE).instantiate()
	lab.theme = place
	lab.seed_value = 21
	lab.beating = false
	root.add_child(lab)
	lab.hero.controlled = false
	lab.hud.hide()
	lab.get_node(^"Keys").hide()
	for at: Vector2 in [Vector2(610, 690), Vector2(860, 560), Vector2(1190, 470), Vector2(900, 200)]:
		lab.gems.drop(at, 1)
	# Past her arrival (the veil open, the view drawn back).
	await create_timer(1.6).timeout
	lab.camera_held = true
	lab.camera.position_smoothing_enabled = false
	lab.camera.global_position = lab.VIEW_SPOT
	await physics_frame
	await physics_frame
	lab.beat()
	Vfx.slash(lab.effects, lab.HERO_SPOT + CombatArea.BODY_MIDDLE, Vector2.RIGHT, 78.0, 150.0, CombatArea.FLASH_TINTS[&"slash"], 1.0, 1.0)
	Vfx.bolt(lab.effects, Vector2(940, 520), Vector2(1190, 560), CombatArea.LIGHTNING)
	paused = true
	lab.camera.offset = Vector2.ZERO
	# Stepped by no one, she (and her light) is drawn part of the way from
	# where she was put.
	lab.hero.view.position = Vector2.ZERO
	lab.ground.follow(lab.HERO_SPOT, lab.VIEW_SPOT)
	lab.hero.set_process(false)
	lab.set_process(false)
	lab.ground.set_process(false)
	# The sparks fly on in a stopped world.
	lab.sparks.process_mode = Node.PROCESS_MODE_DISABLED
	lab.ground._clock = 3.0
	for flash: Array in lab.ground._flashes:
		flash[4] = flash[5] * 0.9
	lab.ground._send()
	for effect in lab.effects.get_children():
		if effect is Vfx:
			effect.look.set_shader_parameter(&"seed", 0.37)
			effect.look.set_shader_parameter(&"age", 0.3)


# One still with only these looks on; the image, kept in a file if named.
func _still(file_name: String, looks: Array, moment: float = 0.35) -> Image:
	for look in LOOKS:
		lab.set(look, look in looks)
	lab.refresh()
	lab.send_wave(lab.BLOW_SPOT + CombatArea.BODY_MIDDLE, 300.0)
	if lab.shock:
		lab.wave_age = moment
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if file_name != "" and image.save_png("%s/%s_%s.png" % [FOLDER, method, file_name]) != OK:
		failed = true
	return image


func _shock_moments(name: String) -> void:
	for moment: float in [0.15, 0.4, 0.7]:
		await _still("%s_shock_%d" % [name, roundi(moment * 100.0)], ["shock"], moment)


# The rigs near to: the struck charger, the warden by the fire, the king in
# the dark.
func _close_views(name: String) -> void:
	var views := {"charger": Vector2(1090, 300), "warden": Vector2(590, 510), "king": Vector2(1130, 570)}
	for view: String in views:
		lab.camera.zoom = Vector2.ONE * CLOSE_ZOOM
		lab.camera.global_position = views[view]
		await _still("%s_%s_now" % [name, view], [])
		await _still("%s_%s_foes" % [name, view], ["foe_light", "hit_core"])
	lab.camera.zoom = Vector2.ONE * CombatArea.CAMERA_ZOOM
	lab.camera.global_position = lab.VIEW_SPOT


func _with_hud(name: String) -> void:
	lab.hud.show()
	lab.get_node(^"Keys").show()
	await _still(name + "_screen", LOOKS, 0.6)
	lab.hud.hide()
	lab.get_node(^"Keys").hide()

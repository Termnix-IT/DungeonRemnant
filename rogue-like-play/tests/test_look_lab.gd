extends SceneTree

# The look lab (world/areas/look_lab.gd): each look on trial goes on and off
# by its key and leaves nothing behind it, every kind of foe takes the lab's
# light, the scene turns from posed to crowd to rival and back, and the
# shipped areas have none of it.

const LAB := "res://world/areas/look_lab.tscn"
var checks := 0
var failures := 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


func _initialize() -> void:
	call_deferred("run_tests")


func run_tests() -> void:
	await _shipped()
	await _looks()
	await _scenes()
	print("Look lab tests: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		root.push_input(event)
	await physics_frame
	await process_frame


func _open(path: String) -> Node2D:
	var area: Node2D = load(path).instantiate()
	area.seed_value = 21
	root.add_child(area)
	await physics_frame
	await process_frame
	return area


# The picture nodes of a foe that take a material.
func _pictures(foe: Foe) -> Array:
	return [foe.view.sprite] if foe.view.sprite != null else foe.view.rig.find_children("*", "Polygon2D", true, false)


func _bare(foe: Foe) -> bool:
	return _pictures(foe).all(func(part: CanvasItem) -> bool: return part.material == null)


# The sandbox, and so every shipped area, draws with none of the looks.
func _shipped() -> void:
	var sandbox := await _open("res://world/areas/sandbox.tscn")
	var foe: Foe = sandbox.spawn_foe(load("res://data/foes/wandering_sentinel.tres"), sandbox.hero.global_position + Vector2(200, 0))
	foe.on_screen = true
	sandbox._shade_foes()
	check(sandbox.ground._floor.shader == AreaGround.FLOOR_SHADER and sandbox.ground._floor.get_shader_parameter(&"relief") == null, "The shipped floor has no relief")
	check(not AreaGround.FLOOR_SHADER.code.contains("#define RELIEF"), "The shipped floor is compiled without the lab's part")
	check(_bare(foe) and is_equal_approx(foe.view.modulate.r, sandbox.ground.shade_at(foe.global_position)), "A shipped foe is shaded by her distance and wears no material")
	sandbox.free()


func _looks() -> void:
	var lab := await _open(LAB)
	check(lab.posed and lab.foes.size() == lab.CAST.size() and not lab.director.running, "It opens on the posed scene")
	check(lab.foes.any(func(foe: Foe) -> bool: return foe.data.boss) and lab.foes.any(func(foe: Foe) -> bool: return foe.data.elite), "A boss and an elite stand in it")
	check(lab.foes.all(_bare) and lab.ground._floor.shader == AreaGround.FLOOR_SHADER, "Nothing is on at first")
	await _press(KEY_F1)
	check(lab.foe_light and not lab.foes.any(_bare), "F1 puts the light on every foe, baked or rigged")
	check(lab.foes.all(func(foe: Foe) -> bool: return foe.view.modulate == Color.WHITE), "The light takes the place of the shade by distance")
	await _press(KEY_F1)
	check(lab.foes.all(_bare), "F1 again takes it off")
	await _press(KEY_F2)
	check(lab.hit_core and not lab.foes.any(_bare) and is_equal_approx(lab._foe_look.get_shader_parameter(&"held"), 0.0), "F2 turns struck bodies white without the light")
	await _press(KEY_F2)
	await _press(KEY_F3)
	check(lab.stone_relief and lab.ground._floor.shader != AreaGround.FLOOR_SHADER, "F3 gives the paving its relief")
	check(lab.ground._floor.get_shader_parameter(&"stone") != null, "The floor keeps its stone under it")
	await _press(KEY_F3)
	check(lab.ground._floor.shader == AreaGround.FLOOR_SHADER, "F3 again gives the shipped floor back")
	lab.beating = false
	lab.beat()
	check(lab.wave_age >= 1.0, "No shock while it is off")
	await _press(KEY_F4)
	lab.beat()
	check(lab.wave_age < 1.0, "F4: a great blow sends a shock")
	lab.wave_age = 1.0
	lab.shake_scale = 0.0
	lab.beat()
	check(lab.wave_age >= 1.0, "With the screen's shake set to none, no shock")
	lab.free()


func _scenes() -> void:
	var lab := await _open(LAB)
	await _press(KEY_F1)
	await _press(KEY_1)
	check(not lab.posed and lab.director.running and lab.director.fixed_alive == 12, "A number key lets the crowd in")
	for index in lab.RIVALS.size():
		await _press(KEY_F7)
		var rival: Foe = lab.foes[0]
		check(lab.foes.size() == 1 and not lab.director.running and String(rival.data.id) == lab.RIVALS[index] and not _bare(rival), "F7 brings %s alone, in the light" % lab.RIVALS[index])
		if rival.data.boss:
			rival._enter_phase_two()
			rival._fall()
			await physics_frame
			lab.hit_stop.release()
	await _press(KEY_F6)
	check(lab.posed and lab.foes.size() == lab.CAST.size(), "F6 goes back to the posed scene")
	lab.hit_stop.release()
	lab.free()

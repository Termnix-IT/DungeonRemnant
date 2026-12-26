extends SceneTree

# The scenes the help, the settings and the status show (StageScenes), each
# drawn for real on a FightStage at four moments, as sheets: one row a scene,
# time going right. Images go to .godot/stage_scenes.png and, for the things
# she can carry, .godot/stage_gear.png. Needs a rendering display driver:
#   godot --path . --rendering-method gl_compatibility --log-file .godot/stage-capture.log --script res://tests/capture_stage.gd

const MOMENTS: Array[float] = [0.9, 1.7, 2.6, 3.6]
const WEAPON_MOMENTS: Array[float] = [0.8, 1.3, 1.9, 3.1]
const MOVE_MOMENTS: Array[float] = [0.75, 0.9, 1.05, 1.4]
const CELL := Vector2i(480, 270)
const SCENES: Array[StringName] = [&"move", &"strike", &"charge", &"dash", &"skill", &"special", &"shards", &"shake", &"sounds"]


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Capture requires a rendering display driver.")
		quit(1)
		return
	root.size = Vector2i(1600, 900)
	var back := ColorRect.new()
	back.color = Color(0.03, 0.035, 0.05)
	root.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := FightStage.new()
	root.add_child(stage)
	stage.position = Vector2(80.0, 60.0)
	var rows := []
	for index in SCENES.size():
		rows.append([StageScenes.scene(SCENES[index]), index % AreaGround.THEMES.size(), 520.0, MOMENTS])
	var result := await _sheet(stage, rows, Vector2(960.0, 540.0), "stage_scenes")
	# The things she can carry, each at the size the status shows it.
	rows = []
	for data: Resource in MetaProgress.WEAPONS + MetaProgress.SKILLS + MetaProgress.SPECIALS:
		var shown := StageScenes.gear(data.id, MetaProgress.WEAPONS[rows.size() % 3])
		rows.append([shown[0], 0, shown[1], WEAPON_MOMENTS if data is Moveset else MOVE_MOMENTS])
	result |= await _sheet(stage, rows, HubStatus.STAGE.size, "stage_gear")
	stage.halt()
	print("Captured the stage's scenes: stage_scenes, stage_gear")
	quit(0 if result == OK else 1)


# A row each: [scene, theme, world px across, the moments].
func _sheet(stage: FightStage, rows: Array, room: Vector2, file_name: String) -> int:
	stage.size = room
	var sheet := Image.create(CELL.x * MOMENTS.size(), CELL.y * rows.size(), false, Image.FORMAT_RGBA8)
	for row in rows.size():
		stage.show_scene(rows[row][0], rows[row][1], rows[row][2])
		var began := Time.get_ticks_msec()
		var moments: Array = rows[row][3]
		for column in moments.size():
			while (Time.get_ticks_msec() - began) / 1000.0 < moments[column]:
				await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image().get_region(Rect2i(Vector2i(stage.position), Vector2i(room)))
			shot.convert(Image.FORMAT_RGBA8)
			shot.resize(CELL.x, roundi(CELL.x * room.y / room.x), Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, shot.get_size()), Vector2i(column * CELL.x, row * CELL.y))
	return sheet.save_png("res://.godot/%s.png" % file_name)

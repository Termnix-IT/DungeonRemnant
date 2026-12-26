class_name SheetEffect
extends AnimatedSprite2D

# An effect played once from a sheet of a filmed one (made by
# tools/vfx_pipeline): pictures on black, added to the scene as light, so
# the black adds nothing. Like a Vfx it runs on the world's clock (a hit's
# stop holds it), is only seen, and frees itself at its end.

# The sheets' cells are this wide and high (`cell` in the manifest).
const CELL := 256
const CUT: Shader = preload("res://combat/vfx/sheet_cut.gdshader")

static var _films: Dictionary = {}

# How long it lasts (seconds) and how far through it is.
var life := 0.3
var age := 0.0
var look: ShaderMaterial


# The sheet's cells in reading order, as an animation that does not loop.
static func film(sheet: Texture2D, fps: float) -> SpriteFrames:
	var key := [sheet, fps]
	if not _films.has(key):
		var frames := SpriteFrames.new()
		frames.set_animation_loop(&"default", false)
		frames.set_animation_speed(&"default", fps)
		for row in sheet.get_height() / CELL:
			for column in sheet.get_width() / CELL:
				var cell := AtlasTexture.new()
				cell.atlas = sheet
				cell.region = Rect2(column * CELL, row * CELL, CELL, CELL)
				frames.add_frame(&"default", cell)
		_films[key] = frames
	return _films[key]


# A blade's cut from a filmed sheet, laid round `at` and facing `facing`.
# `pivot` is the painted arc's middle in a cell (px), laid on `at`, and
# `edge` how far out its edge is (px), stretched to `reach`; `turn` -1
# swings it the other way.
static func cut(into: Node, sheet: Texture2D, fps: float, at: Vector2, facing: Vector2, pivot: Vector2, edge: float, reach: float, tint: Color, turn: float = 1.0) -> SheetEffect:
	var effect := SheetEffect.new()
	effect.sprite_frames = film(sheet, fps)
	effect.life = effect.sprite_frames.get_frame_count(&"default") / fps
	effect.centered = false
	effect.offset = -pivot
	effect.position = at
	effect.rotation = facing.angle()
	effect.scale = Vector2(1.0, turn) * reach / edge
	effect.z_index = 12
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	effect.look = ShaderMaterial.new()
	effect.look.shader = CUT
	effect.look.set_shader_parameter(&"tint", tint)
	effect.look.set_shader_parameter(&"edge", edge)
	effect.look.set_shader_parameter(&"age", 0.0)
	effect.material = effect.look
	into.add_child(effect)
	effect.play(&"default")
	return effect


func _process(delta: float) -> void:
	age += delta
	if age >= life:
		queue_free()
		return
	look.set_shader_parameter(&"age", age / life)

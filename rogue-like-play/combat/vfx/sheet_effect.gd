class_name SheetEffect
extends AnimatedSprite2D

# An effect played once from a sheet of a filmed one (made by
# tools/vfx_pipeline): pictures on black, added to the scene as light, so
# the black adds nothing. Like a Vfx it runs on the world's clock (a hit's
# stop holds it), is only seen, and frees itself at its end.

# The sheets' cells are this wide and high (`cell` in the manifest).
const CELL := 256

static var _films: Dictionary = {}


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


# Played at `at`, turned to `facing`. `pivot` is the point of a cell (px)
# laid on `at`, `size` the world px one cell px takes, and `turn` -1 swings
# it the other way.
static func play_once(into: Node, sheet: Texture2D, fps: float, at: Vector2, facing: Vector2, pivot: Vector2, size: float, turn: float = 1.0) -> SheetEffect:
	var effect := SheetEffect.new()
	effect.sprite_frames = film(sheet, fps)
	effect.centered = false
	effect.offset = -pivot
	effect.position = at
	effect.rotation = facing.angle()
	effect.scale = Vector2(size, size * turn)
	effect.z_index = 12
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var light := CanvasItemMaterial.new()
	light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	effect.material = light
	effect.animation_finished.connect(effect.queue_free)
	into.add_child(effect)
	effect.play(&"default")
	return effect

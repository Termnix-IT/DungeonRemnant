class_name SheetEffect
extends AnimatedSprite2D

# The cut of her sword, played once from a filmed sheet (made by
# tools/vfx_pipeline): pictures on black, added to the scene as light, so
# the black adds nothing. The film gives the light its grain and lets it
# thin away; the shader gives it the swing, the blow's arc and its colour.
# Like a Vfx it runs on the world's clock (a hit's stop holds it), is only
# seen, and frees itself at its end.

const SHEET: Texture2D = preload("res://art/effects/generated/slash_basic.png")
const LOOK: Shader = preload("res://combat/vfx/sheet_slash.gdshader")
# The sheet's cells are this wide and high (`cell` in the manifest).
const CELL := 256
const FPS := 24.0
# The crescent as it is painted in a cell (px): the middle of its circle
# and how far out its edge is. The angles it spans are in the shader.
const PIVOT := Vector2(23.0, 126.0)
const EDGE := 119.5
# A heavy cut lasts this much longer.
const HEAVY_LAST := 1.25

static var _film: SpriteFrames

# How long it lasts (seconds) and how far through it is.
var life := 0.3
var age := 0.0
var look: ShaderMaterial


# The sheet's cells in reading order, as an animation that does not loop.
static func film() -> SpriteFrames:
	if _film == null:
		_film = SpriteFrames.new()
		_film.set_animation_loop(&"default", false)
		_film.set_animation_speed(&"default", FPS)
		for row in SHEET.get_height() / CELL:
			for column in SHEET.get_width() / CELL:
				var cell := AtlasTexture.new()
				cell.atlas = SHEET
				cell.region = Rect2(column * CELL, row * CELL, CELL, CELL)
				_film.add_frame(&"default", cell)
	return _film


# A cut round `at`, as Vfx.slash draws one: facing `facing`, out to `reach`,
# `arc` degrees wide (up to 180: the cell holds no more), swept one way or
# the other (`turn`: 1 or -1); `weight` 0 for a light cut to 1 for a heavy
# one, which is broader and lasts longer.
static func slash(into: Node, at: Vector2, facing: Vector2, reach: float, arc: float, tint: Color, turn: float = 1.0, weight: float = 0.0) -> SheetEffect:
	var effect := SheetEffect.new()
	effect.sprite_frames = film()
	effect.speed_scale = 1.0 / lerpf(1.0, HEAVY_LAST, weight)
	effect.life = film().get_frame_count(&"default") / (FPS * effect.speed_scale)
	effect.centered = false
	effect.offset = -PIVOT
	effect.position = at
	effect.rotation = facing.angle()
	# Its bright edge lies on the blow's reach: a band this thin drawn past
	# it would seem to touch what it misses.
	effect.scale = Vector2(1.0, turn) * reach / EDGE
	effect.z_index = 12
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	effect.look = ShaderMaterial.new()
	effect.look.shader = LOOK
	effect.look.set_shader_parameter(&"tint", tint)
	effect.look.set_shader_parameter(&"half_arc", deg_to_rad(minf(arc, 180.0)) * 0.5)
	effect.look.set_shader_parameter(&"weight", weight)
	effect.look.set_shader_parameter(&"pivot", PIVOT)
	effect.look.set_shader_parameter(&"edge", EDGE)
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

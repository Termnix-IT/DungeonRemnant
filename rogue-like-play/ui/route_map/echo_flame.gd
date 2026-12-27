class_name EchoFlame
extends Control

# The echo a run brings home, as the fire it is kept as (the lantern the
# upgrades grow from burns with it): sparks of blue fire leave the scene, fly
# over in their own arcs and are taken into one flame, which leaps as each
# comes in and burns higher for more. RunEndView pours them and counts the
# number up as they arrive; nothing waits for them.
#
# The control's rect is the flame's: its foot is the rect's lower edge.

const FIRE := preload("res://ui/route_map/echo_flame.gdshader")
const PAINTED := preload("res://art/effects/painted/flame.png")
# How long a spark flies, how high its arc rises over the straight way,
# how many there are (more for more echo), and the pieces its tail is drawn in.
const FLY := 0.75
const LIFT := Vector2(170.0, 400.0)
const SPARKS := Vector2(9.0, 26.0)
const TAIL := 14
const TAIL_STEP := 0.014
const TAIL_WIDE := 3.0
const HEAD := 30.0
# An amount that burns as high as it goes, and how high the least burns.
const FULL := 1500.0
const LEAST := 0.42
# How much the flame leaps for a spark, and how fast it settles.
const LEAP := 0.22
const SETTLE := 3.2
# Where on the flame the sparks are taken in: up from its foot.
const HEART := 0.3

# The colour of the fire.
var ink := Color(0.55, 0.78, 1.0)
var _amount := 0
var _from := Vector2.ZERO
var _spread := Vector2.ZERO
var _share := 0.0
var _elapsed := -1.0
var _span := 1.0
var _taken := 0
var _leap := 0.0
var _clock := 0.0
# Each spark: where it leaves from, how high its arc rises, and its size.
var _sparks: Array[Vector4] = []
var _fire: TextureRect
var _look: ShaderMaterial
var _air: Control
var _light: GradientTexture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fall := Gradient.new()
	fall.set_color(0, Color.WHITE)
	fall.set_color(1, Color(1, 1, 1, 0))
	fall.add_point(0.3, Color(1, 1, 1, 0.36))
	_light = GradientTexture2D.new()
	_light.gradient = fall
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(1.0, 0.5)
	_look = ShaderMaterial.new()
	_look.shader = FIRE
	_fire = TextureRect.new()
	_fire.texture = PAINTED
	_fire.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fire.stretch_mode = TextureRect.STRETCH_SCALE
	_fire.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fire.material = _look
	add_child(_fire)
	_fire.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_air = Control.new()
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var added := CanvasItemMaterial.new()
	added.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_air.material = added
	_air.draw.connect(_draw_air)
	add_child(_air)


# Out, with the sparks of `amount` ready to leave from round `from` (in the
# parent's px).
func ready_for(amount: int, from: Vector2, spread: Vector2) -> void:
	_amount = amount
	_from = from
	_spread = spread
	_share = 0.0
	_elapsed = -1.0
	_taken = 0
	_leap = 0.0
	_sparks.clear()
	var count := 0 if amount <= 0 else roundi(lerpf(SPARKS.x, SPARKS.y, _measure()))
	for index in count:
		_sparks.append(Vector4(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf(), randf_range(0.85, 1.15)))
	_burn()


# Where the pour stands, `elapsed` seconds into `span`: how much of the
# amount has come in (0 to 1).
func pour(elapsed: float, span: float) -> float:
	_elapsed = elapsed
	_span = maxf(span, FLY + 0.05)
	_share = clampf((elapsed - FLY) / (_span - FLY), 0.0, 1.0)
	var taken := 0
	for index in _sparks.size():
		if _age(index) >= 1.0:
			taken += 1
	if taken > _taken:
		_leap = minf(_leap + LEAP, 0.6)
	_taken = taken
	_burn()
	return _share


# All of it in, at once.
func fill() -> void:
	_share = 1.0
	_elapsed = -1.0
	_burn()


# The last of it is in: the flame leaps once more.
func crown() -> void:
	fill()
	_leap = 0.8


func _measure() -> float:
	return clampf(log(1.0 + _amount) / log(1.0 + FULL), 0.0, 1.0)


# How far a spark is on its way: under 0 not gone yet, 1 taken in.
func _age(index: int) -> float:
	return (_elapsed - (_span - FLY) * index / maxi(1, _sparks.size() - 1)) / FLY


func _burn() -> void:
	var power := 0.0 if _amount <= 0 else lerpf(LEAST, 1.0, _measure()) * sqrt(_share) + _leap
	_look.set_shader_parameter(&"colour", ink)
	_look.set_shader_parameter(&"power", power)
	_fire.visible = _amount > 0 and power > 0.01
	_air.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _amount <= 0:
		return
	_clock += delta
	_look.set_shader_parameter(&"clock", _clock)
	if _leap > 0.0:
		_leap = maxf(0.0, _leap - SETTLE * delta * maxf(_leap, 0.1))
		_burn()


func _spot(index: int, age: float) -> Vector2:
	var spark := _sparks[index]
	var start := _from - position + _spread * Vector2(spark.x, spark.y)
	var end := Vector2(size.x * 0.5, size.y * (1.0 - HEART))
	# The arc tops out near the flame, so the sparks fall into it from above.
	var middle := start.lerp(end, 0.72) - Vector2(0.0, lerpf(LIFT.x, LIFT.y, spark.z))
	# Slow to leave, fast to come in.
	var on := pow(clampf(age, 0.0, 1.0), 1.9)
	return start.lerp(middle, on).lerp(middle.lerp(end, on), on)


# The flame's light on the dark round it, and the sparks on their way.
func _draw_air() -> void:
	var lit := _share * lerpf(0.5, 1.0, _measure()) + _leap * 0.5
	var pool := size.y * 2.3
	_air.draw_texture_rect(_light, Rect2(Vector2(size.x * 0.5, size.y * 0.72) - Vector2.ONE * pool * 0.5, Vector2.ONE * pool), false, Color(ink, 0.2 * lit))
	if _elapsed < 0.0:
		return
	for index in _sparks.size():
		var age := _age(index)
		if age <= 0.0 or age >= 1.0 + TAIL * TAIL_STEP:
			continue
		var come := smoothstep(0.0, 0.18, age)
		var wide := HEAD * _sparks[index].w
		var way := PackedVector2Array()
		var inks := PackedColorArray()
		for piece in TAIL + 1:
			var thin := 1.0 - float(piece) / TAIL
			way.append(_spot(index, age - piece * TAIL_STEP))
			inks.append(Color(ink, 0.8 * thin * thin * come if age - piece * TAIL_STEP < 1.0 else 0.0))
		_air.draw_polyline_colors(way, inks, TAIL_WIDE, true)
		if age < 1.0:
			var at := _spot(index, age)
			_air.draw_texture_rect(_light, Rect2(at - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color(ink, come))
			_air.draw_texture_rect(_light, Rect2(at - Vector2.ONE * wide * 0.25, Vector2.ONE * wide * 0.5), false, Color(1.0, 1.0, 1.0, come))

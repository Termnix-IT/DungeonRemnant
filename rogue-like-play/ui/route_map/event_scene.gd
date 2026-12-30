class_name EventScene
extends Control

# The place of a stop without a fight, once she stands in it: its object
# large at the left (the merchant's cart, the altar, the stone, the shelf, the
# spring), lit by the light it holds, in the hall her gate led to. The right
# side falls dark for what is offered there (EventView). It takes the
# place of the gates on the route's page (RouteGates.hold), which goes on
# telling her health and echo at the top right over it, and it stays behind
# the cards while a boon is chosen. The pictures are built by
# tools/build_route_stages.py.

const ART := "res://art/ui/route/place_%s.png"
const DESIGN := Vector2(1600.0, 900.0)
# Where the object stands: its middle, and the floor under it.
const STAND := Vector2(470.0, 752.0)
# Each event's object: how tall it stands, the light it holds, where in it
# (a share of its picture), and the tone the hall takes.
const PLACES := {
	&"merchant": [590.0, Color(1.0, 0.66, 0.3), Vector2(0.02, 0.44), Color(0.86, 0.71, 0.58)],
	&"altar": [480.0, Color(1.0, 0.2, 0.12), Vector2(0.5, 0.3), Color(0.8, 0.52, 0.52)],
	&"curse": [600.0, Color(0.6, 0.35, 1.0), Vector2(0.5, 0.45), Color(0.69, 0.6, 0.98)],
	&"shelf": [610.0, Color(0.75, 0.85, 1.0), Vector2(0.45, 0.4), Color(0.71, 0.69, 0.71)],
	&"spring": [560.0, Color(0.3, 0.95, 0.95), Vector2(0.5, 0.42), Color(0.57, 0.83, 0.86)],
}
const NIGHT := Color(0.01, 0.015, 0.025)
const TONE := Color(0.93, 0.92, 0.95)
# The light's breath: how deep, and the two paces that make it uneven.
const BREATH := 0.09
const PACES := Vector2(2.1, 5.3)
# She comes a step nearer as it opens.
const NEAR_FROM := 1.05
const NEAR_TIME := 0.6

var _lights: Array[TextureRect] = []
var _clock := 0.0


# `middle` is where across it the object stands; elsewhere than at the left,
# nothing is offered beside it and its right side is left lit.
func _init(kind: StringName, middle := STAND.x) -> void:
	size = DESIGN
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var place: Array = PLACES[kind]
	var light: Color = place[1]
	var art: Texture2D = load(ART % kind)
	var tall: float = place[0]
	var room := Vector2(tall * art.get_width() / art.get_height(), tall)
	var stand := Vector2(middle, STAND.y)
	var at := stand - Vector2(room.x * 0.5, tall)
	pivot_offset = stand - Vector2(0.0, tall * 0.4)
	_picture(load(ART % "hall"), Rect2(Vector2.ZERO, DESIGN)).modulate = place[3]
	_light(stand - Vector2(0.0, tall * 0.45), Vector2(1250.0, 950.0), Color(light, 0.33))
	_light(stand + Vector2(0.0, 8.0), Vector2(room.x * 1.9, 190.0), Color(light, 0.3))
	# It stands on the floor: the dark under it, dense to its feet.
	_glow(stand - Vector2(0.0, 22.0), Vector2(room.x * 1.22, 92.0), Color(NIGHT, 0.96), 0.85)
	_picture(art, Rect2(at, room)).modulate = TONE
	_light(at + room * place[2], Vector2(420.0, 420.0), Color(light, 0.42))
	if stand == STAND:
		_veil(Rect2(600.0, 0.0, 1000.0, 900.0), Vector2.RIGHT, Vector2.ZERO, 0.94)
	_veil(Rect2(0.0, 0.0, 1600.0, 240.0), Vector2.ZERO, Vector2.DOWN, 0.9)
	_veil(Rect2(0.0, 700.0, 1600.0, 200.0), Vector2.DOWN, Vector2.ZERO, 0.9)


func _process(delta: float) -> void:
	_clock += delta
	var breath := 1.0 + BREATH * (sin(_clock * PACES.x) * 0.6 + sin(_clock * PACES.y) * 0.4)
	for light in _lights:
		light.self_modulate.a = breath
	scale = Vector2.ONE * lerpf(NEAR_FROM, 1.0, ease(clampf(_clock / NEAR_TIME, 0.0, 1.0), 0.3))


func _picture(art: Texture2D, room: Rect2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = art
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	picture.position = room.position
	picture.size = room.size
	return picture


# A soft round of one colour, `body` of it left at half its radius.
func _glow(middle: Vector2, room: Vector2, colour: Color, body := 0.3) -> TextureRect:
	var fall := Gradient.new()
	fall.set_color(0, Color.WHITE)
	fall.set_color(1, Color(1, 1, 1, 0))
	fall.add_point(0.5, Color(1, 1, 1, body))
	var round_light := GradientTexture2D.new()
	round_light.gradient = fall
	round_light.width = 256
	round_light.height = 256
	round_light.fill = GradientTexture2D.FILL_RADIAL
	round_light.fill_from = Vector2(0.5, 0.5)
	round_light.fill_to = Vector2(1.0, 0.5)
	var glow := _picture(round_light, Rect2(middle - room * 0.5, room))
	glow.modulate = colour
	return glow


# The same, added to what it falls on, and breathing.
func _light(middle: Vector2, room: Vector2, colour: Color) -> void:
	var light := _glow(middle, room, colour)
	var added := CanvasItemMaterial.new()
	added.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = added
	_lights.append(light)


# The dark at an edge, deepest at `from`.
func _veil(room: Rect2, from: Vector2, to: Vector2, deep: float) -> void:
	var fall := Gradient.new()
	fall.set_color(0, Color(NIGHT, deep))
	fall.set_color(1, Color(NIGHT, 0.0))
	var dark := GradientTexture2D.new()
	dark.gradient = fall
	dark.width = 256
	dark.height = 256
	dark.fill_from = from
	dark.fill_to = to
	_picture(dark, room)

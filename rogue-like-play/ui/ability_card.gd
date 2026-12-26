class_name AbilityCard
extends Control

# Display layer of one boon on offer. The owning Button keeps input and
# layout; this Control only draws, so UIMotion may move it freely.
#
# The card is a painted stone tablet (art/ui/cards/card_face.png: dark slate
# with a thin inlay along its rim, tarnished), over the theme's opaque plate,
# so its words read on any floor. It is dealt face down (card_back.png, the
# game's emblem) and turned over (`turn`): its words show only once its face
# does. The one chosen (`hovered`) is the only gold on the table: the inlay
# kindles (card_edge.png, the same rim in gold) and a warm light stands
# behind it; the moment it is taken (`glow`) floods it with that light.
#
# It shows a BoonData: its key in the corner (while a keyboard is in use),
# the emblem, the name, its ranks as sockets (the owned ones holding an amber
# gem, the one on offer breathing), and its words: what a new boon does, or
# for a rank being raised, each number that grows, the new one large. A boon
# that evolves with another shows that one's emblem at its own emblem's
# side: lit once it is held, in the shade until then.

const FACE: Texture2D = preload("res://art/ui/cards/card_face.png")
const EDGE: Texture2D = preload("res://art/ui/cards/card_edge.png")
const BACK: Texture2D = preload("res://art/ui/cards/card_back.png")
# The card's size on the 1600x900 base (the painting's 2:3).
const SIZE := Vector2(300.0, 450.0)
# Where its parts stand, as shares of the card: the emblem's middle and its
# width, the partner's beside it, and the rest from top to bottom.
const EMBLEM := Vector2(0.5, 0.255)
const EMBLEM_ACROSS := 0.48
const PARTNER := Vector2(0.765, 0.365)
const PARTNER_ACROSS := 0.18
const NAME := Rect2(0.08, 0.445, 0.84, 0.085)
const PIPS := Rect2(0.14, 0.545, 0.72, 0.04)
const WORDS := Rect2(0.12, 0.6, 0.76, 0.33)
const KEY := Rect2(0.1, 0.055, 0.1, 0.06)
# The plate stands this far inside the card's outline (the painting's
# corners are cut).
const PLATE_INSET := 9.0
# The light the chosen card stands in: how far it spreads past the card, how
# strong it is, and how long it takes to kindle.
const HALO_SPREAD := 1.5
const HALO_ALPHA := 0.55
const KINDLE_TIME := 0.1
# How far the light behind a partner that is held reaches past its emblem.
const PARTNER_LIGHT := 0.55
# The partner's emblem while it is not held yet.
const SHADE := Color(0.4, 0.42, 0.48)
# How fast the rank on offer breathes, in turns a second.
const BREATH := 0.7
# A rank's socket while empty, sunk in the stone; how much larger the one on
# offer is, so it is told from both kinds by more than its light.
const SOCKET := Color(0.5, 0.52, 0.58)
const OFFER_SWELL := 1.35

var ability: BoonData
var level := 0
# Whether it is the one chosen (focused); its light kindles to it.
var hovered := false:
	set(value):
		if hovered == value:
			return
		hovered = value
		if is_inside_tree():
			create_tween().tween_property(self, "kindle", float(value), KINDLE_TIME)
		else:
			kindle = float(value)
# 0: cold; 1: chosen, its rim gold.
var kindle := 0.0:
	set(value):
		kindle = value
		_light()
# 0..1 strength of the chosen moment: the card floods with light and the
# gained rank's gem comes in.
var glow := 0.0:
	set(value):
		glow = value
		_light()
		pips.queue_redraw()
# 0: face down; 1: face up. Between, the card is seen edge on.
var turn := 1.0:
	set(value):
		turn = clampf(value, 0.0, 1.0)
		_content.visible = turn > 0.5
		queue_redraw()

var key_label: Label
var name_label: Label
var effect_label: Label
# A row for each number a rank raises, in the words' place.
var gains_box: VBoxContainer
# The boon it evolves with (null: none), and whether that one is held.
var partner: BoonData
var evolves := false
var symbol: Control
var pips: Control
var _breath := 0.0
static var _light_picture: GradientTexture2D
var _content: Control
var _halo: TextureRect


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# The warm light it stands in, behind it.
	_halo = TextureRect.new()
	_halo.texture = _light_texture()
	_halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_halo.stretch_mode = TextureRect.STRETCH_SCALE
	_halo.show_behind_parent = true
	_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var added := CanvasItemMaterial.new()
	added.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo.material = added
	_halo.modulate.a = 0.0
	add_child(_halo)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	key_label = HubUI.label(_content, "", &"BossGaugeValue")
	key_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_place(key_label, KEY)
	# The painted emblems, from their mipmaps.
	symbol = _canvas(_draw_symbol)
	symbol.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	symbol.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	name_label = HubUI.label(_content, "", &"HeadingLabel")
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(name_label, NAME)
	pips = _canvas(_draw_pips)
	_place(pips, PIPS)
	# Its words stand in the middle of the slate under the ranks, few or many.
	effect_label = HubUI.label(_content, "", &"DescriptionLabel")
	effect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	effect_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(effect_label, WORDS)
	gains_box = VBoxContainer.new()
	gains_box.theme_type_variation = &"CardGains"
	gains_box.alignment = BoxContainer.ALIGNMENT_CENTER
	gains_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(gains_box)
	_place(gains_box, WORDS)


# A part of the card held at a share of it, whatever the card's size.
func _place(part: Control, share: Rect2) -> void:
	part.anchor_left = share.position.x
	part.anchor_top = share.position.y
	part.anchor_right = share.end.x
	part.anchor_bottom = share.end.y
	part.offset_left = 0.0
	part.offset_top = 0.0
	part.offset_right = 0.0
	part.offset_bottom = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		pivot_offset = size * 0.5
		if _halo != null:
			_halo.size = size * HALO_SPREAD
			_halo.position = (size - _halo.size) * 0.5


# A soft round light, warm at its middle.
static func _light_texture() -> GradientTexture2D:
	if _light_picture == null:
		var fall := Gradient.new()
		fall.set_color(0, Color(1.0, 0.82, 0.48, 0.5))
		fall.set_color(1, Color(1.0, 0.82, 0.48, 0.0))
		fall.add_point(0.55, Color(1.0, 0.82, 0.48, 0.22))
		_light_picture = GradientTexture2D.new()
		_light_picture.gradient = fall
		_light_picture.fill = GradientTexture2D.FILL_RADIAL
		_light_picture.fill_from = Vector2(0.5, 0.5)
		_light_picture.fill_to = Vector2(1.0, 0.5)
	return _light_picture


# The light it stands in: a little while chosen, all of it as it is taken.
func _light() -> void:
	if _halo != null:
		_halo.modulate.a = maxf(glow, HALO_ALPHA * kindle)
	queue_redraw()


func setup(data: BoonData, current_level: int, shortcut: int, evolves_with: BoonData = null, held: bool = false) -> void:
	ability = data
	level = current_level
	partner = evolves_with
	evolves = partner != null and held
	glow = 0.0
	hovered = false
	key_label.text = str(shortcut)
	name_label.text = tr(data.display_name)
	name_label.tooltip_text = tr(data.display_name)
	# A rank being raised tells what grows; a new boon, what it does.
	var gains := data.gains(level)
	if level == 0:
		gains.clear()
	for row in gains_box.get_children():
		gains_box.remove_child(row)
		row.queue_free()
	for gain in gains:
		_add_gain(gain)
	gains_box.visible = not gains.is_empty()
	effect_label.visible = gains.is_empty()
	TextWrap.set_text(effect_label, data.effect_description(level + 1))
	symbol.queue_redraw()
	pips.queue_redraw()


# What grows, over what it was and, large, what it becomes.
func _add_gain(gain: PackedStringArray) -> void:
	var block := VBoxContainer.new()
	block.theme_type_variation = &"CardGain"
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gains_box.add_child(block)
	var caption := HubUI.label(block, gain[0], &"MutedLabel")
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.theme_type_variation = &"HudTallyRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(row)
	for part: Array in [["%s →" % gain[1], &"DescriptionLabel"], [gain[2], &"HudFigure"]]:
		var label := HubUI.label(row, part[0], part[1])
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _canvas(painter: Callable) -> Control:
	var canvas := Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(painter)
	_content.add_child(canvas)
	return canvas


# Face down, edge on or face up, by its turn; lit by its light.
func _draw() -> void:
	var across := absf(cos(turn * PI))
	var rect := Rect2(Vector2(size.x * (1.0 - across) * 0.5, 0.0), Vector2(size.x * across, size.y))
	if turn > 0.5:
		draw_style_box(get_theme_stylebox(&"plate", &"AbilityCard"), rect.grow(-PLATE_INSET * across))
	var shine := 1.0 + 0.32 * glow + 0.1 * kindle
	draw_texture_rect(FACE if turn > 0.5 else BACK, rect, false, Color(shine, shine, shine))
	var gold := maxf(glow, kindle)
	if gold > 0.0:
		draw_texture_rect(EDGE, rect, false, Color(1.0, 1.0, 1.0, gold))


# The rank on offer breathes, and so does a partner that is held.
func _process(delta: float) -> void:
	if ability != null and _content.visible and is_visible_in_tree():
		_breath = fmod(_breath + delta * BREATH, 1.0)
		pips.queue_redraw()
		if evolves:
			symbol.queue_redraw()


func _beat() -> float:
	return 0.5 + 0.5 * sin(_breath * TAU)


func _draw_symbol() -> void:
	if ability == null:
		return
	EmblemIcons.paint(symbol, _medal(EMBLEM, EMBLEM_ACROSS), ability.emblem_key())
	if partner == null:
		return
	var room := _medal(PARTNER, PARTNER_ACROSS)
	var emblem := EmblemIcons.texture(partner.emblem_key())
	if emblem == null:
		return
	if evolves:
		symbol.draw_texture_rect(_light_texture(), room.grow(room.size.x * PARTNER_LIGHT), false, Color(1.6, 1.6, 1.6, 0.55 + 0.45 * _beat()))
	symbol.draw_texture_rect(emblem, room, false, Color.WHITE if evolves else SHADE)
	if not evolves:
		symbol.draw_arc(room.get_center(), room.size.x * 0.52, 0.0, TAU, 48, symbol.get_theme_color(&"font_color", &"MutedLabel"), 1.0, true)


# A round emblem's room: its middle and width as shares of the card.
func _medal(middle: Vector2, across: float) -> Rect2:
	var extent := Vector2.ONE * size.x * across
	return Rect2(size * middle - extent * 0.5, extent)


# One socket per rank: owned ranks hold a gem, the offered rank's gem
# breathes until it is taken.
func _draw_pips() -> void:
	if ability == null:
		return
	var empty := get_theme_icon(&"pip_empty", &"AbilityCard")
	var full := get_theme_icon(&"pip_full", &"AbilityCard")
	var count: int = ability.max_level
	var gap := 6.0
	var width := minf(full.get_width(), (pips.size.x - gap * (count - 1)) / count)
	var height := width * full.get_height() / full.get_width()
	var start := (pips.size.x - width * count - gap * (count - 1)) / 2
	for index in count:
		var rect := Rect2(start + index * (width + gap), (pips.size.y - height) / 2, width, height)
		if index == level:
			# Its light, then its socket and gem, swollen while on offer.
			var swell := lerpf(OFFER_SWELL, 1.0, glow)
			rect = Rect2(rect.get_center() - rect.size * swell * 0.5, rect.size * swell)
			pips.draw_texture_rect(_light_texture(), rect.grow(rect.size.y * 0.6), false, Color(1.0, 1.0, 1.0, 0.4 + 0.6 * _beat()))
			pips.draw_texture_rect(empty, rect, false)
			pips.draw_texture_rect(full, rect, false, Color(1, 1, 1, lerpf(0.3 + 0.4 * _beat(), 1.0, glow)))
			continue
		pips.draw_texture_rect(empty, rect, false, Color.WHITE if index < level else SOCKET)
		if index < level:
			pips.draw_texture_rect(full, rect, false)

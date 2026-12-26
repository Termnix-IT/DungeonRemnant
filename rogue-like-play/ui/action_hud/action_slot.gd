class_name ActionSlot
extends Control

# One of the hero's actions along the HUD's foot: its emblem in a round
# slot, darkened by a sweep while it comes back and ringed gold when ready,
# its key (or gamepad button) under it, always, so the slot never stops
# saying which key it is; the seconds a skill has left are written over the
# emblem; the special move's gauge is a ring filling round the darkened slot
# (show_gauge); and for the dash, a pip for each charge. The moment it comes
# back its ring flares once, which is seen without looking at it. Never takes
# input.

const SIZE := 58.0
const BACK := Color(0.02, 0.025, 0.035, 0.88)
const SHADE := Color(0.0, 0.0, 0.0, 0.62)
const READY := Color("ffd27a")
const WAIT := Color(0.55, 0.58, 0.62, 0.9)
const PIP_FULL := Color("9fe3dc")
const PIP_EMPTY := Color(0.35, 0.4, 0.42, 0.7)
const SEGMENTS := 40
# The narrowest sweep drawn, in radians: a thinner one is no shape at all.
const SWEEP_LEAST := 0.03
# The ring outside the slot: a charge filling, and the special move's gauge,
# quiet over its track while it fills and broad and gold once it is full.
const RING := 3.0
const GAUGE_RING := 5.0
const GAUGE_COLOR := Color("d3ccbc")
const TRACK := Color(0.0, 0.0, 0.0, 0.75)
# Under the seconds left, so the emblem's lights do not run into them.
const NOTE_BACK := Color(0.0, 0.0, 0.0, 0.38)
# The flare as it comes back: how long, and how far its ring runs out.
const FLARE_TIME := 0.4
const FLARE_REACH := 14.0

var icon: Texture2D
# 0 to 1: how far it has come back; 1 is ready.
var share := 1.0
# A ring of its own over the slot (the charge filling), 0 for none.
var fill := 0.0
var fill_color := READY
var fill_width := RING
# Whether the way of that ring still to fill is shown dark.
var track := false
# Charges shown as pips above the slot; 0 shows none.
var charges := 0
var charges_max := 0
var key_label: Label
# Over the emblem: the seconds the slot waits for; empty when it is ready.
var note_label: Label
# What is left of the flare, 1 to 0, and whether a state has been shown yet
# (the first one shown never flares).
var _flare := 0.0
var _told := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE, SIZE + 28.0)
	key_label = Label.new()
	key_label.theme_type_variation = &"HudCaption"
	key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	key_label.offset_top = -24.0
	add_child(key_label)
	note_label = Label.new()
	note_label.theme_type_variation = &"HudValue"
	note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	note_label.offset_bottom = SIZE
	add_child(note_label)


func show_state(ready_share: float, ring: float = 0.0, charge_count: int = 0, charge_max: int = 0) -> void:
	var now := clampf(ready_share, 0.0, 1.0)
	_flare = move_toward(_flare, 0.0, get_process_delta_time() / FLARE_TIME)
	if _told and share < 1.0 and now >= 1.0:
		_flare = 1.0
	_told = true
	share = now
	fill_color = READY
	fill_width = RING
	track = false
	fill = clampf(ring, 0.0, 1.0)
	charges = charge_count
	charges_max = charge_max
	queue_redraw()


# The special move: dark with its gauge as the ring round it, lit once full.
func show_gauge(full_share: float) -> void:
	var full := full_share >= 1.0
	show_state(1.0 if full else 0.0, full_share)
	fill_color = READY if full else GAUGE_COLOR
	fill_width = GAUGE_RING if full else RING
	track = true


func _draw() -> void:
	var center := Vector2(size.x * 0.5, SIZE * 0.5)
	var radius := SIZE * 0.5 - 3.0
	draw_circle(center, radius, BACK)
	if icon != null:
		var inset := radius * 0.92
		draw_texture_rect(icon, Rect2(center - Vector2.ONE * inset, Vector2.ONE * inset * 2.0), false)
	var ready := share >= 1.0
	if share <= 0.0:
		draw_circle(center, radius, SHADE)
	elif TAU * (1.0 - share) > SWEEP_LEAST:
		# The part still coming back, swept clockwise from the top.
		var points := PackedVector2Array([center])
		var start := -PI * 0.5 + TAU * share
		for index in SEGMENTS + 1:
			points.append(center + Vector2.from_angle(lerpf(start, PI * 1.5, float(index) / SEGMENTS)) * radius)
		draw_colored_polygon(points, SHADE)
	if not note_label.text.is_empty():
		draw_circle(center, radius * 0.5, NOTE_BACK)
	draw_arc(center, radius, 0.0, TAU, SEGMENTS, READY if ready else WAIT, 3.0 if ready else 2.0, true)
	if track:
		draw_arc(center, radius + 4.0, 0.0, TAU, SEGMENTS, TRACK, GAUGE_RING, true)
	if fill > 0.0:
		draw_arc(center, radius + 4.0, -PI * 0.5, -PI * 0.5 + TAU * fill, SEGMENTS, fill_color, fill_width, true)
	if _flare > 0.0:
		draw_circle(center, radius, Color(READY, 0.35 * _flare))
		draw_arc(center, radius + FLARE_REACH * (1.0 - _flare), 0.0, TAU, SEGMENTS, Color(READY, _flare), 1.0 + 4.0 * _flare, true)
	for index in charges_max:
		var at := center + Vector2((index - (charges_max - 1) * 0.5) * 12.0, -radius - 8.0)
		draw_circle(at, 4.0, PIP_FULL if index < charges else PIP_EMPTY)

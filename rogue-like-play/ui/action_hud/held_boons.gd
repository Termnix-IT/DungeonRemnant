class_name HeldBoons
extends Control

# The boons taken, as small emblems at the screen's bottom right, their
# ranks left to the menu. The first row is the lowest and later ones go over
# it, so the corner is always filled. The fight's HUD holds one, and the
# boon cards another in the same place, which lights the one a card on offer
# would evolve with (`mark`).

const EDGE := 32.0
# How large an emblem is, and how many to a row (all 32 fit in four). They
# are held a little back, so they never lead over her actions.
const ICON := 30.0
const GAP := 4.0
const COLUMNS := 8
const TINT := Color(0.86, 0.86, 0.86)
# The others, while one of them is lit.
const BACK := Color(0.42, 0.42, 0.45)

var _shown: Array[StringName] = []
var _marked: StringName


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	draw.connect(func():
		if get_child_count() > 0:
			HubUI.pool(self))


# Built again only when what is held has changed.
func show_build(build: BuildState) -> void:
	var owned := build.owned()
	var ids: Array[StringName] = []
	for boon in owned:
		ids.append(boon.id)
	if ids == _shown:
		return
	_shown = ids
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var step := ICON + GAP
	offset_right = -EDGE
	offset_bottom = -EDGE
	offset_left = -EDGE - mini(owned.size(), COLUMNS) * step + GAP
	offset_top = -EDGE - ceilf(float(owned.size()) / COLUMNS) * step + GAP
	for index in owned.size():
		var icon := TextureRect.new()
		icon.texture = EmblemIcons.texture(owned[index].emblem)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
		icon.size = Vector2.ONE * ICON
		icon.pivot_offset = icon.size * 0.5
		icon.position = Vector2((index % COLUMNS) * step, size.y - (index / COLUMNS) * step - ICON)
	_light()
	queue_redraw()


# Lights one of them and holds the rest back; empty: all as they were.
func mark(id: StringName) -> void:
	var wanted := id if _shown.has(id) else &""
	if wanted != _marked:
		_marked = wanted
		_light()


func _light() -> void:
	for index in get_child_count():
		var icon := get_child(index) as TextureRect
		var lit := not _marked.is_empty() and _shown[index] == _marked
		icon.self_modulate = Color.WHITE if lit else (TINT if _marked.is_empty() else BACK)
		icon.scale = Vector2.ONE * (1.25 if lit else 1.0)

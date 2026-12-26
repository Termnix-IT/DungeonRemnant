class_name HeroVitals
extends VBoxContainer

# Her health at the screen's bottom left: the figure over a painted frame
# with a heart crest, and a trail that shows what a blow took. The fight's
# HUD holds one, and the boon cards another in the same place, so it is
# looked for in one spot whichever is up.

const EDGE := 32.0
# The health fill's length, inside the frame's channel, and the frame's zoom.
const BAR_WIDTH := 264.0
const ZOOM := 0.8
# The health bar's frame (built by tools/build_gauges.py) and, measured by
# `python tools/build_gauges.py hero --measure`, its caps and channel; update
# them when the picture changes.
const FRAME := preload("res://art/ui/hero_gauge.png")
const CAP_LEFT := 45
const CAP_RIGHT := 17
const CHANNEL_TOP := 17
const CHANNEL_BOTTOM := 32

var gauge: FramedGauge
var value: Label
var most: Label


# (Built in the tree, so its row takes its gap from the theme.)
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = EDGE
	offset_bottom = -EDGE
	draw.connect(HubUI.pool.bind(self, Rect2()))
	# The figure starts over the channel, past the crest, as the boss's name
	# does over its gauge; the heart on the crest says what it is.
	var row := HBoxContainer.new()
	row.theme_type_variation = &"HudTallyRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var indent := Control.new()
	indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indent.custom_minimum_size.x = CAP_LEFT * ZOOM - row.get_theme_constant(&"separation")
	row.add_child(indent)
	value = _label(row, &"HudValue")
	most = _label(row, &"HudCaption")
	most.size_flags_vertical = Control.SIZE_SHRINK_END
	# The bar over its trail in the frame.
	gauge = FramedGauge.new(FRAME, CAP_LEFT, CAP_RIGHT, CHANNEL_TOP, CHANNEL_BOTTOM, &"HpCurrent", &"HpTrail", ZOOM)
	gauge.custom_minimum_size.x = (CAP_LEFT + CAP_RIGHT) * ZOOM + BAR_WIDTH
	add_child(gauge)


func _label(parent: Control, role: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = role
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


# The trail is left to whoever plays the blow (UIMotion.update_vital).
func show_health(hp: int, max_hp: int) -> void:
	gauge.bar.max_value = max_hp
	gauge.bar.value = hp
	value.text = str(hp)
	most.text = "/ %d" % max_hp

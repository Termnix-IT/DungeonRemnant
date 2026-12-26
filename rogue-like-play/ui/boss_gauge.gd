class_name BossGauge
extends Control

# The boss's health at the top of the screen while it is in view, all of it
# on the screen's middle line: its name in the display face, as a title over
# a painted frame (art/ui/boss_gauge.png, a crowned skull crest, as a
# FramedGauge) whose dark channel holds the fill and a trail that drains
# after each hit, and what it has left written on the fill itself.
const FRAME := preload("res://art/ui/boss_gauge.png")
# Measured by `python tools/build_gauges.py boss --measure`; update them when
# the picture changes.
const CAP_LEFT := 62
const CAP_RIGHT := 33
const CHANNEL_TOP := 27
const CHANNEL_BOTTOM := 49
const NAME_HEIGHT := 32.0
const ZOOM := 0.84
const HIT_FLASH := Color(1.8, 1.8, 1.8)
const HIT_FLASH_TIME := 0.16

var name_label: Label
var value_label: Label
var gauge: FramedGauge
var trail: ProgressBar
var bar: ProgressBar
var _boss_name := ""
var _flash: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	gauge = FramedGauge.new(FRAME, CAP_LEFT, CAP_RIGHT, CHANNEL_TOP, CHANNEL_BOTTOM, &"BossHp", &"BossHpTrail", ZOOM)
	add_child(gauge)
	trail = gauge.trail
	bar = gauge.bar
	name_label = _label(&"BossGaugeName", VERTICAL_ALIGNMENT_BOTTOM)
	value_label = _label(&"BossGaugeValue", VERTICAL_ALIGNMENT_CENTER)
	resized.connect(_layout)
	_layout()
	hide()


# The whole in a soft dark, and its name in one more: a boss's warnings run
# under it.
func _draw() -> void:
	HubUI.pool(self)
	var wide := name_label.get_minimum_size().x
	HubUI.pool(self, Rect2((size.x - wide) * 0.5, 0, wide, NAME_HEIGHT))


func _label(role: StringName, alignment: VerticalAlignment) -> Label:
	var label := Label.new()
	label.theme_type_variation = role
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = alignment
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _layout() -> void:
	gauge.position = Vector2(0, NAME_HEIGHT)
	gauge.size = Vector2(size.x, FRAME.get_height() * ZOOM)
	name_label.position = Vector2.ZERO
	name_label.size = Vector2(size.x, NAME_HEIGHT)
	var channel := gauge.channel()
	var tall := value_label.get_minimum_size().y
	value_label.position = Vector2(0, roundf(NAME_HEIGHT + channel.get_center().y - tall * 0.5))
	value_label.size = Vector2(size.x, tall)
	queue_redraw()


# An empty name hides the gauge. A new boss enters with the gauge already
# full; later hits drain the trail behind the fill.
func present(boss_name: String, hp: int, max_hp: int) -> void:
	if boss_name.is_empty():
		_boss_name = ""
		UIMotion.of(trail).reset_vital()
		hide()
		return
	var arriving := boss_name != _boss_name or not visible
	var hurt := not arriving and hp < bar.value
	_boss_name = boss_name
	if name_label.text != boss_name:
		name_label.text = boss_name
		queue_redraw()
	value_label.text = "%d / %d" % [maxi(hp, 0), max_hp]
	bar.max_value = maxi(max_hp, 1)
	bar.value = maxi(hp, 0)
	show()
	UIMotion.of(trail).update_vital(hp, max_hp, value_label)
	if arriving:
		UIMotion.of(self).appear(0.0, UIMotion.WINDOW_TIME)
	elif hurt:
		_flash_hit()


func _flash_hit() -> void:
	if _flash != null:
		_flash.kill()
	bar.modulate = HIT_FLASH
	_flash = create_tween()
	_flash.tween_property(bar, "modulate", Color.WHITE, HIT_FLASH_TIME)

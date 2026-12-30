class_name EchoPurse
extends HBoxContainer

# The echo held in the base, set straight on the hall at the top right: the
# blue fire it is kept as (EchoFlame, as a run's result brings it home) and
# its amount in the same blue, on a faint pool of shade that keeps them
# legible against the lantern-lit wall. The fire stands for the unit, so no
# word sits beside the digits, and burns higher for more.

const FLAME := Vector2(44.0, 46.0)

var value_label: Label
var _flame: EchoFlame
var _shade: GradientTexture2D


func _init() -> void:
	theme_type_variation = &"PurseRow"
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := Gradient.new()
	fade.set_color(0, Color(0, 0, 0, 1))
	fade.set_color(1, Color(0, 0, 0, 0))
	_shade = GradientTexture2D.new()
	_shade.gradient = fade
	_shade.fill = GradientTexture2D.FILL_RADIAL
	_shade.fill_from = Vector2(0.5, 0.5)
	_shade.fill_to = Vector2(1.0, 0.5)
	_shade.changed.connect(queue_redraw)


func _ready() -> void:
	_flame = EchoFlame.new()
	_flame.name = "Flame"
	_flame.custom_minimum_size = FLAME
	_flame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_flame)
	value_label = InkTooltip.HintLabel.new()
	value_label.theme_type_variation = &"PurseValue"
	add_child(value_label)
	value_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	value_label.tooltip_text = tr("残響：探索で得て、拠点での強化に使う")
	value_label.mouse_filter = Control.MOUSE_FILTER_PASS


# The amount held. With none the least of the fire still burns, or the
# number would stand without what it counts.
func put(amount: int) -> void:
	value_label.text = UIFormat.amount(amount)
	_flame.ink = value_label.get_theme_color(&"font_color")
	_flame.ready_for(maxi(1, amount), Vector2.ZERO, Vector2.ZERO)
	_flame.fill()


func _draw() -> void:
	draw_texture_rect(_shade, Rect2(Vector2(-60, -24), size + Vector2(90, 48)), false, get_theme_color(&"purse_shade", &"HubLobby"))

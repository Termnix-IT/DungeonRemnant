class_name ChoicePrompt
extends CanvasLayer

# A yes-or-no question, asked in the middle of the screen without a window:
# the words of what it is asked over go (`behind`), the picture stays, a
# little darker, and every click behind it stops. On it stand the question,
# what the run keeps and loses by it (PromptStakes; nothing when nothing is
# at stake) and two answers side by side: going on as before on the left,
# going ahead on the right. The menus it is asked from run down the left
# edge; standing in the middle and turning to left and right, it is not
# answered by the way the hand was going.
#
# The focus always waits on the way back, so a second Enter never confirms.
# A question that loses something marks the way ahead in red, and what is
# lost goes grey while the way ahead is chosen. Esc (B) goes back. The words
# are the asker's (ask()); the look is this one's.
#
# Answered, it hides itself at once, before the asker hears of it (the asker goes on with what follows, and
# whatever waits on `visible` sees it gone), while what was seen fades out a
# moment longer on a layer of its own (`_view`), taking no input as it goes.

signal confirmed
signal canceled

# How dark the picture gets, and how much more behind the words, whole
# between the two heights (from the middle) and gone over the fall.
const SHADE := Color(0.01, 0.012, 0.02, 0.45)
const DARK := Color(0.0, 0.0, 0.0, 0.6)
const DARK_FROM := -100.0
const DARK_TO := 180.0
const DARK_FALL := 200.0
# From the middle of the screen: the question's, the answers' and the stakes'
# lines, and with nothing at stake the first two.
const TITLE_Y := -98.0
const STAKES_Y := 20.0
const ANSWERS_Y := 210.0
const BARE_TITLE_Y := -24.0
const BARE_ANSWERS_Y := 80.0
# The line under the stakes that says a better way, and the room it takes.
const HINT_Y := 126.0
const HINT_ROOM := 24.0
const ANSWER := Vector2(260.0, 72.0)
# Between the answers' middles.
const ANSWER_STEP := 280.0
const GUIDE_EDGE := Vector2(40.0, 16.0)
const GUIDE_TALL := 44.0
const OPEN_TIME := UIMotion.WINDOW_TIME
# What was seen fades out this long once the question is answered.
const CLOSE_TIME := 0.16

# What is seen behind and has words of its own: put away while it is asked,
# and wholly back after (it may be asked while they are still coming up).
var behind: Array[CanvasItem] = []
var root: Control
var shade: Control
var title_label: Label
var hint_label: Label
var stakes: PromptStakes
var accept_button: CrestButton
var cancel_button: CrestButton
var key_guide: KeyGuide
var _open_tween: Tween
# The layer it is drawn on: a child layer, so it can stay to fade out after
# the question itself is hidden.
var _view: CanvasLayer


func _ready() -> void:
	layer = 11
	_view = CanvasLayer.new()
	_view.layer = layer
	_view.hide()
	add_child(_view)
	root = Control.new()
	root.theme = preload("res://ui/theme/dungeon_theme.tres")
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade = Control.new()
	shade.draw.connect(_draw_shade)
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_label = _line(&"PromptTitle")
	hint_label = _line(&"PromptHint")
	stakes = PromptStakes.new()
	root.add_child(stakes)
	stakes.set_anchors_preset(Control.PRESET_CENTER)
	cancel_button = _answer(-0.5, func(): canceled.emit())
	accept_button = _answer(0.5, func(): confirmed.emit())
	accept_button.focus_entered.connect(func(): stakes.turn(true))
	accept_button.focus_exited.connect(func(): stakes.turn(false))
	for button: Button in [cancel_button, accept_button]:
		button.focus_neighbor_left = cancel_button.get_path()
		button.focus_neighbor_right = accept_button.get_path()
		button.focus_neighbor_top = button.get_path()
		button.focus_neighbor_bottom = button.get_path()
	key_guide = KeyGuide.new()
	root.add_child(key_guide)
	key_guide.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	key_guide.offset_left = GUIDE_EDGE.x
	key_guide.offset_right = -GUIDE_EDGE.x
	key_guide.offset_bottom = -GUIDE_EDGE.y
	key_guide.offset_top = -GUIDE_EDGE.y - GUIDE_TALL
	hide()
	for answer: Signal in [confirmed, canceled]:
		answer.connect(hide)
	visibility_changed.connect(func():
		if not visible:
			_close())


# A line of words across the screen's middle.
func _line(role: StringName) -> Label:
	var label := HubUI.label(root, "", role)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	return label


func _answer(side: float, action: Callable) -> CrestButton:
	var button := CrestButton.new()
	button.minor = true
	button.paired = true
	button.focus_lights = true
	button.theme_type_variation = &"PromptAnswer"
	button.custom_minimum_size = ANSWER
	button.pressed.connect(action)
	# The pointer moving over an answer chooses it; one only resting where
	# the question appears chooses nothing by itself.
	button.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length_squared() > 0.0 and not button.has_focus():
			button.grab_focus())
	root.add_child(button)
	button.set_anchors_preset(Control.PRESET_CENTER)
	button.offset_left = side * ANSWER_STEP - ANSWER.x * 0.5
	button.offset_right = side * ANSWER_STEP + ANSWER.x * 0.5
	return button


# `run`: the run the way ahead ends, whose boons and levels are lost by it
# (null when nothing is); `keeps_echo`: whether its echo is brought back.
# `hint`: a better way there is, told only while there is echo to save.
func ask(title: String, accept_text: String, cancel_text: String, run: RunState = null, keeps_echo := false, hint := "") -> void:
	title_label.text = title
	accept_button.text = accept_text
	cancel_button.text = cancel_text
	accept_button.theme_type_variation = &"PromptAnswerLoss" if run != null else &"PromptAnswer"
	stakes.lay(run, keeps_echo)
	hint_label.text = hint
	hint_label.visible = not hint.is_empty() and stakes.visible and stakes.echo > 0
	_lay_out()
	key_guide.clear_hints(0)
	key_guide.add_hint("Esc", "B", cancel_text)
	key_guide.add_hint("Enter", "A", tr("決定"))
	key_guide.add_hint("← / →", "◀ / ▶", tr("選ぶ"))
	# The asker may have set this question's layer after it was made.
	_view.layer = layer
	_view.show()
	_take_input(true)
	show()
	# The answer waiting for Enter is lit at once; the other is not.
	accept_button.release_focus()
	accept_button.stand = 0.0
	cancel_button.stand = 1.0
	cancel_button.grab_focus()
	_open()


func _lay_out() -> void:
	var bare := not stakes.visible
	var more := stakes.extra() if not bare else 0.0
	_stand(title_label, BARE_TITLE_Y if bare else TITLE_Y - more * 0.5)
	stakes.position = Vector2(root.size.x * 0.5, root.size.y * 0.5 + STAKES_Y - more * 0.5)
	_stand(hint_label, HINT_Y + more * 0.5)
	for button: CrestButton in [cancel_button, accept_button]:
		_stand(button, BARE_ANSWERS_Y if bare else ANSWERS_Y + more * 0.5 + (HINT_ROOM if hint_label.visible else 0.0), ANSWER.y)
	shade.queue_redraw()


# Puts a control's middle this far under the screen's.
func _stand(control: Control, y: float, tall := 60.0) -> void:
	control.offset_top = y - tall * 0.5
	control.offset_bottom = y + tall * 0.5


func _draw_shade() -> void:
	var middle := shade.size.y * 0.5
	shade.draw_rect(Rect2(Vector2.ZERO, shade.size), SHADE)
	var clear := Color(DARK, 0.0)
	HubUI.fall(shade, Rect2(0.0, middle + DARK_FROM - DARK_FALL, shade.size.x, DARK_FALL), clear, DARK, true)
	shade.draw_rect(Rect2(0.0, middle + DARK_FROM, shade.size.x, DARK_TO - DARK_FROM), DARK)
	HubUI.fall(shade, Rect2(0.0, middle + DARK_TO, shade.size.x, DARK_FALL), DARK, clear, true)


# The words behind go as the question comes up. Nothing waits for it: the
# answers work at once.
func _open() -> void:
	if _open_tween != null:
		_open_tween.kill()
	root.modulate.a = 0.0
	_open_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(root, "modulate:a", 1.0, OPEN_TIME)
	for item in behind:
		_open_tween.tween_property(item, "modulate:a", 0.0, OPEN_TIME)


# What was seen fades out, and the words behind come back. The answers take
# no focus or clicks meanwhile, so a second Enter or click lands on what
# follows, not on a fading answer.
func _close() -> void:
	if _view == null or not _view.visible:
		return
	_take_input(false)
	if _open_tween != null:
		_open_tween.kill()
	_open_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_open_tween.tween_property(root, "modulate:a", 0.0, CLOSE_TIME)
	for item in behind:
		_open_tween.tween_property(item, "modulate:a", 1.0, CLOSE_TIME)
	_open_tween.chain().tween_callback(_view.hide)


func _take_input(live: bool) -> void:
	shade.mouse_filter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE
	for button: CrestButton in [cancel_button, accept_button]:
		if not live:
			button.release_focus()
		button.focus_mode = Control.FOCUS_ALL if live else Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		canceled.emit()

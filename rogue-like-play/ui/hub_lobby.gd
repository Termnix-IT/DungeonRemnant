class_name HubLobby
extends Control

# The hub's home, laid out like a game lobby rather than a page of cards:
# five names in one column on the dark at the left, the heroine standing in
# the hall on the right, and nothing between them, so the hall (HubHall)
# that runs behind both is seen whole.
#
# The names are laid straight on the hall, without a plate or a medallion.
# The departure stands first, larger and a little apart; the chosen one grows
# and turns gold over a thin gold line, and the thing in the hall it belongs
# to lights up (HubHall.focus()). The others are the same grey, whatever
# their size.
#
# What the page behind a name would tell is not told here twice. A chosen
# name only adds a few words when there is something to do there (notes): the
# chapter that waits, how many upgrades the echo can buy, a skill slot left
# empty while a skill could fill it, how many foes were newly met. Two of
# them also carry a small light beside the name without being chosen (MARKS):
# blue, the echo's colour, on the upgrades, and white on the bestiary.
#
# Keyboard and gamepad focus chooses, and confirming the focused entry
# enters it. The pointer chooses by resting on a name, and a click enters.
#
# Its things can be held back and brought in (hold(), present()): the names
# come in from the left one after another and the heroine steps in from the
# right, after the game's opening and on the way back from the departure;
# leave() sends them off the same ways as the view goes up to the gate.

signal selection_changed(id: StringName)
signal activated(id: StringName)

# id, menu label
const ENTRIES := [
	[&"departure", "出撃"],
	[&"upgrade", "強化"],
	[&"status", "ステータス"],
	[&"codex", "図鑑"],
	[&"settings", "設定"],
]
# The entries that carry a small light while they have something to tell, and
# the light's colour.
const MARKS := {
	&"upgrade": &"echo",
	&"codex": &"fresh",
}
const HERO_TEXTURE := preload("res://art/characters/mio_lobby.png")
# Where her face and the middle of her soles sit in the texture, as fractions.
const FACE := Vector2(0.38, 0.165)
const FEET := Vector2(0.52, 0.985)
# The soles: her right foot stands on the floor, the left a step behind it.
const SOLES := [Vector2(0.61, 0.985), Vector2(0.42, 0.93)]
# Her lines, by how far the journey has come: before the first chapter's
# clear, after each chapter's (the last one's is the ending), each set
# turning to the chapter ahead. lines_for() picks the set.
const SPEECHES := [
	["準備ができたら、出発しよう。", "残響が貯まったら、強化を忘れずに。", "次は、どこまで行けるかな。", "回廊の奥の、あの気配……今度こそ。"],
	["風の吠える樹海……狼の声が聞こえる。", "強化の組み合わせ、もう少し試してみよう。", "遺跡王の残響が、まだ手に残ってる。"],
	["地下の霊廟から、誰かが呼んでる。", "骨の兵は、振りかぶりをよく見てから。", "残響が、少しずつ重くなっていく。"],
	["残響が流れていく先……深淵へ。", "倒してきた王たちの気配が、まだ残ってる。", "ここまで来たら、最後まで行こう。"],
	["もう、あの声は聞こえない。", "残響は、静かに眠ってる。", "それでも、もう少し深く潜ってみようか。", "段階を上げても、私は負けない。"],
]
const SPEECH_TIME := 4.0
# Room between the line and the end studs, and from the tail's tip to her face.
const SPEECH_GAP := 22.0
const SPEECH_REACH := 46.0
# The names in the 1600×900 base viewport. Each row takes the pointer over the
# whole of its rect; its words stand on a line BASE below the row's top, the
# left edge where the other pages' lists have theirs. The first is taller:
# its words are larger, and what they add stands under them.
const MENU_LEFT := 96.0
const MENU_WIDTH := 420.0
const MENU_TOP := 214.0
const FIRST_HEIGHT := 172.0
const FIRST_BASE := 86.0
const ROW_HEIGHT := 62.0
const ROW_BASE := 42.0
# The gold line under the chosen name, from the line its words stand on: as
# long as this, or past the words the name adds beside it.
const LINE_DROP := 14.0
const LINE_REACH := 320.0
const LINE_PAST := 60.0
# What a name adds: under the first one (from its words' line), after the
# others on the same line. A soft dark behind it, reaching this far past it,
# holds it off the lit things of the hall.
const NOTE_DROP := 45.0
const NOTE_GAP := 28.0
const NOTE_SHADE := Vector2(56.0, 26.0)
# The light beside a name: its room past the word, how high over the words'
# line as a share of their size, its core and its glow.
const MARK_GAP := 20.0
const MARK_LIFT := 0.36
const MARK_CORE := 4.0
const MARK_GLOW := 17.0
# The dark edge round the words, and the dark at the hall's left they stand
# on: how far it runs into the hall.
const EDGE := 6
const SHADE_REACH := 540.0
# How long the pointer must rest on an entry before it is chosen, so one
# crossed on the way to another is not.
const HOVER_INTENT := 0.1
# The texture keeps clear margins for swaying hair, so the figure itself
# stands about 78% of the screen tall.
const HERO_HEIGHT := 0.8
const HERO_CENTER_X := 0.835
const HERO_FEET_Y := 0.965
# How strongly the hall's light catches her edges: the gate's, the lamps'.
const RIM_COLD := 0.5
const RIM_WARM := 0.3
# Bringing the lobby's things in and sending them off: how long the names and
# the heroine take, how far each travels, how much later than the one above
# each name starts (as a share of the way), and how much shorter all of it is
# on the way back from the departure.
const MENU_IN := 0.6
const MENU_STEP := 34.0
const MENU_STAGGER := 0.1
const HERO_IN := 0.7
const HERO_STEP := 46.0
const QUICK := 0.6
const LEAVE_TIME := 0.24

var buttons: Array[Button] = []
var selected := 0
# What each entry adds to its name now ("" for nothing).
var notes := {}
var hero: LobbyHero
var speech_label: Label
var _speech_index := 0
# The set of lines she speaks from now (SPEECHES).
var _lines: Array = SPEECHES[0]
# The entry under the pointer, or -1.
var _hover_index := -1
var _speech_token := 0
var _shadow_texture: GradientTexture2D
var hero_button: Button
var hero_speech: Panel
# The names, drawn on this; it stays in its place and its rows take the pointer.
var menu: Control
# How far the names have come in (0 to 1).
var come := 1.0
# Her things are leaving for the departure: nothing here answers the pointer.
var leaving := false
# How much each name is lit (0 to 1).
var _lit: Array[float] = []
var _turning: Tween
var _light_texture: GradientTexture2D
# How much of her is there (0 to 1), and how far to the right of her place
# she stands, as she steps in.
var _hero_share := 1.0
var _hero_slide := 0.0
var _stage: Tween


func _init() -> void:
	name = "Lobby"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_lights()
	_build_hero()
	_build_menu()
	# What she says draws over the names and the dark they stand on.
	move_child(hero_speech, get_child_count() - 1)
	resized.connect(_place_hero)
	_place_hero()


# The round glow of the lights beside the names.
func _build_lights() -> void:
	var glow := Gradient.new()
	glow.set_color(0, Color.WHITE)
	glow.set_color(1, Color(1, 1, 1, 0))
	glow.add_point(0.45, Color(1, 1, 1, 0.42))
	_light_texture = GradientTexture2D.new()
	_light_texture.gradient = glow
	_light_texture.fill = GradientTexture2D.FILL_RADIAL
	_light_texture.fill_from = Vector2(0.5, 0.5)
	_light_texture.fill_to = Vector2(1.0, 0.5)


func _build_menu() -> void:
	menu = Control.new()
	menu.name = "Menu"
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.draw.connect(_draw_menu)
	var previous: Button
	for index in ENTRIES.size():
		var entry: Array = ENTRIES[index]
		var button := Button.new()
		button.name = String(entry[0]).capitalize().replace(" ", "") + "Entry"
		button.text = tr(entry[1])
		button.theme_type_variation = &"LobbyMenuButton"
		menu.add_child(button)
		var row := row_rect(index)
		button.position = row.position
		button.size = row.size
		_lit.append(1.0 if index == selected else 0.0)
		# A press shows on the line under the name.
		button.draw.connect(menu.queue_redraw)
		button.pressed.connect(_pressed.bind(index))
		button.focus_entered.connect(_focused.bind(index))
		button.mouse_entered.connect(_hovered.bind(index))
		button.mouse_exited.connect(_unhovered.bind(index))
		if previous != null:
			previous.focus_neighbor_bottom = button.get_path()
			button.focus_neighbor_top = previous.get_path()
		previous = button
		buttons.append(button)
	buttons[0].focus_neighbor_top = buttons[0].get_path()
	buttons[-1].focus_neighbor_bottom = buttons[-1].get_path()


static func row_rect(index: int) -> Rect2:
	if index == 0:
		return Rect2(MENU_LEFT, MENU_TOP, MENU_WIDTH, FIRST_HEIGHT)
	return Rect2(MENU_LEFT, MENU_TOP + FIRST_HEIGHT + (index - 1) * ROW_HEIGHT, MENU_WIDTH, ROW_HEIGHT)


# Whether the entry carries its light.
func marked(id: StringName) -> bool:
	return MARKS.has(id) and not notes.get(id, "").is_empty()


func _build_hero() -> void:
	hero = LobbyHero.new()
	hero.name = "Hero"
	hero.texture = HERO_TEXTURE
	# Settle the bright illustration into the lantern light of the hall.
	hero.modulate = get_theme_color(&"hero_tint", &"HubLobby")
	# The gate's light is on her left, the stall's lamps on her right.
	hero.rim_left = Color(HubHall.GATE_COLOUR, RIM_COLD)
	hero.rim_right = Color(HubHall.LAMP_COLOUR, RIM_WARM)
	add_child(hero)
	hero_button = InkTooltip.HintButton.new()
	hero_button.name = "HeroButton"
	hero_button.theme_type_variation = &"CharacterButton"
	hero_button.tooltip_text = tr("話しかける")
	hero_button.focus_mode = Control.FOCUS_NONE
	hero_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hero_button.pressed.connect(talk)
	add_child(hero_button)
	hero_speech = Panel.new()
	hero_speech.name = "HeroSpeech"
	hero_speech.theme_type_variation = &"SpeechPanel"
	hero_speech.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hero_speech)
	# The backing is an ink-wash strip whose brush-stroke tail points at her
	# face; its ends keep their size and the plain middle fits the line.
	speech_label = Label.new()
	speech_label.theme_type_variation = &"ItemNameLabel"
	speech_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speech_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speech_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_speech.add_child(speech_label)
	speech_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backing := hero_speech.get_theme_stylebox(&"panel") as StyleBoxTexture
	# The text keeps clear of the end studs and the tail.
	speech_label.offset_left = backing.texture_margin_left
	speech_label.offset_right = -backing.texture_margin_right
	hero_speech.hide()
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.4, Color(1, 1, 1, 0.75))
	_shadow_texture = GradientTexture2D.new()
	_shadow_texture.gradient = fade
	_shadow_texture.fill = GradientTexture2D.FILL_RADIAL
	_shadow_texture.fill_from = Vector2(0.5, 0.5)
	_shadow_texture.fill_to = Vector2(1.0, 0.5)
	# The gradient renders a frame later; draw the shadow again once it has.
	_shadow_texture.changed.connect(queue_redraw)


# A click on her: she reacts and says the next line, which fades after a while.
func talk() -> void:
	hero.react()
	speech_label.text = tr(_lines[_speech_index % _lines.size()])
	_speech_index += 1
	_fit_speech()
	hero_speech.show()
	UIMotion.of(hero_speech).reveal(UIMotion.SELECT_TIME)
	_speech_token += 1
	var token := _speech_token
	get_tree().create_timer(SPEECH_TIME).timeout.connect(func():
		if token == _speech_token:
			hero_speech.hide())


func _place_hero() -> void:
	var extent := Vector2(HERO_TEXTURE.get_size().aspect(), 1.0) * size.y * HERO_HEIGHT
	var feet := Vector2(size.x * HERO_CENTER_X, size.y * HERO_FEET_Y)
	hero.size = extent
	hero.position = feet - Vector2(extent.x * 0.5, extent.y) + Vector2(_hero_slide, 0.0)
	hero.pivot_offset = Vector2(extent.x * 0.5, extent.y)
	# Only her figure answers the pointer, not the empty corners of the art.
	hero_button.position = hero.position + Vector2(extent.x * 0.24, extent.y * 0.05)
	hero_button.size = Vector2(extent.x * 0.52, extent.y * 0.9)
	_fit_speech()
	queue_redraw()


# The bubble is as wide as its line plus the gap on each side and the two
# ends, and stands beside her face with the tail's tip just short of it.
func _fit_speech() -> void:
	var backing := hero_speech.get_theme_stylebox(&"panel") as StyleBoxTexture
	var font := speech_label.get_theme_font(&"font")
	var line := font.get_string_size(speech_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, speech_label.get_theme_font_size(&"font_size")).x
	hero_speech.size = Vector2(ceilf(line) + SPEECH_GAP * 2.0 + backing.texture_margin_left + backing.texture_margin_right, backing.texture.get_height())
	var face := hero.position + hero.size * FACE
	hero_speech.position = Vector2(maxf(0.0, face.x - SPEECH_REACH - hero_speech.size.x), face.y - hero_speech.size.y * 0.5)


# Her lines for how far the journey has come: the chapters cleared in
# order, one set each, and the last set once the ending has been seen.
static func lines_for(meta: MetaProgress) -> Array:
	if meta.ending_seen():
		return SPEECHES.back()
	var cleared := 0
	for chapter in Chapters.ALL:
		if meta.clears_of(chapter.id) == 0:
			break
		cleared += 1
	return SPEECHES[mini(cleared, SPEECHES.size() - 2)]


func refresh(meta: MetaProgress, chapter: ChapterData) -> void:
	var lines := lines_for(meta)
	if lines != _lines:
		_lines = lines
		_speech_index = 0
	notes[&"departure"] = tr(chapter.display_name) if chapter != null else ""
	var ready := MetaProgress.UPGRADES.filter(func(upgrade: MetaUpgrade) -> bool: return meta.can_buy(upgrade.id)).size()
	notes[&"upgrade"] = tr("強化できる %d件") % ready if ready > 0 else ""
	# An empty slot is told only while a skill she holds could fill it.
	var spare := MetaProgress.SKILLS.filter(func(skill: SkillData) -> bool: return meta.owns_skill(skill.id) and meta.slot_of(skill.id) < 0).size()
	var empty := mini(spare, meta.loadout.count(&""))
	notes[&"status"] = tr("スキルの空き %d枠") % empty if empty > 0 else ""
	var fresh := FoeCatalog.FOES.filter(func(foe: FoeData) -> bool: return meta.is_new(foe.id)).size()
	notes[&"codex"] = tr("新しい敵 %d体") % fresh if fresh > 0 else ""
	menu.queue_redraw()


func selected_id() -> StringName:
	return ENTRIES[selected][0]


func select(index: int) -> void:
	if index == selected:
		return
	selected = index
	hero_speech.hide()
	if _turning != null:
		_turning.kill()
	_turning = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_turning.tween_method(_light.bind(_lit.duplicate()), 0.0, 1.0, UIMotion.SELECT_TIME)
	selection_changed.emit(selected_id())


func focus_selected() -> void:
	buttons[selected].grab_focus()


# `share` of the way from how the names were lit to the chosen one alone.
func _light(share: float, from: Array) -> void:
	for index in _lit.size():
		_lit[index] = lerpf(from[index], 1.0 if index == selected else 0.0, share)
	menu.queue_redraw()


# Keys and the gamepad choose by moving focus and press to enter; the pointer
# chooses by resting on an entry, so one click enters.
func _pressed(index: int) -> void:
	if not is_visible_in_tree() or leaving:
		return
	select(index)
	activated.emit(selected_id())


# Resting on an entry chooses it, and focus follows so keys go on from there.
func _hovered(index: int) -> void:
	_hover_index = index
	await get_tree().create_timer(HOVER_INTENT).timeout
	if _hover_index == index and is_visible_in_tree() and not leaving:
		select(index)
		buttons[index].grab_focus()


func _unhovered(index: int) -> void:
	if _hover_index == index:
		_hover_index = -1


# A click gives focus on mouse down; the click itself chooses on release, so
# only focus that keys or the gamepad moved chooses here.
func _focused(index: int) -> void:
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		select(index)


func _draw() -> void:
	# A soft pool of shade, and a darker contact shadow right under her boots,
	# ground the heroine on the floor.
	var feet := hero.position + hero.size * FEET
	var shadow := get_theme_color(&"shadow", &"HubLobby")
	shadow.a *= _hero_share
	draw_texture_rect(_shadow_texture, Rect2(feet - Vector2(200, 32), Vector2(400, 64)), false, Color(shadow, shadow.a * 0.7))
	for sole: Vector2 in SOLES:
		var at := hero.position + hero.size * sole
		draw_texture_rect(_shadow_texture, Rect2(at - Vector2(62, 11), Vector2(124, 22)), false, shadow)


func _colour(item: StringName, share := 1.0) -> Color:
	var colour := get_theme_color(item, &"HubLobby")
	return Color(colour, colour.a * share)


# The dark the names stand on, and the names, each in as far as it has come.
func _draw_menu() -> void:
	# It starts past the screen's edge: the whole page slides in from the left.
	var dark := _colour(&"shade", come)
	menu.draw_rect(Rect2(-UIMotion.PAGE_DISTANCE, 0.0, UIMotion.PAGE_DISTANCE, size.y), dark)
	HubUI.fall(menu, Rect2(0.0, 0.0, SHADE_REACH * 0.45, size.y), dark, Color(dark, dark.a * 0.55))
	HubUI.fall(menu, Rect2(SHADE_REACH * 0.45, 0.0, SHADE_REACH * 0.55, size.y), Color(dark, dark.a * 0.55), Color(dark, 0.0))
	var late := MENU_STAGGER * (ENTRIES.size() - 1)
	for index in ENTRIES.size():
		var arrived := clampf((come * (1.0 + late) - MENU_STAGGER * index), 0.0, 1.0)
		_draw_entry(index, arrived)


func _draw_entry(index: int, arrived: float) -> void:
	if arrived <= 0.0:
		return
	var id: StringName = ENTRIES[index][0]
	var lit := _lit[index]
	var first := index == 0
	var font := get_theme_font(&"font", &"HubLobby")
	var rest := get_theme_font_size(&"first_rest" if first else &"row_rest", &"HubLobby")
	var full := get_theme_font_size(&"first_lit" if first else &"row_lit", &"HubLobby")
	# At rest and chosen the words are set at their own size; between the two
	# the larger is drawn smaller, so no size is set for a single frame.
	var pixels := rest if lit <= 0.0 else full
	var scale := 1.0 if lit <= 0.0 else lerpf(float(rest) / full, 1.0, lit)
	var row := row_rect(index)
	var at := row.position + Vector2(-MENU_STEP * (1.0 - arrived), FIRST_BASE if first else ROW_BASE)
	var words: String = buttons[index].text
	var pressed := buttons[index].get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
	var end := at + Vector2(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x * scale, 0.0)
	var middle := end + Vector2(MARK_GAP, -pixels * scale * MARK_LIFT)
	if marked(id):
		end.x = middle.x
	var note: String = notes.get(id, "")
	var note_font := get_theme_font(&"note_font", &"HubLobby")
	var note_size := get_theme_font_size(&"note", &"HubLobby")
	var spot := Vector2(at.x + 2.0, at.y + NOTE_DROP) if first else end + Vector2(NOTE_GAP, -3.0)
	var note_wide := note_font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, note_size).x
	# It comes once the name has grown, clear of the words beside it.
	var told := 0.0 if note.is_empty() else smoothstep(0.5, 1.0, lit) * arrived
	if told > 0.0:
		var room := Rect2(spot - Vector2(0.0, note_size), Vector2(note_wide, note_size * 1.3))
		menu.draw_texture_rect(_light_texture, room.grow_individual(NOTE_SHADE.x, NOTE_SHADE.y, NOTE_SHADE.x, NOTE_SHADE.y), false, _colour(&"shade", told))
	if lit > 0.0 and not pressed:
		var reach := LINE_REACH if first or note.is_empty() else maxf(LINE_REACH, spot.x + note_wide + LINE_PAST - at.x)
		HubUI.trail(menu, at + Vector2(0.0, LINE_DROP), at + Vector2(reach * lit, LINE_DROP), _colour(&"line", arrived * lit))
	menu.draw_set_transform(at, 0.0, Vector2.ONE * scale)
	menu.draw_string_outline(font, Vector2.ZERO, words, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, EDGE, _colour(&"edge", arrived))
	menu.draw_string(font, Vector2.ZERO, words, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, _colour(&"words_rest", arrived).lerp(_colour(&"words_lit", arrived), lit))
	menu.draw_set_transform(Vector2.ZERO)
	if marked(id):
		menu.draw_texture_rect(_light_texture, Rect2(middle - Vector2.ONE * MARK_GLOW, Vector2.ONE * MARK_GLOW * 2.0), false, _colour(MARKS[id], arrived * 0.75))
		menu.draw_circle(middle, MARK_CORE, _colour(MARKS[id], arrived), true, -1.0, true)
	if told > 0.0:
		menu.draw_string_outline(note_font, spot, note, HORIZONTAL_ALIGNMENT_LEFT, -1, note_size, EDGE, _colour(&"edge", told))
		menu.draw_string(note_font, spot, note, HORIZONTAL_ALIGNMENT_LEFT, -1, note_size, _colour(&"note", told))


# --- Coming in and going off ---

# Everything in its place, nothing moving: as the lobby stands at rest.
func settle() -> void:
	if _stage != null:
		_stage.kill()
	leaving = false
	menu.modulate.a = 1.0
	_bring(1.0)
	_set_hero(1.0, 0.0)


# Held back, out of sight, before present() brings them in.
func hold() -> void:
	if _stage != null:
		_stage.kill()
	leaving = false
	_bring(0.0)
	_set_hero(0.0, HERO_STEP)


# The names come in from the left and she steps in from the right. `quick`
# on the way back from the departure.
func present(quick: bool) -> void:
	hold()
	var pace := QUICK if quick else 1.0
	_stage = create_tween().set_parallel()
	_stage.tween_method(_bring, 0.0, 1.0, MENU_IN * pace).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_stage.tween_method(_step_in, 0.0, 1.0, HERO_IN * pace).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# Off the ways they came, as the view goes up to the gate; then the lobby is
# hidden.
func leave() -> void:
	if _stage != null:
		_stage.kill()
	leaving = true
	hero_speech.hide()
	_stage = create_tween().set_parallel()
	_stage.tween_method(_bring, 1.0, 0.0, LEAVE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_stage.tween_method(_step_in, 1.0, 0.0, LEAVE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_stage.chain().tween_callback(func():
		hide()
		settle())


func _bring(share: float) -> void:
	come = share
	menu.queue_redraw()


func _step_in(share: float) -> void:
	_set_hero(share, HERO_STEP * (1.0 - share))


func _set_hero(share: float, slide: float) -> void:
	_hero_share = share
	_hero_slide = slide
	hero.modulate = Color(get_theme_color(&"hero_tint", &"HubLobby"), share)
	_place_hero()

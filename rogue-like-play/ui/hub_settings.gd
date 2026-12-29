class_name HubSettings
extends Control

# The settings page: every setting in one column down the left, its value
# close beside its name, in three groups set apart by room alone (the sounds;
# what is seen; the help and the end of the game). Only the row under the
# cursor is lit and large; nothing is told that its name and value do not say,
# but for what a run would lose by ending the game in it.
#
# A setting is tried where it takes effect. For the shake, the controls guide
# and the boons the whole screen behind the column becomes the fight itself (a
# FightStage), and for the last two what stands over the fight as well (the
# ActionHud), in its place and at its size. A volume is only heard: a blow at
# each step of the volumes of everything and of the effects, a battle tune for
# the music's, the field's air for the ambience's (the last two at the base; in
# a run the run's own are sounding already). The screen's mode and the language
# change the whole screen by themselves.
#
# Up and down go through the list, left and right change the setting under
# the cursor, Q / E (LB / RB) jump from group to group, and Enter takes an
# action (a choice's next value, a volume's sound again). The pointer chooses a
# row by resting on it or clicking, sets a volume by clicking or dragging along
# its bar, and changes a choice by the marks at its sides. Changes apply at
# once and are stored by GameSettings when the hub reports them, so the page
# holds no primary action.
# A row opens the help: the game's rules that the screens keep out of their
# way, by topic. The last row ends the game, once a prompt has asked.
# The same page opens over the dungeon from its menu (DungeonMenu), so it
# reaches nothing outside itself: whoever shows it listens to its signals.
#
# The column is one focusable control that draws itself in a design space of
# 1520x686 scaled to its rect, in the colours and faces of the theme's
# SettingsStage type. At the base a child behind it darkens the whole screen
# so the words read on the hall; over the dungeon the menu has darkened the
# field already. The help is a view of its own (HelpView) and the question
# before the end of the game a prompt, each on its own layer.

signal changed
# The cursor went to another row: the keys that do something change with it.
signal turned
# The help opened from its row; the screen showing the page updates its keys.
signal help_opened
# The help's close was clicked (the close among its keys); whoever shows
# the page closes it as its own Esc would.
signal help_close_requested
# The help's practice ground was asked for (at the base only).
signal practice_requested
# The language row chose another language (already set in the settings);
# whoever shows the page rebuilds its words in it.
signal language_changed

const QUIT_BODY := "設定と拠点での強化は保存済みです。"
# In a run nothing of it is kept (the base saves at a run's start and end).
const QUIT_BODY_IN_RUN := "探索の途中で終了すると、この探索のレベル・強化・得た残響は残らず、最後に保存した拠点の状態に戻ります。"

# The same, told beside the row before it is asked.
const QUIT_LOSS := "この探索のレベル・強化・残響は残りません"

# The help's layer: over the page and the fight's menu, under the quit's
# question.
const HELP_LAYER := 15
# The settings' groups: the rows of each. The language (row 9) is changed at
# the base only: the dungeon's menu leaves it out (rows_of).
const GROUPS := [[0, 1, 2, 3], [4, 5, 9, 6, 10], [7, 8]]
const LANGUAGE_ROW := 9
const CAPTIONS := ["全体の音量", "音楽", "効果音", "環境音", "画面の揺れ", "画面モード", "操作の案内", "ヘルプ", "ゲームの終了", "言語", "強化の表示"]
# The help's topics, in order: [title, points], each point a line of its own
# behind a gilt star, as action games' tips are told, in the polite form
# the game's other messages use. Callers name the topics by index.
const TOPIC_RUN := 0
const TOPIC_GROWTH := 1
const TOPIC_CONTROLS := 2
# The demonstrations: the fight's moves shown as they are in play (HelpView).
const TOPIC_DEMOS := 3
const TOPIC_CODEX := 4
const TOPIC_BOONS := 5
const TOPIC_EVENTS := 6
const HELP := [
	["探索の流れ", [
		"探索はいつもLv 1から始まります。分かれ道で行き先の門を選び、章の最後のボスを倒すと踏破です。",
		"フィールドは決まった時間を生き延びるか、決まった数の敵を倒すと制圧です。目標は画面上に出ます。",
		"アリーナは、すべてのウェーブを倒すと制圧です。",
		"宝石を拾うとレベルが上がり、カード3枚（拠点の強化で4枚）から強化を1つ選びます。カードは光ってから選べます。",
		"エリアの報酬（強化・回復・残響）は、制圧すると受け取れます。どのエリアも、制圧すると報酬とは別に残響を少し得られます。",
		"HPは次のエリアへ持ち越します。レベルとレベルアップの強化は、探索が終わると消えます。",
		"最後の章を踏破すると「難易度の段階」が開きます。出撃画面で段階を上げるほど制約が重なり、持ち帰る残響が1段階ごとに1割増えます。",
		"開いている最高の段階で最後の章を踏破すると、次の段階が開きます。",
	]],
	["残響と強化", [
		"残響は、エリアの制圧、残響の報酬、精鋭の撃破、ボスの撃破で手に入ります。踏破・敗北・中断のどれでも、すべて持ち帰れます。",
		"各エリアで最初の精鋭を倒すと、次のレベルアップか強化報酬に「精鋭の加護」が付きます。進化できる相方を優先し、1回無料で引き直せます。",
		"拠点の「強化」で残響を使うと、ずっと続く強化を習得できます。",
		"強化は「残響の灯」から枝分かれします。左は体、右はレベルアップ、上はスキル、右上は武器、下は必殺技の枝です。",
		"線でつながった手前の節を習得すると、次の節を買えます。",
		"覚えたスキル・武器・必殺技は、拠点の「ステータス」で付け替えます。",
		"習得した強化は自動で保存されます。",
	]],
	["操作", [
		"攻撃はマウス（ゲームパッドは右スティック。倒していなければ移動の向き）の方向へ振ります。向きは足元の矢じりで分かります。続けて押すと連撃、長押しで溜め攻撃です。",
		"床の赤い印が埋まる前に外へ。ダッシュ中は無敵で、敵をすり抜けます。",
		"攻撃や弾を直前にダッシュでかわすと金の残像が出ます。ダッシュ後0.6秒以内に攻撃すると、連撃の最後の一撃で反撃します。",
		"必殺技は、攻撃を当てる・敵を倒す・傷を負うとゲージが溜まり、満ちると使えます。",
		"拠点では、矢印キー（ゲームパッドは十字キー）で選び、Enter（A）で決定、Esc（B）で戻ります。",
	]],
	["実演", []],
	["図鑑", [
		"拠点の「図鑑」で、探索中に出会った敵を見返せます。",
		"Enter（A）で「観察」に切り替えると、その敵が実際に動き、攻撃するところを見られます。",
		"出会っていない敵は、影と「？？？」で表示されます。",
		"Q・E（ゲームパッドはLB・RB）で種類を切り替えます。",
	]],
	["強化と状態異常", [
		"レベルアップの強化は、連撃・範囲・回避・属性・状態異常・スキル・守りの系統に分かれ、自由に組み合わせられます。",
		"感電した敵は、4秒のあいだ歩く速さが3割落ちます。",
		"燃えている敵は、3秒のあいだ0.5秒ごとに、燃やした一撃の3割のダメージを受けます。",
		"連鎖雷と放電は雷刃を、燃え移りは業火・炎の技・霊火の足跡のどれかを持っていると、カードに出ます。",
		"「締めの一撃」は連撃の最後の段です。剣と槍は3段目、大槌は2段目です。",
		"取った強化は、探索中のメニュー（Esc、ゲームパッドはSTART）で見返せます。",
	]],
	["イベントと呪い", [
		"分かれ道のイベントは、戦闘のない立ち寄り先です。残響やHPと引き換えに、強化や回復を得られます。",
		"呪いは探索の終わりまで残ります。1つ受けるごとに、以後のエリアで得る残響が5割増えます。",
		"脆さ：受けるダメージが2増えます。",
		"鈍足：移動速度が12%落ちます。",
		"渇き：あらゆる回復が半分になります。",
		"第4章の浄めの泉では、残響を払って呪いを解けます。",
	]],
]
# The controls topic's table, over its points: [what it does, the keys, the
# gamepad's buttons], each key on a cap of its own.
const HELP_KEYS := [
	["移動", ["WASD", "矢印キー"], ["左スティック", "十字キー"]],
	["攻撃", ["左クリック"], ["X", "RT"]],
	["狙い", ["マウス"], ["右スティック"]],
	["回避", ["Space"], ["A", "RB"]],
	["スキル", ["Q", "E"], ["Y", "B"]],
	["必殺技", ["R"], ["LB"]],
	["強化を選ぶ", ["1", "2", "3", "クリック"], ["◀ / ▶", "A"]],
	["メニュー", ["Esc"], ["START"]],
]
const DESIGN := Vector2(1520.0, 686.0)
const SLIDERS: Array[int] = [0, 1, 2, 3]
const SHAKE_ROW := 4
const DISPLAY_ROW := 5
const CONTROLS_ROW := 6
const HELP_ROW := 7
const QUIT_ROW := 8
const BOONS_ROW := 10
const ACTION_WORDS := {7: "開く", 8: "終了"}
# The rows tried with the fight behind the column, and with which scene; how
# many world px are seen across, and how far its middle is from the room's
# (so that the fight stands clear of the column).
const TRIALS := {4: &"shake", 6: &"bout", 10: &"bout"}
const FIELD_VIEW := 1060.0
const FIELD_LOOK := Vector2(-150.0, 0.0)
# The field waits for the cursor to rest, so that passing over a row brings
# nothing up; then how long it takes to come and to go (seconds).
const FIELD_WAIT := 0.22
const FIELD_IN := 0.35
const FIELD_OUT := 0.2
const FIELD_DUSK := 0.35
# How much of the screen the dark under the column covers whole, and how much
# more it takes to be gone; and the dark itself.
const SHADE_WHOLE := 0.3
const SHADE_FALL := 0.24
const SHADE := 0.92
# The HUD tried on the field: over the menu of a run, under the help. The
# boons it shows are only examples.
const HUD_LAYER := 10
const SAMPLE_BOONS: Array[StringName] = [&"thunder_blade", &"whirlwind", &"life_feast", &"gale_step", &"chain_lightning"]
# The blow a volume is tried with: its sounds, as loud as in the fight, and
# the least time between two (seconds).
const BLOW := [[&"slash", -18.0], [&"hit", -18.0]]
const BLOW_GAP := 0.14
const MUSIC_ROW := 1
const AMBIENCE_ROW := 3
# The column, the height of a row and the room between two groups; the line
# the words stand on and the one under the row chosen, from the row's top.
const LIST := Rect2(56.0, 30.0, 420.0, 626.0)
const ROW := 46.0
const GROUP_GAP := 30.0
const BASE := 31.0
const LINE := 43.0
# A volume's bar: from where at the least, and to where; and the room for its
# number's sign.
const TRACK_LEFT := 160.0
const TRACK_RIGHT := 330.0
const TRACK_GAP := 20.0
const SIGN_ROOM := 20.0
# The marks at a lit choice's sides.
const STEP_ROOM := 22.0
const MOVE_TIME := UIMotion.SELECT_TIME
const CHANGE_TIME := UIMotion.GOLD_TIME
# The veil runs this far past the screen's edges, to cover it as the page
# slides in.
const VEIL_MARGIN := 40.0
# And the field a little, so that its soft edge is never seen.
const FIELD_BLEED := 4.0

var quit_prompt: ChoicePrompt
# Set by the dungeon's menu, so the prompt says what a run loses.
var in_run := false
# What ending the game does; tests replace it.
var quit_action := func(): get_tree().quit()
var settings: GameSettings
# The row under the cursor (its place in CAPTIONS).
var focused_row := 0
var help_shown := false
var help_layer: CanvasLayer
var help_view: HelpView
var help_close_hint: Button
# The help's open topic (its place in HELP).
var selected_topic: int:
	get:
		return help_view.topic if help_view != null else 0
var _veil: Control
# The field behind the column, the HUD over it, and how far they have come up
# (0 to 1). All that a setting is tried with stops when the cursor leaves the
# row or the page is left.
var stage: FightStage
var hud: ActionHud
var field := 0.0
var _staged: StringName = &""
var _samples: BuildState
var _tuning := false
var _air: BattleAmbience
var _clock := 0.0
var _kicks := {}
# [rect, id] of every place the pointer can act on; a volume's bar by row.
var _zones: Array = []
var _tracks := {}
var _hover: Variant = null
# The row the pointer rests on and since when, and the volume being dragged.
var _rest_row := -1
var _rest_since := 0.0
var _dragging := -1
var _screen := Rect2()
var _origin := Vector2.ZERO
var _zoom := 1.0
var _quiet := true


func _ready() -> void:
	theme_type_variation = &"SettingsStage"
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not in_run:
		_veil = Control.new()
		_veil.name = "Veil"
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_veil.show_behind_parent = true
		_veil.draw.connect(_draw_veil)
		add_child(_veil)
	quit_prompt = ChoicePrompt.new()
	add_child(quit_prompt)
	# Over the dungeon's menu as well as the hub.
	quit_prompt.layer = 20
	quit_prompt.confirmed.connect(func():
		quit_prompt.hide()
		quit_action.call())
	quit_prompt.canceled.connect(func():
		quit_prompt.hide()
		grab_focus())
	stage = FightStage.new()
	stage.name = "Trial"
	stage.show_behind_parent = true
	stage.dissolves = true
	stage.hide()
	add_child(stage)
	stage.flood(FIELD_DUSK)
	visibility_changed.connect(_try_setting)
	_build_help()
	resized.connect(_fit)
	theme_changed.connect(_fit)
	visibility_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit.call_deferred)
	_fit()


# Places the design space in the rect, and the veil and the field over the
# screen.
func _fit() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_zoom = minf(size.x / DESIGN.x, size.y / DESIGN.y)
	_origin = ((size - DESIGN * _zoom) * 0.5).round()
	var screen := Rect2(Vector2.ZERO, size)
	if is_inside_tree():
		screen = get_global_transform().affine_inverse() * get_viewport_rect()
	_screen = screen
	if stage != null:
		stage.position = screen.position - Vector2.ONE * FIELD_BLEED
		stage.size = screen.size + Vector2.ONE * FIELD_BLEED * 2.0
	if _veil != null:
		_veil.position = screen.position - Vector2.ONE * VEIL_MARGIN
		_veil.size = screen.size + Vector2.ONE * VEIL_MARGIN * 2.0
		_veil.queue_redraw()
	queue_redraw()


# --- The settings ---

# A group's rows in order; in a run, without the language, whose change
# rebuilds the base's words.
func rows_of(group: int) -> Array[int]:
	var shown: Array[int] = []
	shown.assign(GROUPS[group])
	if in_run:
		shown.erase(LANGUAGE_ROW)
	return shown


# Every row shown, in the list's order.
func shown_rows() -> Array[int]:
	var shown: Array[int] = []
	for group in GROUPS.size():
		shown.append_array(rows_of(group))
	return shown


func group_of(row: int) -> int:
	for group in GROUPS.size():
		if (GROUPS[group] as Array).has(row):
			return group
	return 0


# &"slider" (a volume), &"cycle" (one of a few choices) or &"action".
static func kind(row: int) -> StringName:
	if SLIDERS.has(row):
		return &"slider"
	return &"action" if ACTION_WORDS.has(row) else &"cycle"


# A volume from 0 to 100.
func percent(row: int) -> int:
	return settings.volume_percent([settings.volume, settings.music_volume, settings.effects_volume, settings.ambience_volume][row])


# A choice's names, as shown.
func choices(row: int) -> Array[String]:
	var names: Array[String] = []
	match row:
		SHAKE_ROW:
			names.assign(GameSettings.SHAKE_NAMES.map(func(name: String) -> String: return tr(name)))
		DISPLAY_ROW:
			names.assign(GameSettings.DISPLAY_NAMES.map(func(name: String) -> String: return tr(name)))
		CONTROLS_ROW:
			names.assign(GameSettings.CONTROLS_NAMES)
		BOONS_ROW:
			names.assign(GameSettings.BOONS_NAMES)
		LANGUAGE_ROW:
			names.assign(GameSettings.LANGUAGE_NAMES)
	return names


# Which of a choice's names is set.
func chosen(row: int) -> int:
	match row:
		SHAKE_ROW:
			return settings.shake_level
		DISPLAY_ROW:
			return 1 if settings.fullscreen else 0
		CONTROLS_ROW:
			return 0 if settings.show_controls else 1
		BOONS_ROW:
			return 0 if settings.show_boons else 1
		LANGUAGE_ROW:
			return GameSettings.LANGUAGES.find(settings.shown_language())
	return 0


# The row's value as words: "80%", "標準", "開く".
func value_text(row: int) -> String:
	if settings == null:
		return ""
	match kind(row):
		&"slider":
			return "%d%%" % percent(row)
		&"cycle":
			return choices(row)[chosen(row)]
	return tr(ACTION_WORDS[row])


# Sets a volume (0 to 100, in steps of 5) or a choice, applies it at once
# and reports it; false when nothing changed.
func put(row: int, to: int) -> bool:
	if settings == null:
		return false
	if kind(row) == &"slider":
		var level := clampi(roundi(to / 5.0) * 5, 0, 100)
		if level == percent(row):
			return false
		match row:
			0:
				settings.volume = level / 100.0
			1:
				settings.music_volume = level / 100.0
			2:
				settings.effects_volume = level / 100.0
			3:
				settings.ambience_volume = level / 100.0
		settings.apply_volume()
	elif kind(row) == &"cycle":
		var choice := clampi(to, 0, choices(row).size() - 1)
		if choice == chosen(row):
			return false
		match row:
			SHAKE_ROW:
				settings.shake_level = choice
				# Tried at once: the blows again, at the new strength.
				if _staged == TRIALS[SHAKE_ROW]:
					stage.replay()
			DISPLAY_ROW:
				settings.fullscreen = choice == 1
				settings.apply_display()
			CONTROLS_ROW:
				settings.show_controls = choice == 0
			BOONS_ROW:
				settings.show_boons = choice == 0
			LANGUAGE_ROW:
				settings.language = GameSettings.LANGUAGES[choice]
	else:
		return false
	_kick(&"change")
	if not _blow(row):
		_sound(&"ui_move")
	if row == LANGUAGE_ROW:
		language_changed.emit()
	else:
		changed.emit()
	queue_redraw()
	return true


# A step up or down for the setting under the cursor: 5% of a volume, the
# next or the last of a choice (round again past its ends, but for the
# language, which stops at them).
func change(by: int) -> bool:
	match kind(focused_row):
		&"slider":
			return put(focused_row, percent(focused_row) + by * 5)
		&"cycle":
			var count := choices(focused_row).size()
			var to := chosen(focused_row) + by
			return put(focused_row, clampi(to, 0, count - 1) if focused_row == LANGUAGE_ROW else posmod(to, count))
	return false


# Enter (A): the help opens, the game asks before it ends, or a choice
# takes its next value.
func accept() -> void:
	match focused_row:
		HELP_ROW:
			open_help(TOPIC_RUN)
			help_opened.emit()
		QUIT_ROW:
			ask_quit()
		_:
			if kind(focused_row) == &"cycle":
				change(1)
			else:
				_blow(focused_row)


# Moves the cursor to a row.
func choose(row: int) -> void:
	if row == focused_row or not shown_rows().has(row):
		return
	focused_row = row
	_kick(&"move")
	_sound(&"ui_move")
	queue_redraw()
	turned.emit()


# Moves the cursor along the list.
func step(by: int) -> void:
	var shown := shown_rows()
	choose(shown[clampi(shown.find(focused_row) + by, 0, shown.size() - 1)])


# Goes to the first row of the next group (the previous with -1).
func turn(by: int) -> void:
	show_group(posmod(group_of(focused_row) + by, GROUPS.size()))


# Puts the cursor on a group's first row.
func show_group(group: int) -> void:
	choose(rows_of(group)[0])


func refresh(value: GameSettings) -> void:
	settings = value
	queue_redraw()


func focus_first() -> void:
	if help_shown:
		close_help()
	focused_row = shown_rows()[0]
	grab_focus()
	queue_redraw()


# Puts the cursor on the language's row.
func focus_language() -> void:
	focused_row = LANGUAGE_ROW
	grab_focus()
	queue_redraw()


# The keys that do something here, for the guide of whoever shows the page.
func tell_keys(guide: KeyGuide) -> void:
	if help_shown:
		guide.add_hint("↑ / ↓", "▲ / ▼", tr("項目"))
	elif kind(focused_row) == &"action":
		guide.add_hint("Enter", "A", tr(ACTION_WORDS[focused_row]), accept)
	else:
		guide.add_hint("← / →", "◀ / ▶", tr("変更"))


# Opening the page: the rows arrive top first.
func play_entrance() -> void:
	_kick(&"open")


func _sound(cue: StringName) -> void:
	if not _quiet and is_visible_in_tree():
		GameAudio.play(self, cue, -22.0)


# A blow heard at the volume of everything or of the effects; false for the
# other rows. Steps in quick succession are one blow.
func _blow(row: int) -> bool:
	if row != 0 and row != 2:
		return false
	if _since(&"blow") >= BLOW_GAP:
		_kick(&"blow")
		if is_visible_in_tree():
			for sound: Array in BLOW:
				GameAudio.play(self, sound[0], sound[1])
	return true


# --- Clock ---

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_quiet = false
	_clock += delta
	# As in the lobby and the help, resting the pointer on a row chooses it.
	if _rest_row >= 0 and _rest_row != focused_row and _clock - _rest_since >= HubLobby.HOVER_INTENT and not help_shown and not quit_prompt.visible:
		choose(_rest_row)
	_try_setting(delta)
	queue_redraw()


# Keeps what the setting under the cursor is tried with in step with the
# cursor: started when the cursor rests on its row, stopped when it leaves
# or the page (or the help over it) hides it.
func _try_setting(delta := 0.0) -> void:
	if stage == null or settings == null:
		return
	var live := is_visible_in_tree() and not help_shown
	var scene: StringName = TRIALS.get(focused_row, &"") if live else &""
	if scene == _staged and scene != &"":
		field = move_toward(field, 1.0, delta / FIELD_IN)
	elif scene != _staged:
		# The field goes before another comes; at once with the page.
		field = move_toward(field, 0.0, delta / FIELD_OUT) if live else 0.0
		if field <= 0.0:
			stage.hide()
			stage.halt()
			_staged = &""
	if scene != &"" and _staged == &"" and _since(&"move") >= FIELD_WAIT:
		_staged = scene
		# Laid over the screen from where the page has come to rest.
		_fit()
		stage.show()
		stage.show_scene(_trial_scene, 0, FIELD_VIEW, FIELD_LOOK)
	stage.modulate.a = field
	_try_hud()
	var tune := live and focused_row == MUSIC_ROW and not in_run
	if tune != _tuning:
		_tuning = tune
		GameMusic.cue(self, &"battle" if tune else &"hub")
	var air := live and focused_row == AMBIENCE_ROW and not in_run
	if air and _air == null:
		_air = BattleAmbience.new()
		add_child(_air)
	elif not air and _air != null:
		_air.queue_free()
		_air = null


# What stands over the fight, for the settings that change it.
func _try_hud() -> void:
	var over := _staged == TRIALS[CONTROLS_ROW]
	if over and hud == null:
		hud = ActionHud.new()
		add_child(hud)
		hud.layer = HUD_LAYER
	if hud == null:
		return
	hud.visible = over
	if over:
		if _samples == null:
			_samples = BuildState.new(RunState.BOONS)
			for id in SAMPLE_BOONS:
				_samples.restore(id, 1)
		hud.show_sample(stage.area, _samples, field)
		hud.guide.visible = settings.show_controls
		hud.boons.visible = settings.show_boons


# The scene of the trial, shaking as hard as the shake is set.
func _trial_scene(area: StageArea) -> void:
	StageScenes.scene(_staged).call(area)
	area.shake_scale = settings.shake_scale()


func _kick(what: StringName) -> void:
	_kicks[what] = _clock


func _since(what: StringName) -> float:
	return _clock - float(_kicks.get(what, -1000.0))


func _eased(what: StringName, time: float) -> float:
	var share := clampf(_since(what) / time, 0.0, 1.0)
	return 1.0 - pow(1.0 - share, 3.0)


# A value's small jump as it changes (1 at rest).
func _pop() -> float:
	return 1.0 + 0.18 * (1.0 - _eased(&"change", CHANGE_TIME))


# --- Input ---

func _gui_input(event: InputEvent) -> void:
	if help_shown or quit_prompt.visible:
		return
	if event is InputEventMouseMotion:
		var zone: Variant = _zone_at(event.position)
		_hover = zone
		var row: int = (zone as Array)[1][1] if zone != null else -1
		if row != _rest_row:
			_rest_row = row
			_rest_since = _clock
		if _dragging >= 0:
			_drag_to(event.position)
		return
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if not event.pressed:
			_dragging = -1
			return
		grab_focus()
		var zone: Variant = _zone_at(event.position)
		if zone != null:
			_press((zone as Array)[1], event.position)
		accept_event()
		return
	var handled := true
	if event.is_action_pressed(&"ui_up", true):
		step(-1)
	elif event.is_action_pressed(&"ui_down", true):
		step(1)
	elif event.is_action_pressed(&"ui_left", true):
		change(-1)
	elif event.is_action_pressed(&"ui_right", true):
		change(1)
	elif event.is_action_pressed(&"ui_accept"):
		accept()
	elif _pressed(event, KEY_Q, JOY_BUTTON_LEFT_SHOULDER):
		turn(-1)
	elif _pressed(event, KEY_E, JOY_BUTTON_RIGHT_SHOULDER):
		turn(1)
	else:
		handled = false
	if handled:
		accept_event()


func _pressed(event: InputEvent, key: Key, button: int) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and event.keycode == key
	return event is InputEventJoypadButton and event.pressed and event.button_index == button


# A place the pointer clicked: [&"item", row] (the cursor goes there),
# [&"step", row, by], [&"track", row] (a volume's bar, set where it was
# clicked and dragged from there) and [&"act", row].
func _press(id: Variant, at := Vector2.ZERO) -> void:
	var what: Array = id
	choose(what[1])
	match what[0]:
		&"step":
			change(what[2])
		&"track":
			_dragging = what[1]
			_drag_to(at)
		&"act":
			accept()


# Sets the volume being dragged from where the pointer is along its bar.
func _drag_to(point: Vector2) -> void:
	if not _tracks.has(_dragging):
		return
	var track: Rect2 = _tracks[_dragging]
	var x := (point.x - _origin.x) / _zoom
	put(_dragging, roundi(clampf((x - track.position.x) / track.size.x, 0.0, 1.0) * 100.0))


func _zone(rect: Rect2, id: Variant) -> void:
	_zones.append([rect, id])


func _zone_at(point: Vector2) -> Variant:
	var at := (point - _origin) / _zoom
	for index in range(_zones.size() - 1, -1, -1):
		if (_zones[index][0] as Rect2).has_point(at):
			return _zones[index]
	return null


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = null
		_rest_row = -1
		_dragging = -1


# --- Drawing ---

func _colour(item: StringName, share := 1.0) -> Color:
	var colour := get_theme_color(item)
	return Color(colour, colour.a * share)


func _face(item: StringName) -> Font:
	return get_theme_font(item)


func _size(item: StringName) -> int:
	return get_theme_font_size(item)


func _words(at: Vector2, words: String, face: StringName, size: StringName, colour: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, pop := 1.0) -> void:
	draw_string(_face(face), at, words, align, width, roundi(_size(size) * pop), colour)


func _width(words: String, face: StringName, size: StringName) -> float:
	return _face(face).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(size)).x


# A rect whose colour runs from `first` at its left to `last` at its right.
func _fall(canvas: CanvasItem, rect: Rect2, first: Color, last: Color) -> void:
	canvas.draw_polygon(
		PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([first, last, last, first]))


# A soft round light.
func _glow(centre: Vector2, radius: float, colour: Color) -> void:
	var points := PackedVector2Array([centre])
	var colours := PackedColorArray([colour])
	for index in 33:
		points.append(centre + Vector2.from_angle(TAU * index / 32.0) * radius)
		colours.append(Color(colour, 0.0))
	for index in 32:
		draw_polygon(PackedVector2Array([points[0], points[index + 1], points[index + 2]]), PackedColorArray([colours[0], colours[index + 1], colours[index + 2]]))


# The veil over the hall: dark all over, darker still under the list.
func _draw_veil() -> void:
	var room := Rect2(Vector2.ZERO, _veil.size)
	_veil.draw_rect(room, _colour(&"veil", 0.78))
	_fall(_veil, Rect2(0.0, 0.0, room.size.x * 0.56, room.size.y), _colour(&"veil", 0.5), _colour(&"veil", 0.0))


func _draw() -> void:
	_zones.clear()
	_tracks.clear()
	if settings == null:
		return
	var under := 1.0 if in_run else field
	if under > 0.0:
		# The dark the column stands in, over the field (the hall has its veil).
		var whole := Vector2(_screen.size.x * SHADE_WHOLE, _screen.size.y)
		var dark := _colour(&"veil", SHADE * under)
		draw_rect(Rect2(_screen.position, whole), dark)
		_fall(self, Rect2(_screen.position + Vector2(whole.x, 0.0), Vector2(_screen.size.x * SHADE_FALL, whole.y)), dark, _colour(&"veil", 0.0))
	draw_set_transform(_origin, 0.0, Vector2.ONE * _zoom)
	var y := LIST.position.y
	var order := 0
	for group in GROUPS.size():
		for row in rows_of(group):
			# The rows arrive top first as the page opens.
			var arrived := clampf((_since(&"open") - UIMotion.ROW_STAGGER * order) / UIMotion.ROW_TIME, 0.0, 1.0)
			_draw_row(row, Rect2(LIST.position.x, y, LIST.size.x, ROW), 1.0 - pow(1.0 - arrived, 3.0))
			y += ROW
			order += 1
		y += GROUP_GAP
	if in_run and focused_row == QUIT_ROW:
		_words(Vector2(LIST.position.x, y - GROUP_GAP + BASE), tr(QUIT_LOSS), &"font", &"row_size", _colour(&"warn", _eased(&"move", MOVE_TIME)))
	draw_set_transform(Vector2.ZERO)


# Where the volumes' bars begin: clear of the longest of their names, lit.
func track_left() -> float:
	var left := TRACK_LEFT
	for row in SLIDERS:
		left = maxf(left, _width(tr(CAPTIONS[row]), &"title_font", &"lit_size") + TRACK_GAP)
	return left


func _draw_row(row: int, rect: Rect2, shown: float) -> void:
	var lit := row == focused_row
	var rested: bool = _hover is Array and (_hover as Array)[1][1] == row
	var ink := _colour(&"pale" if rested else &"dim", shown)
	if lit:
		var light := _colour(&"warn" if row == QUIT_ROW else &"gold", shown)
		ink = ink.lerp(light, _eased(&"move", MOVE_TIME))
	var face := &"title_font" if lit else &"font"
	var big := &"lit_size" if lit else &"row_size"
	var base := rect.position.y + BASE
	_zone(rect, [&"item", row])
	_words(Vector2(rect.position.x, base), tr(CAPTIONS[row]), face, big, ink)
	match kind(row):
		&"slider":
			_draw_volume(row, rect, ink, shown)
		&"cycle":
			_draw_choice(row, rect, ink)
		&"action":
			_zone(rect, [&"act", row])
	if lit:
		var line := rect.position.y + LINE
		var reach := rect.size.x * _eased(&"move", MOVE_TIME)
		HubUI.trail(self, Vector2(rect.position.x, line), Vector2(rect.position.x + reach, line), Color(ink, ink.a * 0.9))


# A volume: its bar, and its number with a small sign.
func _draw_volume(row: int, rect: Rect2, ink: Color, shown: float) -> void:
	var lit := row == focused_row
	var left := track_left()
	var track := Rect2(rect.position.x + left, rect.position.y + 24.0, TRACK_RIGHT - left, 2.0)
	var level := track.size.x * percent(row) / 100.0
	draw_rect(track, _colour(&"track", shown))
	draw_rect(Rect2(track.position, Vector2(level, 2.0)).grow_individual(0.0, 0.5 if lit else 0.0, 0.0, 0.5 if lit else 0.0), ink if lit else Color(ink, ink.a * 0.75))
	if lit:
		var knob := track.position + Vector2(level, 1.0)
		_glow(knob, 20.0, Color(ink, ink.a * 0.4))
		HubUI.lozenge(self, knob, 8.0 * _pop(), ink)
	var base := rect.position.y + BASE
	_words(Vector2(rect.position.x, base), "%d" % percent(row), &"title_font", &"lit_size" if lit else &"row_size", ink, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - SIGN_ROOM, _pop() if lit else 1.0)
	_words(Vector2(rect.position.x, base), "%", &"font", &"sign_size", Color(ink, ink.a * 0.8), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x)
	_tracks[row] = track
	_zone(Rect2(track.position.x - 12.0, rect.position.y, track.size.x + 24.0, ROW), [&"track", row])


# A choice: what is set, and when lit the marks that step it (none past an
# end it stops at).
func _draw_choice(row: int, rect: Rect2, ink: Color) -> void:
	var words := value_text(row)
	var base := rect.position.y + BASE
	if row != focused_row:
		_words(Vector2(rect.position.x, base), words, &"font", &"row_size", ink, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x)
		return
	_words(Vector2(rect.position.x, base), words, &"title_font", &"lit_size", ink, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - STEP_ROOM)
	var wide := _width(words, &"title_font", &"lit_size")
	var stops := row == LANGUAGE_ROW
	var back := rect.end.x - STEP_ROOM * 2.0 - wide
	if not stops or chosen(row) > 0:
		_words(Vector2(back, base), "‹", &"font", &"lit_size", ink)
		_zone(Rect2(back - 14.0, rect.position.y, 14.0 + STEP_ROOM + wide * 0.5, ROW), [&"step", row, -1])
	if not stops or chosen(row) < choices(row).size() - 1:
		_words(Vector2(rect.end.x - 14.0, base), "›", &"font", &"lit_size", ink)
		_zone(Rect2(rect.end.x - STEP_ROOM - wide * 0.5, rect.position.y, wide * 0.5 + STEP_ROOM + 14.0, ROW), [&"step", row, 1])


# The help: a view of its own (HelpView) that fills the screen, on a layer
# over the page and the fight's menu.
func _build_help() -> void:
	help_layer = CanvasLayer.new()
	help_layer.layer = HELP_LAYER
	add_child(help_layer)
	help_layer.hide()
	help_view = HelpView.new()
	help_view.theme = preload("res://ui/theme/dungeon_theme.tres")
	help_layer.add_child(help_view)
	help_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_view.close_requested.connect(func(): help_close_requested.emit())
	help_view.practice_requested.connect(func(): practice_requested.emit())
	help_view.allows_practice = not in_run
	help_close_hint = help_view.close_hint
	# A page hidden behind another takes its help with it.
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			help_layer.hide())


# Asks before ending the game; Esc or the cancel button keeps playing. The
# focus waits on the cancel button, so a second Enter never ends the game.
func ask_quit() -> void:
	quit_prompt.ask("", tr("ゲームを終了しますか？"), tr(QUIT_BODY_IN_RUN if in_run else QUIT_BODY), tr("ゲームを終了する"), tr("戻る"), true)
	quit_prompt.cancel_button.grab_focus()


func open_help(topic: int) -> void:
	help_shown = true
	help_view.allows_practice = not in_run
	help_layer.show()
	help_view.open(topic)


func close_help() -> void:
	help_shown = false
	help_layer.hide()
	focused_row = HELP_ROW
	grab_focus()


# Turns the open help to a topic.
func select_topic(index: int) -> void:
	help_view.choose(index)

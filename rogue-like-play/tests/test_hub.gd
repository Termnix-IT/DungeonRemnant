extends SceneTree

# The base between runs: the lobby's four entries and what each tells, the
# pages they open and the way back, buying a lasting upgrade (saved, read
# back after a restart, refused when the echo is short), the encyclopedia
# telling met foes from unmet ones, the help speaking of the real-time game,
# a save that cannot be read shown as an alert, setting out on a run, and
# the difficulty steps: offered on the departure once the ending opens them,
# carried into the run, and the next opened by a clear at the highest.

var failures := 0
var checks := 0
var folder := ""


func _initialize() -> void:
	call_deferred("run_tests")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func make_main(echo: int, save_path: String = "") -> Node:
	var main: Node = load("res://game/main.tscn").instantiate()
	main.show_prologue = false
	main.show_opening = false
	main.saving_enabled = not save_path.is_empty()
	if not save_path.is_empty():
		main.store.path = save_path
	root.add_child(main)
	if save_path.is_empty():
		main.meta.echo = echo
		main.get_node("Hub").refresh(main.meta)
	return main


func key(code: Key, pressed: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event


func run_tests() -> void:
	folder = "res://.godot/hub-test-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))

	# The lobby.
	var main := make_main(100)
	await process_frame
	var hub = main.get_node("Hub")
	var lobby: HubLobby = hub.home_page
	check(lobby.buttons.size() == 5 and HubLobby.ENTRIES.map(func(entry: Array): return entry[0]) == [&"departure", &"upgrade", &"status", &"codex", &"settings"], "The lobby offers departure, upgrades, status, encyclopedia and settings")
	check(hub.page == "home" and lobby.visible and hub.echo_label.text == "100", "The base opens on the lobby with the echo held")
	var music := GameMusic.find(main)
	check(music != null and music.track == &"hub" and not music.muffled, "The base plays its own music")
	check(lobby.route_value.text == "3層とボス" and lobby.best_value.text == "なし", "The departure tells the chapter's way and the deepest reached")
	check(lobby.upgrade_ready.text == "1 件" and lobby.codex_met.text == "0 / %d" % FoeCatalog.FOES.size(), "The entries tell what can be bought and what has been met")
	var mark_room := Rect2(Vector2.ZERO, lobby.buttons[1].size)
	check(lobby.upgrade_mark.visible and lobby.upgrade_mark.get_parent() == lobby.buttons[1] and mark_room.encloses(Rect2(lobby.upgrade_mark.position, lobby.upgrade_mark.size)) and lobby.selected != 1, "The upgrades' entry is marked while something can be bought, without being chosen")
	var echo_held: int = main.meta.echo
	main.meta.echo = 0
	hub.refresh(main.meta)
	check(not lobby.upgrade_mark.visible and lobby.upgrade_ready.text == "0 件", "The mark goes when the echo can buy nothing")
	# The bestiary's entry is marked while a foe newly met waits to be looked up.
	check(not lobby.codex_mark.visible and lobby.codex_new.text == "0 件" and lobby.codex_mark.get_parent() == lobby.buttons[3], "With nothing newly met, the bestiary's entry carries no mark")
	var newly: FoeData = load("res://data/foes/dashing_rat.tres")
	main.meta.met[newly.id] = true
	hub.refresh(main.meta)
	var codex_room := Rect2(Vector2.ZERO, lobby.buttons[3].size)
	check(lobby.codex_mark.visible and lobby.codex_new.text == "1 件" and codex_room.encloses(Rect2(lobby.codex_mark.position, lobby.codex_mark.size)) and lobby.selected != 3, "A foe newly met marks the bestiary's entry, without its being chosen, and is counted")
	hub.show_page("codex")
	hub.codex_page.go_to(FoeCatalog.FOES.find(newly))
	hub.show_page("home")
	check(not lobby.codex_mark.visible and lobby.codex_new.text == "0 件" and not main.meta.is_new(newly.id), "Its page opened, the mark is gone when the lobby comes back")
	main.meta.met.erase(newly.id)
	main.meta.noted.erase(newly.id)
	hub.refresh(main.meta)
	main.meta.echo = echo_held
	hub.refresh(main.meta)
	lobby.select(0)
	check(lobby.title_label.text == hub.chapter.display_name and lobby.decide_button.text == "出撃先を選ぶ", "The departure names the chapter it opens on")

	# Where to set out: the chosen chapter's painting over the screen, told at its foot.
	lobby.activated.emit(&"departure")
	await process_frame
	var sortie: HubSortie = hub.sortie_page
	check(hub.page == "sortie" and sortie.visible and main.active_run == null, "The departure opens where to set out, without setting out")
	check(sortie.chosen() == Chapters.ALL[0] and sortie.selected == 0 and sortie.has_focus() and sortie.told.name == "灰の回廊" and sortie.told.number == "第1章", "It opens on the first chapter, the page holding the focus")
	check(sortie.state_of(0) == "未踏" and sortie.told.state == "未踏" and range(1, Chapters.ALL.size()).all(func(index: int): return sortie.state_of(index) == "封印中"), "Each view tells how far its chapter has been taken")
	check(sortie.told.layers == 3 and sortie.told.reached == 0 and not sortie.told.cleared, "The way through it has a mark for each floor, none reached yet")
	var ruin_king: FoeData = load("res://data/foes/ruin_king.tres")
	var first_foes := Chapters.foes(Chapters.ALL[0])
	check(sortie.told.boss == ruin_king and first_foes.has(ruin_king) and not first_foes.has(load("res://data/foes/gale_wolf_king.tres")), "The chapter's own boss stands at the end of the way")
	await process_frame
	check(_seat_tip(sortie) == "", "A boss not met is a shape without a name")
	check(sortie.gear.size() == 2 and sortie.gear[0][1] == "剣", "What she carries is shown: the sword and the first skill")
	check(sortie.action_button.visible and not sortie.action_button.disabled and sortie.action_button.text == "出撃" and _keys(hub).has("出撃") and not hub.purse.visible, "An open chapter can be set out for, and the echo, which buys nothing here, is away")
	# The button is a crest for the pointer; the focus stays on the page,
	# where Enter sets out, and up and down move nothing.
	var crest := sortie.action_button as CrestButton
	check(crest != null and crest.focus_mode == Control.FOCUS_NONE and is_zero_approx(crest.stand), "The set-out button is a crest that leaves the focus on the page")
	root.push_input(key(KEY_DOWN))
	await process_frame
	check(sortie.has_focus() and sortie.selected == 0 and main.active_run == null, "Down neither leaves the page nor sets out")
	# The sealed chapter: chosen to read what opens it, not set out for.
	root.push_input(key(KEY_RIGHT))
	await process_frame
	check(sortie.chosen().id == &"gale_woods" and not sortie.told.open and sortie.told.state == "封印中" and sortie.has_focus(), "Right turns to the sealed chapter, shown sealed")
	check(not sortie.action_button.visible and sortie.told.opener == "第1章を踏破すると開く" and not _keys(hub).has("出撃"), "A sealed chapter says how it opens; the button and its key are gone")
	root.push_input(key(KEY_RIGHT))
	root.push_input(key(KEY_RIGHT))
	root.push_input(key(KEY_RIGHT))
	await process_frame
	check(sortie.selected == Chapters.ALL.size() - 1, "Right stops at the last chapter")
	sortie._press([&"chapter", 1])
	check(sortie.chosen().id == &"gale_woods", "The pointer turns to a chapter by its view")
	check(hub.chapter.id == &"ash_corridor", "Choosing a sealed chapter leaves the next departure where it was")
	root.push_input(key(KEY_ENTER))
	root.push_input(key(KEY_ENTER, false))
	await process_frame
	check(main.active_run == null, "Enter on a sealed chapter does not set out")
	# Its first clear opens the next chapter, which is then the one offered.
	main.meta.chapter_clears[&"ash_corridor"] = 1
	main.meta.chapter_best[&"ash_corridor"] = 4
	main.meta.met[ruin_king.id] = true
	hub.refresh(main.meta)
	check(hub.chapter.id == &"gale_woods" and sortie.chosen().id == &"gale_woods" and sortie.told.open, "A chapter that has just opened is the one offered next")
	check(sortie.action_button.visible and not sortie.action_button.disabled and sortie.state_of(0) == "踏破 1回", "Once the first chapter is cleared, the second opens")
	root.push_input(key(KEY_LEFT))
	await process_frame
	check(hub.chapter.id == &"ash_corridor" and _seat_tip(sortie) == ruin_king.display_name and sortie.told.cleared and sortie.told.reached == 4, "Choosing an open chapter makes it the next departure, its way gone to the end and a boss met named")
	# Tab (View) to change what she carries, and back again.
	root.push_input(key(KEY_TAB))
	await process_frame
	check(hub.page == "status", "Tab goes from the departure to the status")
	hub.go_back()
	check(hub.page == "sortie", "Back from there returns to the departure")
	hub.go_back()
	check(hub.page == "home" and lobby.title_label.text == Chapters.ALL[0].display_name, "Back from the departure returns to the lobby, which shows the chapter chosen")
	main.meta.chapter_clears.clear()
	main.meta.chapter_best.clear()
	main.meta.met.clear()
	hub.refresh(main.meta)
	check(lobby.best_value.text == "なし", "The lobby tells the chapter's record")
	var deep := MetaProgress.new()
	deep.chapter_best[&"ash_corridor"] = 2
	check(Chapters.record(deep, Chapters.ALL[0]) == "第2層まで", "A record names the deepest layer")
	deep.chapter_best[&"ash_corridor"] = Chapters.ALL[0].layers + 1
	check(Chapters.record(deep, Chapters.ALL[0]) == "ボスまで", "Past the last layer, the record is the boss")

	# The difficulty steps on the departure: no row until the ending opens them.
	var final: ChapterData = Chapters.ALL.back()
	hub.show_page("sortie")
	await process_frame
	check(sortie.told.steps == 0 and not _keys(hub).has("段階"), "Before the ending the departure offers no step")
	main.meta.chapter_clears[final.id] = 1
	hub.refresh(main.meta)
	check(sortie.told.steps == 1 and sortie.step == 0 and sortie.told.constraints.is_empty() and sortie.told.step_echo == "" and sortie.told.step_hint == "", "The ending opens the step row, at the game as it is")
	root.push_input(key(KEY_E))
	await process_frame
	check(hub.step == 1 and sortie.step == 1 and Array(sortie.told.constraints) == [DifficultySteps.ALL[0].summary] and sortie.told.step_echo == "残響 +10%", "E raises the step and tells what it lays on her and brings back")
	main.meta.chapter_steps[final.id] = 3
	hub.refresh(main.meta)
	sortie.choose_step(4)
	check(sortie.step == 4 and Array(sortie.told.constraints) == DifficultySteps.ALL.slice(0, 4).map(func(each: DifficultyStep) -> String: return each.summary), "A higher step lists all that is in play, not only what it adds")
	main.meta.chapter_steps.clear()
	hub.refresh(main.meta)
	root.push_input(key(KEY_E))
	await process_frame
	check(hub.step == 1 and sortie.step == 1 and sortie.told.step_hint == "段階1で%sを踏破すると、段階2が開く" % Chapters.short_name(final), "No step past the highest open; the row says how the next opens")
	root.push_input(key(KEY_Q))
	await process_frame
	check(hub.step == 0 and sortie.told.constraints.is_empty(), "Q lowers it")
	main.meta.chapter_clears.clear()
	hub.refresh(main.meta)
	check(sortie.told.steps == 0 and hub.step == 0, "Without the ending the row is gone again")
	hub.show_page("home")
	for pair: Array in [[&"upgrade", "upgrade"], [&"status", "status"], [&"codex", "codex"], [&"settings", "settings"]]:
		lobby.activated.emit(pair[0])
		check(hub.page == pair[1], "%s opens its page" % pair[0])
		hub.go_back()
		check(hub.page == "home", "Back returns to the lobby")

	# The bestiary: one foe at a time in its place. A foe met is painted and
	# named with what is known of it; one not met is a black shape.
	main.meta.met[&"dashing_rat"] = true
	hub.refresh(main.meta)
	hub.show_page("codex")
	var codex: HubCodex = hub.codex_page
	check(codex.has_focus() and codex.tally(0) == [1, 24] and codex.tally(1) == [0, 5] and codex.tally(2) == [0, 4] and not hub.purse.visible, "Each kind is tallied by those met, and the echo, which buys nothing here, is away")
	check(FoeCatalog.FOES.all(func(foe: FoeData) -> bool: return EnemySprites.codex_icon(foe.visual_id) != null and EnemySprites.codex_icon(foe.visual_id, false) != null), "Every foe has its face and its shape for the row at the foot")
	var rat: FoeData = load("res://data/foes/dashing_rat.tres")
	var rat_index := FoeCatalog.FOES.find(rat)
	codex.go_to(rat_index)
	check(codex.told.known and codex.told.name == "疾走ネズミ" and (codex.told.account as String).contains("飛びかかる") and not (codex.told.account as String).contains("\n"), "A met foe is named and told by how it behaves")
	check(codex.told.stats.size() == 3 and codex.told.stats[0] == ["hp", "HP", 14] and codex.told.stats[2][0] == "speed", "Its figures are its HP, the force of its blow and its pace")
	var portrait := codex.get_node_or_null(^"Figure/Portrait") as Sprite2D
	check(portrait != null and portrait.texture == EnemySprites.codex_portrait(rat.visual_id) and portrait.material == null, "The foe stands in its place as its painted portrait")
	check(_keys(hub).has("動き") and not _keys(hub).has("寄る"), "A foe met offers its ways to be seen; only a fight can be brought nearer")
	for foe in FoeCatalog.FOES:
		var home := FoeCatalog.home(foe)
		check(Chapters.foes(home).has(foe) or home.kin.has(foe), "%s stands in the place of a chapter it is met in" % foe.id)
	check(FoeCatalog.home(load("res://data/foes/gale_rat.tres")).id == &"gale_woods" and FoeCatalog.home(load("res://data/foes/blood_skeleton.tres")).id == &"amethyst_mausoleum", "It is the first such chapter, for a stronger kin its own")
	var king_met := codex.meta.met.has(ruin_king.id)
	codex.meta.met[ruin_king.id] = true
	codex.refresh(codex.meta)
	codex.go_to(FoeCatalog.FOES.find(ruin_king))
	check(codex.told.name == "遺跡王" and codex.told.epithet == "灰の回廊を統べる者" and codex.told.kind == "ボス", "A boss met carries its epithet and its kind")
	if not king_met:
		codex.meta.met.erase(ruin_king.id)
	codex.refresh(codex.meta)
	codex.go_to(0)
	check(not codex.told.known and codex.told.name.is_empty() and codex.told.stats.is_empty() and codex.told.epithet.is_empty() and codex.told.account.is_empty(), "An unmet foe's name, figures, epithet and account stay hidden")
	check(portrait.material is ShaderMaterial and ((portrait.material as ShaderMaterial).shader as Shader).resource_path.ends_with("flat_shape.gdshader") and is_equal_approx(HubCodex.SHADOW.get_luminance(), 0.0), "An unmet foe stands there as a flat shape, none of its painting showing, and so does its face")
	check(not _keys(hub).has("動き"), "Nor is it offered to be seen another way")
	codex.go_to(FoeCatalog.FOES.find(ruin_king))
	check(not codex.told.known and codex.told.epithet.is_empty() and codex.told.kind == "ボス", "An unmet boss gives away its kind and nothing else")
	codex.go_to(0)
	# Its keys: left and right go from foe to foe, up and down along the ways
	# to see one, Q/E from kind to kind.
	root.push_input(key(KEY_RIGHT))
	await process_frame
	check(codex.place == 1 and codex.told.name == "疾走ネズミ", "Right goes to the next foe")
	root.push_input(key(KEY_DOWN))
	await process_frame
	check(codex.motion == 1 and codex.watching() and codex.stage.visible and not portrait.is_visible_in_tree() and _keys(hub).has("寄る"), "Down turns from its painting to the foe alive, in the same place")
	root.push_input(key(KEY_Z))
	await process_frame
	check(codex.close and _keys(hub).has("引く"), "Z brings the fight nearer, and offers the way back")
	root.push_input(key(KEY_UP))
	await process_frame
	check(codex.motion == 0 and portrait.is_visible_in_tree() and not codex.stage.playing(), "Up goes back to its painting, and the fight stops")
	root.push_input(key(KEY_LEFT))
	await process_frame
	check(codex.place == 0, "Left goes back")
	root.push_input(key(KEY_E))
	await process_frame
	check(FoeCatalog.kind_of(FoeCatalog.FOES[codex.place]) == 1 and FoeCatalog.kind_of(FoeCatalog.FOES[codex.place - 1]) == 0, "E goes to the first of the next kind")
	root.push_input(key(KEY_Q))
	await process_frame
	check(codex.place == 0, "Q goes back to the first of the one before")
	codex._press([&"kind", 2])
	check(FoeCatalog.kind_of(FoeCatalog.FOES[codex.place]) == 2, "The pointer goes to a kind by its name")
	codex._press([&"face", rat_index])
	codex._press([&"motion", 2])
	check(codex.place == rat_index and codex.motion == 2, "to a foe by its face, and to a way to see it by its name")
	hub.show_page("home")

	# The settings: every row in one list, in three groups.
	hub.show_page("settings")
	var settings_page: HubSettings = hub.settings_page
	check(settings_page.has_focus() and settings_page.focused_row == 0 and settings_page.shown_rows() == [0, 1, 2, 3, 4, 5, 9, 6, 10, 7, 8], "The settings open on the first of all eleven rows, the screen's own after the sounds")
	check(HubSettings.GROUPS.size() == 3 and settings_page.value_text(0) == "100%" and settings_page.value_text(4) == "標準" and settings_page.value_text(7) == "開く", "The rows stand in three groups, each telling its value")
	root.push_input(key(KEY_DOWN))
	root.push_input(key(KEY_DOWN))
	await process_frame
	check(settings_page.focused_row == 2, "Down goes through the list")
	var effects_before: float = hub.settings.effects_volume
	root.push_input(key(KEY_LEFT))
	await process_frame
	check(is_equal_approx(hub.settings.effects_volume, effects_before - 0.05) and settings_page.value_text(2) == "95%", "Left turns a volume down a step, at once")
	root.push_input(key(KEY_RIGHT))
	await process_frame
	check(is_equal_approx(hub.settings.effects_volume, effects_before) and not settings_page.change(1), "Right turns it up again, no higher than all of it")
	root.push_input(key(KEY_E))
	await process_frame
	check(settings_page.focused_row == HubSettings.SHAKE_ROW, "E jumps to the next group's first row")
	root.push_input(key(KEY_ENTER))
	root.push_input(key(KEY_ENTER, false))
	await process_frame
	check(hub.settings.shake_level == 1 and settings_page.value_text(4) == "弱め", "Enter on a choice takes its next")
	settings_page.put(HubSettings.SHAKE_ROW, 0)
	root.push_input(key(KEY_E))
	await process_frame
	check(settings_page.focused_row == HubSettings.HELP_ROW and hub.key_guide._hints.size() == 2, "The last group is the help and the end of the game, whose one key is told")
	root.push_input(key(KEY_E))
	await process_frame
	check(settings_page.focused_row == 0, "E from the last group comes round to the first")
	# The pointer: resting on a row chooses it, a click on a volume's bar
	# sets it there, and a mark beside a choice steps it.
	settings_page._rest_row = HubSettings.QUIT_ROW
	settings_page._rest_since = settings_page._clock
	await create_timer(HubLobby.HOVER_INTENT + 0.1).timeout
	check(settings_page.focused_row == HubSettings.QUIT_ROW, "Pointing at a settings row chooses it")
	settings_page._rest_row = -1
	settings_page._tracks[1] = Rect2(276.0, 0.0, 300.0, 4.0)
	settings_page._press([&"track", 1], settings_page._origin + Vector2(276.0 + 150.0, 0.0) * settings_page._zoom)
	check(settings_page.focused_row == 1 and settings_page.percent(1) == 50, "A click on a volume's bar sets it there")
	settings_page._dragging = -1
	settings_page.put(1, 80)
	settings_page._press([&"step", HubSettings.CONTROLS_ROW, 1])
	check(settings_page.focused_row == HubSettings.CONTROLS_ROW and not hub.settings.show_controls, "A mark beside a choice steps it")
	settings_page.put(HubSettings.CONTROLS_ROW, 0)
	# From the lobby, Esc asks whether to leave the game; on a page it only goes back.
	var left := [0]
	var quit_before: Callable = settings_page.quit_action
	settings_page.quit_action = func(): left[0] += 1
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	hub._unhandled_input(cancel)
	await process_frame
	check(hub.page == "home" and not hub.quit_prompt.visible, "Esc on a page goes back to the lobby and asks nothing")
	var lobby_hints: Array = hub.key_guide.get_children().filter(func(hint: Node) -> bool: return hint is Button and (hint as Button).visible).map(func(hint: Button) -> String: return hint.text)
	var upper_hints: Array = hub.lobby_guide.get_children().filter(func(hint: Node) -> bool: return hint is Button).map(func(hint: Button) -> String: return hint.text)
	check(lobby_hints == ["決定", "終了"] and hub.lobby_guide.visible and upper_hints == ["選ぶ"], "The lobby's keys name the way out of the game, in two rows")
	var upper_row: Rect2 = hub.lobby_guide.get_global_rect()
	var lower_row: Rect2 = hub.key_guide.get_global_rect()
	var rail := HubLobby.PILLAR_WIDTH - 20.0
	check(upper_row.end.x < rail and lower_row.end.x < rail and upper_row.position.x >= hub.EDGE_X - 1.0 and is_equal_approx(upper_row.position.x, lower_row.position.x) and upper_row.get_center().y < lower_row.position.y + 8.0, "Both rows end on the lobby's pier, one over the other")
	hub._unhandled_input(cancel)
	await process_frame
	check(hub.quit_prompt.visible and hub.quit_prompt.cancel_button.has_focus() and hub.quit_prompt.cancel_button.text == "続ける" and left[0] == 0, "Esc on the lobby asks before leaving, its way back focused")
	check(hub.quit_prompt.cancel_button.stand == 1.0 and hub.quit_prompt.accept_button.stand == 0.0 and hub.quit_prompt.accept_button.theme_type_variation == &"PromptAnswer" and not hub.quit_prompt.stakes.visible and not hub.quit_prompt.hint_label.visible, "Only the waiting answer is lit; nothing is at stake, so nothing is red or shown as lost")
	await create_timer(ChoicePrompt.OPEN_TIME + 0.05).timeout
	check(is_zero_approx(hub.home_page.menu.modulate.a) and is_zero_approx(hub.home_page.panel.modulate.a) and is_zero_approx(hub._frame.modulate.a) and hub.home_page.hero.is_visible_in_tree(), "What is written over the hall goes while it is asked; she and the hall stay")
	# The pointer moving over the way out chooses it, so only one answer is lit.
	var resting := InputEventMouseMotion.new()
	resting.relative = Vector2.ZERO
	hub.quit_prompt.accept_button.gui_input.emit(resting)
	check(hub.quit_prompt.cancel_button.has_focus(), "A pointer only resting on an answer chooses nothing")
	var onto_answer := InputEventMouseMotion.new()
	onto_answer.relative = Vector2(3, 0)
	hub.quit_prompt.accept_button.gui_input.emit(onto_answer)
	check(hub.quit_prompt.accept_button.has_focus() and left[0] == 0, "Moving the pointer onto an answer chooses it without answering")
	hub.quit_prompt.canceled.emit()
	check(not hub.quit_prompt.visible and hub.home_page.buttons[hub.home_page.selected].has_focus() and left[0] == 0, "The way back returns to the lobby's menu, and nothing is left")
	# Answered, the band fades out a moment longer, taking no input meanwhile.
	check(hub.quit_prompt._view.visible and hub.quit_prompt.accept_button.focus_mode == Control.FOCUS_NONE and hub.quit_prompt.shade.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The answered question fades out without taking focus or clicks")
	await create_timer(ChoicePrompt.CLOSE_TIME + 0.1).timeout
	check(not hub.quit_prompt._view.visible and is_equal_approx(hub.home_page.menu.modulate.a, 1.0) and is_equal_approx(hub.home_page.panel.modulate.a, 1.0) and is_equal_approx(hub._frame.modulate.a, 1.0), "Then it is gone, and the lobby's words are back")
	hub.ask_quit()
	hub.quit_prompt.confirmed.emit()
	check(left[0] == 1 and not hub.quit_prompt.visible, "The way out leaves the game")
	settings_page.quit_action = quit_before
	hub.show_page("settings")
	await process_frame
	hub.ask_quit()
	check(not hub.quit_prompt.visible and not hub.lobby_guide.visible, "It is the lobby's question only, and the lobby's upper row of keys shows there alone")
	# Quitting's way back says so, beside the way out.
	settings_page.choose(HubSettings.QUIT_ROW)
	settings_page.accept()
	check(settings_page.quit_prompt.visible and settings_page.quit_prompt.cancel_button.text == "続ける" and not settings_page.quit_prompt.stakes.visible and settings_page.quit_prompt.cancel_button.has_focus(), "Quitting asks first, its way back named and waiting")
	settings_page.modulate.a = 0.3
	settings_page.quit_prompt.canceled.emit()
	await create_timer(ChoicePrompt.CLOSE_TIME + 0.1).timeout
	check(is_equal_approx(settings_page.modulate.a, 1.0), "The page comes back whole, even when it was asked while still coming up")
	check(not settings_page.quit_prompt.visible and settings_page.has_focus() and settings_page.focused_row == HubSettings.QUIT_ROW, "The way back returns to the row it was asked from")
	# The help opens as a view of its own over the page and closes back to it.
	settings_page.open_help(&"skill")
	await process_frame
	var help: HelpView = settings_page.help_view
	check(settings_page.help_layer.visible and settings_page.is_visible_in_tree() and help.has_focus() and help.topic == &"skill", "The help opens over the page, at its topic, with the focus")
	# Up and down go through the list, stopping at its ends.
	root.push_input(key(KEY_DOWN))
	await process_frame
	check(help.topic == &"special", "Down goes to the next topic")
	for press in 8:
		root.push_input(key(KEY_UP))
	root.push_input(key(KEY_LEFT))
	await process_frame
	check(help.topic == HelpView.FIRST and help.has_focus() and settings_page.focused_row == HubSettings.QUIT_ROW, "Up stops at the first topic, and moves nothing on the page under the help")
	# The rows tell the keys of the device in use.
	check(help.keys_of(HelpView.index_of(&"skill")) == "Q  E", "On a keyboard a row tells its keys")
	var stick := InputEventJoypadButton.new()
	stick.button_index = JOY_BUTTON_DPAD_DOWN
	stick.pressed = true
	root.push_input(stick)
	await process_frame
	check(help.keys_of(HelpView.index_of(&"skill")) == "Y  B", "On a gamepad, its buttons")
	root.push_input(key(KEY_UP))
	await process_frame
	# As in the lobby, resting the pointer on a topic chooses it.
	help._rest = HelpView.index_of(&"curse")
	help._rest_since = help._clock
	await create_timer(HubLobby.HOVER_INTENT + 0.1).timeout
	check(help.topic == &"curse", "Pointing at a help topic chooses it")
	help._rest = -1
	check(range(HelpView.TOPICS.size()).all(func(index: int) -> bool: return help.row_at(help._origin + HelpView.row_rect(index).get_center() * help._zoom) == index), "Every row answers where it is drawn")
	# Its close can be clicked, among the keys at its foot.
	check(settings_page.help_close_hint.mouse_filter != Control.MOUSE_FILTER_IGNORE, "The help's close hint takes a click")
	settings_page.help_close_hint.pressed.emit()
	await process_frame
	check(not settings_page.help_layer.visible and settings_page.has_focus() and settings_page.focused_row == HubSettings.HELP_ROW and hub.title_label.text == "設定", "Clicking the close returns to the settings")
	settings_page.open_help()
	await process_frame
	hub._unhandled_input(cancel)
	await process_frame
	check(not settings_page.help_shown and hub.page == "settings", "Esc closes the help and stays on the settings")
	hub.show_page("home")

	# The help tells the rules as they are: what it counts comes from the
	# game's data, and what it says in words is checked against it.
	var told := {}
	for topic: Array in HelpView.TOPICS:
		told[topic[0]] = topic[5]
	check(told.size() == 13, "The help has its thirteen topics, each once")
	var lasts := {}
	for weapon: Moveset in MetaProgress.WEAPONS:
		lasts[weapon.id] = weapon.combo.size()
	check(lasts == {&"sword": 3, &"spear": 3, &"hammer": 2} and (told[&"strike"] as String).contains("剣と槍が3段目、大槌が2段目"), "It tells each weapon's last blow (%s)" % lasts)
	check(HelpView.numbers_of(&"dash")[0][0] == "0.6" and HelpView.numbers_of(&"shock").map(func(number: Array) -> String: return number[0]) == ["−30", "4"] and HelpView.numbers_of(&"burn").map(func(number: Array) -> String: return number[0]) == ["30", "3"] and HelpView.numbers_of(&"curse")[0][0] == "+50" and HelpView.numbers_of(&"steps")[0][0] == "+10", "Its numbers are the game's own")
	check(DifficultySteps.ALL.all(func(step: DifficultyStep) -> bool: return is_equal_approx(step.echo, DifficultySteps.ALL[0].echo)) and is_equal_approx(Status.BURN_TICK, 0.5), "Every step adds the same echo, and a burn hurts twice a second, as it says")
	for pair: Array in [[&"shock", ["連鎖雷", "放電"]], [&"burn", ["燃え移り"]]]:
		var follow: Array = RunState.BOONS.filter(func(boon: BoonData) -> bool: return boon.effects.any(func(effect: BoonEffect) -> bool: return effect.get(&"needs_status") == pair[0])).map(func(boon: BoonData) -> String: return boon.display_name)
		check(pair[1].all(func(words: String) -> bool: return follow.has(words) and (told[pair[0]] as String).contains(words)), "It names the boons a status opens (%s)" % [follow])
	main.free()
	await process_frame

	# Buying an upgrade is saved and read back after a restart.
	var path := folder + "/progress.json"
	var seed := MetaProgress.new()
	seed.echo = 200
	var writer := MetaStore.new()
	writer.path = path
	writer.save_progress(seed)
	main = make_main(0, path)
	await process_frame
	hub = main.get_node("Hub")
	check(main.meta.echo == 200 and hub.echo_label.text == "200", "The saved echo is read at the start")
	hub.show_page("upgrade")
	var page: MetaUpgradePage = hub.upgrade_page
	check(hub.title_label.text == "強化", "The page is titled as the lobby's menu names it")
	check(page.selected == MetaProgress.ROOT and page.has_focus(), "The tree opens on its lantern, the focus on the tree")
	var tree := page.tree
	check(_stands_apart(tree) and tree.places.size() == MetaProgress.UPGRADES.size(), "Every upgrade has a place of its own on the tree, further from the lantern than the one before it, no line crossing another")
	check(_all_reached(tree) and _leads_back(tree), "The arrows alone reach every upgrade from the lantern, and one press goes back to the one before")
	# Upgrades still to come: twice as many and a branch no one has named yet
	# find places by themselves.
	var more := UpgradeTree.new()
	var many: Array[MetaUpgrade] = MetaProgress.UPGRADES.duplicate()
	for index in 40:
		var added := MetaUpgrade.new()
		added.id = StringName("later_%d" % index)
		added.branch = [&"skill", &"weapon", &"special", &"body", &"later"][index % 5]
		added.parent = StringName("later_%d" % (index - 5)) if index >= 10 and index % 3 != 0 else [&"learn_thunder_flash", &"learn_spear", &"learn_sky_rend", &"firm_guard", MetaProgress.ROOT][index % 5]
		added.costs = [100]
		many.append(added)
	more.upgrades = many
	check(more.places.size() == many.size() and _stands_apart(more), "A tree of %d upgrades lays itself out, none standing on another and no line crossing another" % many.size())
	check(_all_reached(more), "The arrows reach every one of them too, and lead back to the lantern")
	check(UpgradeLayout.branches(many) == ([&"body", &"skill", &"weapon", &"growth", &"special", &"later"] as Array[StringName]), "A new branch comes after those named")
	check(UpgradeLayout.sides(many)[&"later"] == Vector2.DOWN and _all_named(more), "It takes a side with room, and every name finds a clear place")
	check(_all_named(tree), "Every branch is named beside its first upgrade, clear of all else")
	more.free()
	check(tree.state_of(MetaProgress.ROOT) == MetaUpgradePage.State.BUY and tree.state_of(&"sturdy_body") == MetaUpgradePage.State.LOCKED, "An upgrade tells whether the echo can buy it or it waits on another")
	page.buy_button.pressed.emit()
	check(main.meta.rank(MetaProgress.ROOT) == 1 and main.meta.echo == 150 and hub.echo_label.text == "150", "Pressing the panel's button buys the chosen upgrade")
	check(not page.buy_button.visible and page.standing_row(MetaProgress.find(page.selected))[0][0] == "習得済み" and hub.feedback.text.is_empty(), "The tree itself shows the purchase: no button is left, and no note says it again")
	check(page.told.state == MetaUpgradePage.State.FULL and page.told.price < 0, "An upgrade with all its ranks held has no price")
	check(tree.moment(MetaProgress.ROOT) < 1.0 and tree.moment(&"sturdy_body") == 1.0, "The upgrade bought has its moment, and only it")
	# Moving the cursor: to the body's branch.
	page.choose(&"sturdy_body")
	await process_frame
	check(page.selected == &"sturdy_body" and page.told.name == "鍛えた体" and page.told.part == "身体", "The panel tells the upgrade chosen")
	check(page.buy_button.medal != null and page.buy_button.visible and page.buy_button.text == "習得" and page.buy_button.aside == "残響 80" and page.action() == "習得", "The one action is the painted crest button with the price, and Enter is named as it is")
	check(page.told.figure == {lead = "最大HP", before = "100", after = "115", unit = ""} and page.told.note == "" and page.told.ranks == 3, "The panel tells what the first rank changes in one line, without the description saying it again")
	check(tree.tally(&"body") == [0, 17], "A branch counts the ranks held in it")
	root.push_input(key(KEY_ENTER))
	root.push_input(key(KEY_ENTER, false))
	await process_frame
	check(main.meta.rank(&"sturdy_body") == 1 and main.meta.echo == 70 and page.told.figure.before == "115" and page.told.figure.after == "130", "Enter on the tree buys the upgrade, and the figure tells the next rank")
	check(tree.tally(&"body") == [1, 17] and page.told.rank == 1, "The rank bought is counted")
	root.push_input(key(KEY_UP))
	await process_frame
	check(page.selected == &"firm_guard", "Up goes to the upper of the two that grow from it")
	root.push_input(key(KEY_DOWN))
	await process_frame
	check(page.selected == &"double_dash" and not page.buy_button.visible and page.action().is_empty(), "Down goes to the lower one, which the echo cannot buy")
	check(page.told.state == MetaUpgradePage.State.SHORT and page.told.missing == 230 and page.standing_row(MetaProgress.find(page.selected))[1][0] == "230", "The panel says how much echo is missing")
	root.push_input(key(KEY_ENTER))
	root.push_input(key(KEY_ENTER, false))
	await process_frame
	check(main.meta.rank(&"double_dash") == 0 and main.meta.echo == 70, "One the echo cannot pay for is refused")
	root.push_input(key(KEY_LEFT))
	await process_frame
	check(page.selected != &"double_dash" and MetaProgress.find(page.selected).parent == &"double_dash", "Left goes on outward to an upgrade that grows from it")
	check(page.told.state == MetaUpgradePage.State.LOCKED and page.told.wanted == &"double_dash" and page.told.waits == "先に「二段ダッシュ」を習得" and not page.buy_button.visible, "One that waits on another says which")
	page.choose(&"triple_dash")
	check(page.told.wanted == &"double_dash", "One further out names the first upgrade missing on the way, not the one next to it")
	page.choose(&"learn_echo_burst")
	check(page.told.name == "残響解放" and page.told.part == "必殺技" and page.told.note == MetaProgress.find_special(&"echo_burst").description, "An upgrade that teaches is called by what it teaches, and says what that does")
	await create_timer(MetaUpgradePage.WATCH_WAIT + 0.1).timeout
	check(page.stage.visible and page.stage.playing(), "What it teaches is shown in use, before it is bought")
	root.push_input(key(KEY_C))
	await process_frame
	check(page.selected == MetaProgress.ROOT and not page.stage.playing(), "C brings the lantern back, and nothing is shown in use there")
	# Q/E go through the branches round the lantern.
	root.push_input(key(KEY_E))
	await process_frame
	check(page.selected == &"sturdy_body", "E goes to the first branch's first upgrade")
	root.push_input(key(KEY_E))
	await process_frame
	check(page.selected == &"learn_thunder_flash", "E again goes to the next branch")
	root.push_input(key(KEY_Q))
	root.push_input(key(KEY_Q))
	await process_frame
	check(page.selected == &"learn_echo_burst", "Q goes back round, past the first to the last")
	# The view goes with the cursor: the chosen upgrade is always in the window,
	# clear of its dark edges.
	var kept := true
	for upgrade in MetaProgress.UPGRADES:
		page.choose(upgrade.id)
		tree.follow(true)
		kept = kept and Rect2(Vector2.ZERO, tree.size).grow_individual(-60.0, -100.0, -70.0, -100.0).has_point(tree.on_window(tree.places[upgrade.id]))
	check(kept, "The view keeps the chosen upgrade in sight")
	page.choose(MetaProgress.ROOT)
	tree.follow(true)
	kept = true
	for upgrade in MetaProgress.UPGRADES:
		kept = kept and Rect2(Vector2.ZERO, tree.size).has_point(tree.on_window(tree.places[upgrade.id]))
	check(kept, "As they are now, all of them are in sight from the lantern")
	# The pointer chooses an upgrade or a branch and never buys by them;
	# drawing the tree and the wheel look round, choosing nothing.
	var echo_before: int = main.meta.echo
	page.choose(&"parting_blessing")
	tree.follow(true)
	var beside := tree.position + tree.on_window(tree.places[&"rising_heal"])
	_click_at(page, beside, beside)
	check(page.selected == &"rising_heal" and main.meta.echo == echo_before, "A click on an upgrade chooses it and buys nothing")
	await process_frame
	var named := tree.position + tree.on_window((tree.names[&"weapon"] as Rect2).get_center())
	_click_at(page, named, named)
	check(page.selected == &"learn_spear", "A click on a branch's name goes to its first upgrade")
	tree.follow(true)
	var stood := tree._aim
	_click_at(page, tree.position + tree.size * 0.5, tree.position + tree.size * 0.5 + Vector2(150.0, 0.0))
	check(page.selected == &"learn_spear" and tree._aim.x < stood.x - 50.0, "Drawing the tree aside looks round and chooses nothing")
	stood = tree._aim
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	page._gui_input(wheel)
	check(page.selected == &"learn_spear" and tree._aim.y > stood.y, "So does the wheel")
	for turn in 60:
		page._gui_input(wheel)
	check(tree._bounds.grow(1.0).has_point(tree._aim), "The view never leaves the tree")
	stood = tree._aim
	Input.action_press(&"aim_left")
	for frame in 3:
		await process_frame
	Input.action_release(&"aim_left")
	check(page.selected == &"learn_spear" and tree._aim.x < stood.x, "The right stick looks round too")
	page.return_to_root()
	check(page.selected == MetaProgress.ROOT and tree._aim == Vector2.ZERO, "The lantern is chosen again, in the middle of the window")
	# Opened again with the echo for one, the tree starts on an upgrade it can
	# buy, not on the lantern already held.
	main.meta.echo = 400
	hub.refresh(main.meta)
	page.focus_first()
	check(tree.state_of(page.selected) == MetaUpgradePage.State.BUY and page.selected != MetaProgress.ROOT, "The tree opens on an upgrade the echo can buy")
	main.meta.echo = echo_before
	hub.refresh(main.meta)
	# The status page: Tab from the upgrades opens it at the first skill's
	# slot; the thing under the cursor shown in use, her figures and back, a
	# skill moved to the other slot (saved), a weapon taken up, the special's
	# slot with nothing learned and then with a move.
	root.push_input(key(KEY_TAB))
	await process_frame
	var status: HubStatus = hub.status_page
	check(hub.page == "status" and status.has_focus() and status.slot == 1 and not status.details_open and not hub.purse.visible, "Tab goes to the status page, at the first skill's slot, with no purse where nothing is bought")
	check(status.entry_ids() == [&"slam", &"thunder_flash", &"swallow_cut", &"blaze_ring", &"wisp_shot", &"thunder_circle"], "The list is all the slot can hold")
	check(status.entries[status.row].id == &"slam" and status.entries[status.row].state == HubStatus.State.HERE and status.told.name == "叩きつけ", "The cursor opens on what the slot holds, and its words are told")
	check(status.entries[1].state == HubStatus.State.UNKNOWN and status.entries[1].name.is_empty(), "A skill not learned is a shadow without a name")
	check(status.told.figures == [["再使用", "6秒"], ["威力", "200%"], ["範囲", "半径2.9マス"]], "A skill's three figures are told")
	check(not status.told.can and status.told.action == HubStatus.HELD, "What the slot already holds offers no action")
	await create_timer(HubStatus.WATCH_WAIT + 0.1).timeout
	check(status.stage.visible and status.stage.playing() and status.stage.area.hero.motor.skill_attacks[0] == MetaProgress.find_skill(&"slam").attack, "The skill under the cursor is shown in use")
	status.move_cursor(1)
	await process_frame
	check(status.told.unknown and not status.stage.visible and not status.stage.playing() and status.told.description.contains("スキルの枝"), "One not learned is not shown in use: only where it is learned is told")
	status.move_cursor(0)
	root.push_input(key(KEY_C))
	await process_frame
	var hp_row: Array = status.stat_rows()[0]
	check(status.details_open and status.stat == 0 and status.stat_rows().size() == 14 and not status.stage.visible, "C opens all her figures over the page")
	check(hp_row[1] == "115" and hp_row[2].contains("鍛えた体 +15") and hp_row[3] and not status.stat_rows()[2][3], "Her health is marked as raised, and how it is made up is told")
	root.push_input(key(KEY_DOWN))
	root.push_input(key(KEY_E))
	await process_frame
	check(status.stat == 8, "Among her figures the cursor goes down a column and across to the other")
	root.push_input(key(KEY_ESCAPE))
	await process_frame
	check(hub.page == "status" and not status.details_open and status.slot == 1 and status.has_focus(), "Back from her figures returns to the slot left")
	root.push_input(key(KEY_ENTER))
	root.push_input(key(KEY_ENTER, false))
	await process_frame
	check(main.meta.loadout == [&"slam", &""], "Enter on what the slot already holds changes nothing")
	root.push_input(key(KEY_E))
	await process_frame
	check(status.slot == 2 and status.entries[status.row].id == &"slam" and status.entries[0].state == HubStatus.State.ELSEWHERE and status.entries[0].other == 1, "E turns to the second skill's slot, where the skill is marked as set in the first")
	check(status.told.can and status.told.swaps and status.told.action == "移す", "A skill set in the other slot offers to move to the empty one")
	var shown_keys: Array = hub.key_guide.get_children().filter(func(hint: Node) -> bool: return hint is Button and not hint.is_queued_for_deletion()).map(func(hint: Button) -> String: return hint.text)
	check(shown_keys.any(func(text: String) -> bool: return text.contains("移す")) and not shown_keys.any(func(text: String) -> bool: return text.contains("枠を空ける")), "The keys name the action itself, and only those that do something: %s" % [shown_keys])
	check(not status.can_clear_slot(), "An empty slot has nothing to take out")
	root.push_input(key(KEY_X))
	await process_frame
	check(main.meta.loadout == [&"slam", &""], "X on an empty slot changes nothing")
	root.push_input(key(KEY_ENTER))
	root.push_input(key(KEY_ENTER, false))
	await process_frame
	check(main.meta.loadout == [&"", &"slam"] and status._sealed == [2, 1], "Enter moves the skill to this slot, and both slots flare")
	check(status.entries[status.row].id == &"slam" and status.entries[status.row].state == HubStatus.State.HERE and not status.told.can and status.can_clear_slot(), "What the slot now holds is marked as held, the cursor on it")
	root.push_input(key(KEY_X))
	await process_frame
	check(main.meta.loadout == [&"", &""] and status.told.can and status.told.action == "装備する", "X empties the slot, and what was in it can be set again")
	root.push_input(key(KEY_ENTER))
	root.push_input(key(KEY_ENTER, false))
	await process_frame
	check(main.meta.loadout == [&"", &"slam"], "Enter sets it back")
	# The attack's slot: the sword held, the others shadows until learned;
	# learned, one is taken up there.
	root.push_input(key(KEY_Q))
	root.push_input(key(KEY_Q))
	await process_frame
	check(status.slot == 0 and status.entry_ids() == [&"sword", &"spear", &"hammer"] and status.entries[1].state == HubStatus.State.UNKNOWN and status.entries[0].state == HubStatus.State.HERE and not status.can_clear_slot(), "Q turns back to the attack's slot: the sword held, the other weapons shadows, never to be emptied")
	main.meta.ranks["learn_spear"] = 1
	hub.refresh(main.meta, "")
	root.push_input(key(KEY_DOWN))
	await process_frame
	check(status.told.name == "槍" and status.told.action == "持ち替える" and status.told.figures[0] == ["連撃", "3段"], "The spear is told, and offered in the sword's place")
	check(status.figure_columns()[1].slice(0, 3) == ["締めの一撃", "130%", "160"] and status.figure_columns()[0][2].is_empty(), "A figure that would change stands after the one held now; one that would not stands alone")
	root.push_input(key(KEY_ENTER))
	root.push_input(key(KEY_ENTER, false))
	await process_frame
	check(main.meta.weapon == &"spear" and status.entries[status.row].id == &"spear" and hub.feedback.text.is_empty(), "Enter on it takes the spear up; the slot tells it, not a note")
	# The pointer: a slot is chosen by a click, and a second click on the chosen row sets it.
	status._press([&"slot", HubStatus.SPECIAL_SLOT])
	await process_frame
	check(status.slot == 3 and status.entry_ids() == [&"echo_burst", &"sky_rend", &"crimson_lotus"] and status.entries.all(func(entry: Dictionary): return entry.state == HubStatus.State.UNKNOWN) and not status.told.can, "With no special move learned, its slot lists shadows, none to be set")
	main.meta.ranks["learn_echo_burst"] = 1
	hub.refresh(main.meta, "")
	check(status.slot == 3 and status.entries[0].state == HubStatus.State.FREE and status.entries[1].state == HubStatus.State.UNKNOWN, "Once a special move is learned, its slot offers it")
	status.move_cursor(1)
	status._press([&"row", 0])
	await process_frame
	check(status.told.name == "残響解放" and status.told.action == "装備する" and main.meta.special.is_empty(), "A click chooses the special move, and the page offers to set it")
	status._press([&"row", 0])
	await process_frame
	check(main.meta.special == &"echo_burst" and status.entries[0].state == HubStatus.State.HERE, "A second click on it sets the special move")
	root.push_input(key(KEY_TAB))
	await process_frame
	check(hub.page == "upgrade", "Tab goes back to the upgrades")
	main.free()
	await process_frame
	var reader := MetaStore.new()
	reader.path = path
	var read_back := reader.load_progress()
	check(read_back.rank(&"sturdy_body") == 1 and read_back.rank(MetaProgress.ROOT) == 1 and read_back.echo == 70, "The purchases are still there after a restart")
	check(read_back.loadout == [&"", &"slam"] and read_back.special == &"echo_burst" and read_back.weapon == &"spear", "So are the skill, special and attack slots")

	# An unreadable save: an alert, and saving stopped.
	var broken := folder + "/broken.json"
	var file := FileAccess.open(broken, FileAccess.WRITE)
	file.store_string("not json")
	file.close()
	main = make_main(0, broken)
	await process_frame
	hub = main.get_node("Hub")
	check(hub.save_label.visible and hub.save_label.text.contains("保存を停止"), "A save that cannot be read is told on the base")
	main.free()
	await process_frame

	# Setting out.
	main = make_main(50)
	main.run_seed = 4
	await process_frame
	hub = main.get_node("Hub")
	hub.home_page.activated.emit(&"departure")
	await process_frame
	var held := key(KEY_ENTER)
	held.echo = true
	root.push_input(held)
	await process_frame
	check(hub.page == "sortie" and main.active_run == null, "A held Enter's repeats do not set out from the page it opened")
	root.push_input(key(KEY_ENTER))
	root.push_input(key(KEY_ENTER, false))
	await process_frame
	var run: RunDirector = main.active_run
	check(run != null and not hub.visible and run.returns_to_base and run.meta == main.meta and run.chapter == Chapters.ALL[0], "Enter on a chapter starts a run there, shaped by the progress")
	check(run.map_view.visible, "The run opens on its route")
	hub.sortie_page.set_out()
	check(main.active_run == run, "A second departure is ignored while a run lasts")
	main.free()
	await process_frame

	# The ending: the last chapter's first clear opens the steps, told on the
	# result; a clear of it at the highest step open opens the next.
	main = make_main(0)
	main.run_seed = 4
	await process_frame
	hub = main.get_node("Hub")
	for earlier: ChapterData in Chapters.ALL.slice(0, Chapters.ALL.size() - 1):
		main.meta.chapter_clears[earlier.id] = 1
	hub.refresh(main.meta)
	hub.home_page.activated.emit(&"departure")
	hub.sortie_page.set_out()
	await process_frame
	run = main.active_run
	check(run.chapter == Chapters.ALL.back() and run.step == 0, "The chapter just opened is set out for at the game as it is")
	run.finish(true)
	check(main.meta.ending_seen() and main.meta.steps_open() == 1 and run.end_view.record_label.text.contains("難易度の段階が開いた"), "Its first clear is the ending, which opens the steps, told on the result")
	run.end_view._button.pressed.emit()
	await process_frame
	# The ending it owes is played on the way home (tried below); skipped here.
	main.ending_view.finish()
	await process_frame
	hub.home_page.activated.emit(&"departure")
	hub.sortie_page.choose_step(1)
	hub.sortie_page.set_out()
	await process_frame
	run = main.active_run
	check(run.step == 1 and run.run.step == 1, "The step chosen on the departure is the run's")
	run.finish(true)
	check(main.meta.steps_open() == 2 and run.end_view.record_label.text.contains("段階2が開いた"), "Clearing the last chapter at the highest step opens the next, told on the result")
	main.free()
	await process_frame

	# The ending: owed by the last chapter's first clear, played on the way
	# home (the stills one by one, then the roll), skipped by holding Esc
	# (B); home after it, she speaks as one who has seen it.
	main = make_main(0)
	main.run_seed = 4
	await process_frame
	hub = main.get_node("Hub")
	check(HubLobby.lines_for(main.meta) == HubLobby.SPEECHES[0], "Before any clear she speaks of the first chapter")
	for earlier: ChapterData in Chapters.ALL.slice(0, Chapters.ALL.size() - 1):
		main.meta.chapter_clears[earlier.id] = 1
	check(HubLobby.lines_for(main.meta) == HubLobby.SPEECHES[Chapters.ALL.size() - 1], "Her lines follow the chapters cleared")
	hub.refresh(main.meta)
	hub.home_page.activated.emit(&"departure")
	hub.sortie_page.set_out()
	await process_frame
	run = main.active_run
	run.finish(true)
	check(main.ending_due, "The last chapter's first clear owes the ending")
	run.end_view._button.pressed.emit()
	await process_frame
	var ending: EndingView = main.ending_view
	check(ending != null and ending.visible and ending.scene == 0 and not hub.visible and not main.ending_due, "The way home plays the ending first, from its first still")
	ending.advance()
	check(ending.scene == 0, "A press before the still is up does nothing")
	for still in EndingView.SCENES.size() - 1:
		await create_timer(EndingView.LINE_DELAY + EndingView.STILL_TIME).timeout
		ending.advance()
	check(ending.scene == EndingView.SCENES.size() - 1 and not ending.rolling, "Enter moves on through the stills")
	await create_timer(EndingView.LINE_DELAY + EndingView.STILL_TIME).timeout
	ending.advance()
	check(ending.rolling and ending.roll.visible and not ending.art.visible, "After the last still, the staff roll")
	Input.action_press(&"ui_cancel")
	await create_timer(EndingView.HOLD_TIME * 0.5).timeout
	check(ending.visible and not ending.done, "Half a hold of Esc does not skip")
	await create_timer(EndingView.HOLD_TIME * 0.6 + 0.1).timeout
	Input.action_release(&"ui_cancel")
	await process_frame
	check(ending.done and not ending.visible and hub.visible and hub.page == "home", "Holding Esc to the full ring skips to home")
	check(hub.home_page._lines == HubLobby.SPEECHES.back(), "Home after the ending, she speaks as one who has seen it")
	main.free()
	await process_frame

	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + name)
	DirAccess.remove_absolute(folder)
	print("Hub tests: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


# Whether no two upgrades of a tree touch, their gems under them included, and
# each stands over the one it grows from.
# What the departure says of the boss under the pointer.
func _seat_tip(sortie: HubSortie) -> String:
	var seat := HubSortie.WAY_START + Vector2(sortie.told.layers * HubSortie.WAY_GAP + HubSortie.WAY_SEAT * 0.5, 0.0)
	return sortie._get_tooltip(sortie._origin + seat * sortie._zoom)


# What the keys along the foot do.
func _keys(hub: Node) -> Array:
	return hub.key_guide.get_children().filter(func(hint: Node) -> bool: return hint is Control and hint.visible and not hint.is_queued_for_deletion()).map(func(hint: Node) -> String: return hint.text)


func _stands_apart(tree: UpgradeTree) -> bool:
	for one in tree.upgrades:
		var at: Vector2 = tree.places[one.id]
		if not one.parent.is_empty() and at.length() < (tree.places[one.parent] as Vector2).length() + 40.0:
			print("Not further out: ", one.id)
			return false
		for other in tree.upgrades:
			if one == other:
				continue
			var there: Vector2 = tree.places[other.id]
			if at.distance_to(there) < tree.radius_of(one.id) + tree.radius_of(other.id) + 12.0:
				print("Too near: ", one.id, " ", other.id)
				return false
			if one.parent.is_empty() or other.id == one.parent:
				continue
			# Its line keeps off every other upgrade and every other line.
			var from: Vector2 = tree.places[one.parent]
			if there.distance_to(Geometry2D.get_closest_point_to_segment(there, from, at)) < tree.radius_of(other.id) + 4.0:
				print("On a line: ", other.id, " to ", one.id)
				return false
			if not other.parent.is_empty() and other.parent != one.parent and other.parent != one.id and Geometry2D.segment_intersects_segment(from, at, tree.places[other.parent], there) != null:
				print("Lines cross: ", one.id, " ", other.id)
				return false
	return true


func _nexts(tree: UpgradeTree, id: StringName) -> Array:
	var chosen := tree.selected
	tree.selected = id
	var nexts := [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN].map(func(way: Vector2) -> StringName: return tree.neighbour(way))
	tree.selected = chosen
	return nexts


# Every upgrade can be reached from the lantern, and the lantern from it.
func _all_reached(tree: UpgradeTree) -> bool:
	var ways := {}
	for upgrade in tree.upgrades:
		ways[upgrade.id] = _nexts(tree, upgrade.id)
	var reached: Array[StringName] = [MetaProgress.ROOT]
	for id in reached:
		for next: StringName in ways[id]:
			if not next.is_empty() and not reached.has(next):
				reached.append(next)
	var back: Array[StringName] = [MetaProgress.ROOT]
	for id in back:
		for upgrade in tree.upgrades:
			if ways[upgrade.id].has(id) and not back.has(upgrade.id):
				back.append(upgrade.id)
	for upgrade in tree.upgrades:
		if not reached.has(upgrade.id) or not back.has(upgrade.id):
			print("The arrows do not reach it, or not the lantern from it: ", upgrade.id)
	return reached.size() == tree.upgrades.size() and back.size() == tree.upgrades.size()


func _leads_back(tree: UpgradeTree) -> bool:
	return tree.upgrades.all(func(upgrade: MetaUpgrade) -> bool: return upgrade.parent.is_empty() or _nexts(tree, upgrade.id).has(upgrade.parent))


func _all_named(tree: UpgradeTree) -> bool:
	for branch: StringName in tree.names:
		var room: Rect2 = tree.names[branch]
		for upgrade in tree.upgrades:
			var at: Vector2 = tree.places[upgrade.id]
			if at.distance_to(at.clamp(room.position, room.end)) < tree.radius_of(upgrade.id):
				return false
		for other: StringName in tree.names:
			if other != branch and room.intersects(tree.names[other]):
				return false
		var first: Vector2 = tree.places[tree.first_of(branch)]
		if first.distance_to(first.clamp(room.position, room.end)) > 200.0:
			return false
	return tree.names.size() == UpgradeLayout.branches(tree.upgrades).size()


# A press at one point of the page, let go at another.
func _click_at(page: MetaUpgradePage, from: Vector2, to: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	page._gui_input(press)
	if to != from:
		var motion := InputEventMouseMotion.new()
		motion.position = to
		motion.relative = to - from
		page._gui_input(motion)
	var release: InputEventMouseButton = press.duplicate()
	release.pressed = false
	release.position = to
	page._gui_input(release)

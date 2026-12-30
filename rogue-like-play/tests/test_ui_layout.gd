extends SceneTree

# What the layout must keep on the 1600x900 screen, whatever the look: the
# base's content centred in its frame, its pages and their actions on the
# screen and answering the pointer; then in a run, the route's gates and
# keys on the screen, the fight's HUD on it without overlaps and off the
# ground round the hero, the level-up cards, the menu and the result on the
# screen, the build reachable from the menu by keys and pad. Which corner a
# part keeps to is the genre's arrangement and is judged on the captures; a
# look held on purpose says why where it is checked.

var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("run_tests")


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func centered(control: Control, label: String) -> void:
	var viewport := root.get_visible_rect()
	var rect := control.get_global_rect()
	check(rect.get_center().distance_to(viewport.get_center()) < 2.0, "%s stays centred" % label)
	check(viewport.grow(1).encloses(rect), "%s fits the screen" % label)


func on_screen(control: Control, label: String) -> void:
	check(root.get_visible_rect().grow(1).encloses(control.get_global_rect()), "%s fits the screen" % label)


# Parts that share the fight's screen: each keeps off its edge and off the
# ground round the hero, and no two overlap.
func check_apart(all_parts: Array[Control], screen: Rect2, ring: Rect2, label: String) -> void:
	var parts := all_parts.filter(func(part: Control) -> bool: return part.is_visible_in_tree())
	for index in parts.size():
		var rect: Rect2 = (parts[index] as Control).get_global_rect()
		check(screen.grow(-4).encloses(rect) and not rect.intersects(ring), "%s, %s keeps on the screen and off the hero's ground" % [label, parts[index].name])
		for other in range(index + 1, parts.size()):
			check(not rect.intersects((parts[other] as Control).get_global_rect()), "%s, %s and %s do not overlap" % [label, parts[index].name, parts[other].name])


func settle(seconds: float = 0.0) -> void:
	if seconds > 0.0:
		await create_timer(seconds).timeout
	for frame in 3:
		await process_frame


func check_damage_numbers() -> void:
	var popups := DamagePopups.new()
	root.add_child(popups)
	var clock := [0]
	var original_clock := HitStop.clock
	HitStop.clock = func() -> int: return clock[0]
	var spot := Vector2(400, 320)
	var foe := Foe.new()
	foe.health = Combatant.new()
	popups.dealt_to(foe, 9, spot)
	var first := popups._shown[0]
	var old_motion := first.motion
	var first_width := DamagePopups.track_of(first).size.x
	popups.dealt_to(popups, 5, spot)
	var nearby := popups._shown[1]
	clock[0] = DamagePopups.MERGE_USEC
	popups.dealt_to(foe, 95, spot + Vector2.RIGHT * 30)
	check(popups._shown.size() == 2 and first.text == "104" and nearby.text == "5", "A rapid burst totals only the blows on this foe")
	check(not old_motion.is_valid() and first.motion.is_valid(), "The total gets a fresh lifetime with no earlier fade still running")
	check(DamagePopups.track_of(first).size.x > first_width and not DamagePopups.track_of(first).intersects(DamagePopups.track_of(nearby)), "A wider total rises clear of adjacent digits")
	clock[0] += 1
	popups.dealt_to(foe, 8, spot)
	check(popups._shown.size() == 3 and first.text == "104", "A new burst begins after the window from the first hit")
	foe.health = Combatant.new()
	popups.dealt_to(foe, 6, spot)
	check(popups._shown.size() == 4 and popups._shown.back().text == "6", "A pooled foe never inherits damage from a previous life")
	popups.taken(13, spot)
	var hurt := popups._shown[-1]
	for i in DamagePopups.MAX_SHOWN:
		popups.dealt(3, spot)
	check(popups._shown.size() == DamagePopups.MAX_CROWD + 1, "Crowd numbers leave space for other cues")
	foe.health = Combatant.new()
	popups.dealt_to(foe, 120, spot, true)
	var boss := popups._shown[-1]
	var heal := popups.show_number("+2", spot, CombatArea.HEAL_NUMBER, CombatArea.HEAL_OUTLINE)
	check(boss.text == "120" and heal != null and hurt.z_index > boss.z_index and boss.z_index > first.z_index, "A boss hit and heal still show, with damage taken on top")
	for i in DamagePopups.MAX_SHOWN:
		popups.show_number("7", spot, DamagePopups.DEALT, DamagePopups.DEALT_OUTLINE)
	check(popups._shown.size() == DamagePopups.MAX_SHOWN and popups._shown.has(hurt) and hurt.visible, "A full field of numbers still keeps damage taken visible")
	HitStop.clock = original_clock
	foe.free()
	popups.free()


func check_evolution_cards() -> void:
	var choice := BattleArea.CHOICE.instantiate()
	root.add_child(choice)
	var build := RunState.new(7).build
	var cards: Array[BoonData] = [build.find(&"shockwave"), build.find(&"rending_charge"), build.find(&"gale_blade")]
	choice.present_boons(cards, build, 2, 1)
	var first: AbilityCard = choice.cards[0]
	choice._show_detail(0)
	check(not first.evolves and first.partner.id == &"crescent_cut" and choice.evolution_label.text.contains("円月"), "An opener names its missing partner")
	for boon in cards:
		build.take(build.find(build.partner(boon.id)))
	choice.present_boons(cards, build, 3, 1)
	choice._show_detail(0)
	check(first.evolves and choice.evolution_label.text.contains("進化") and choice.evolution_label.text.contains("四方向"), "A completing card shows its new attack")
	for lang in ["ja", "en"]:
		TranslationServer.set_locale(lang)
		var spilt: Array[String] = []
		# Each boon at each rank, its words inside the room under its ranks.
		for boon in build.pool:
			for rank in boon.max_level:
				first.setup(boon, rank, 1)
				await process_frame
				var words: Control = first.gains_box if first.gains_box.visible else first.effect_label
				var room := first.size * AbilityCard.WORDS.size + Vector2.ONE
				if first.name_label.get_minimum_size().x > first.name_label.size.x or words.size.x > room.x or words.size.y > room.y or (first.effect_label.visible and first.effect_label.get_line_count() > 3):
					spilt.append("%s %d" % [boon.id, rank])
		check(spilt.is_empty(), "Every boon and rank fits its card in %s: %s" % [lang, spilt])
	TranslationServer.set_locale("ja")
	first.setup(build.find(&"brute_force"), 0, 1)
	check(first.partner == null and not first.evolves, "A reused card clears its pairing")
	choice.free()


# The departure's words in their room, in both languages: every chapter's
# name and way clear of the button's column, every step's lines in it.
func check_departure(vista: HubSortie, meta: MetaProgress) -> void:
	var clears_kept: Dictionary = meta.chapter_clears.duplicate()
	var steps_kept: Dictionary = meta.chapter_steps.duplicate()
	for chapter in Chapters.ALL:
		meta.chapter_clears[chapter.id] = 12
		meta.chapter_steps[chapter.id] = DifficultySteps.MAX
	for language: String in ["ja", "en"]:
		TranslationServer.set_locale(language)
		for chapter in Chapters.ALL:
			vista.refresh(meta, chapter, DifficultySteps.MAX)
			var ends: float = HubSortie.WAY_START.x + vista.told.layers * HubSortie.WAY_GAP + HubSortie.WAY_SEAT * 1.5 + 18.0 + vista._width(vista.told.state, &"title_font", &"state_size")
			check(ends < HubSortie.STEP_ROW.position.x - 24.0, "%s's way stays clear of the button's column in %s" % [vista.told.number, language])
			check(vista._width(vista.told.number, &"font", &"body_size") + 36.0 <= HubSortie.VIEW.x + HubSortie.VIEW_GAP, "%s's number stands under its own view in %s" % [vista.told.number, language])
		check((vista.action_button as CrestButton).drawn_width() <= HubSortie.BUTTON.size.x - 24.0, "The way in's words fit their room in %s" % language)
		for level in DifficultySteps.MAX + 1:
			vista.refresh(meta, Chapters.ALL.back(), level)
			var lines := Array(vista.told.constraints) + [vista.told.step_hint]
			check(lines.all(func(words: String) -> bool: return vista._width(words, &"bold_font", &"body_size") <= HubSortie.STEP_ROW.size.x + 40.0), "Step %d's lines fit their column in %s" % [level, language])
		meta.chapter_steps[Chapters.ALL.back().id] = DifficultySteps.MAX - 2
		vista.refresh(meta, Chapters.ALL.back(), DifficultySteps.MAX - 1)
		check(not (vista.told.step_hint as String).is_empty() and vista._width(vista.told.step_hint, &"font", &"body_size") <= HubSortie.STEP_ROW.size.x + 40.0, "How the next step opens fits it in %s" % language)
		meta.chapter_steps[Chapters.ALL.back().id] = DifficultySteps.MAX
	TranslationServer.set_locale("ja")
	meta.chapter_clears = clears_kept
	meta.chapter_steps = steps_kept
	vista.refresh(meta, Chapters.ALL[0], 0)


# Every foe in the bestiary, told in full in both languages: its name, its
# words and its ways keep to their column, clear of the faces, which keep to
# the screen and stay large enough to tell apart and to point at.
func check_bestiary(hub: Node, meta: MetaProgress) -> void:
	var kept := meta.met.duplicate()
	for foe in FoeCatalog.FOES:
		meta.met[foe.id] = true
	var codex: HubCodex = hub.codex_page
	for language: String in ["ja", "en"]:
		TranslationServer.set_locale(language)
		codex.refresh(meta)
		for index in FoeCatalog.FOES.size():
			codex.go_to(index)
			var rows := codex.column()
			var id := FoeCatalog.FOES[index].id
			check(rows.step >= 31.0, "%s's ways to be seen stand apart in %s (%.1f)" % [id, language, rows.step])
			check(codex._width(codex.told.name, &"title_font", &"name_size") <= HubCodex.DESIGN.x - HubCodex.COLUMN, "%s's name keeps to the page in %s" % [id, language])
			for line: String in rows.lines:
				check(codex._width(line, &"font", &"body_size") <= HubCodex.COLUMN_WIDTH, "%s's words fit their column in %s: %s" % [id, language, line])
	TranslationServer.set_locale("ja")
	check(HubCodex.COLUMN + HubCodex.COLUMN_WIDTH <= HubCodex.DESIGN.x and HubCodex.WAYS_FOOT + 20.0 < HubCodex.FACES_HEAD - 16.0, "The words keep to the page, clear of the faces")
	check(codex.face_step() >= 36.0 and codex.face_at(FoeCatalog.FOES.size() - 1).x + HubCodex.CHOSEN_FACE <= HubCodex.DESIGN.x, "Every face is on the page, each at least 36px across")
	meta.met = kept
	codex.go_to(0)
	codex.refresh(meta)


# The status page's words in both languages, with everything learned and every
# upgrade full: whatever is held and whatever the cursor is on, the names,
# the figures with those they stand after, and the breakdowns keep to their
# rooms.
func check_loadout(page: HubStatus) -> void:
	check(Rect2(Vector2.ZERO, HubStatus.DESIGN).encloses(HubStatus.STAGE) and HubStatus.LEFT + HubStatus.WIDE * HubStatus.SLOTS.size() < HubStatus.STAGE.position.x, "The window keeps to the page, clear of the slots")
	check(Rect2(Vector2.ZERO, HubStatus.DESIGN).encloses(HubStatus.BUTTON) and not HubStatus.BUTTON.intersects(HubStatus.STAGE) and HubStatus.STAGE.position.x + HubStatus.WORDS_ROOM < HubStatus.BUTTON.position.x and HubStatus.BUTTON.end.y < HubStatus.WORDS_LINE + HubStatus.FIGURES_DROP - 20.0, "The action stands clear of the window, the words and the figures")
	var before := page.meta
	var full := MetaProgress.new()
	for upgrade in MetaProgress.UPGRADES:
		full.ranks[upgrade.id] = upgrade.max_rank()
	var body := page._size(&"body_size")
	for language: String in ["ja", "en"]:
		TranslationServer.set_locale(language)
		var wrong: Array[String] = []
		for pad: bool in [false, true]:
			page._pad = pad
			for slot in HubStatus.SLOTS.size():
				page.refresh(full)
				page.turn_to(slot)
				var rows := page.list_rows()
				if rows[-1][0] + rows[-1][1] * 0.5 > HubStatus.DESIGN.y:
					wrong.append("the list of slot %d" % slot)
				for held in page.entry_ids():
					if slot == HubStatus.ATTACK_SLOT:
						full.weapon = held
					elif slot == HubStatus.SPECIAL_SLOT:
						full.special = held
					else:
						full.loadout[slot - HubStatus.SKILL_SLOT_OFFSET] = held
						full.loadout[2 - slot] = &""
					page.refresh(full)
					var words := page.slot_words(slot)
					if page._width(words[0], &"title_font", words[2]) > HubStatus.WIDE - 4.0:
						wrong.append("%s in its slot, %d wide" % [words[0], int(page._width(words[0], &"title_font", words[2]))])
					for index in page.entries.size():
						page.move_cursor(index)
						var told := page.told
						if page._width(told.name, &"title_font", &"body_size") + page._width(page._slot_key(slot), &"font", &"note_size") > HubStatus.WIDE * HubStatus.SLOTS.size() - 150.0:
							wrong.append("%s in the list" % told.name)
						var wrapped := TextWrap.balanced(told.description, page._face(&"font"), body, HubStatus.WORDS_ROOM)
						var lines := wrapped.split("\n")
						if lines.size() > 2 or HubStatus.WORDS_LINE + HubStatus.WORDS_STEP + HubStatus.FIGURES_DROP + HubStatus.VALUE_DROP > HubStatus.DESIGN.y or Array(lines).any(func(line: String) -> bool: return page._width(line, &"font", &"body_size") > HubStatus.WORDS_ROOM + 1.0):
							wrong.append("the words of %s" % told.name)
						var wide := 0.0
						for column: Array in page.figure_columns():
							wide += column[3] + HubStatus.FIGURE_GAP_LEAST
						if wide - HubStatus.FIGURE_GAP_LEAST > HubStatus.STAGE.size.x:
							wrong.append("the figures of %s beside %s, %d wide" % [told.name, held, int(wide)])
						if page._width(told.action, &"title_font", &"body_size") > HubStatus.BUTTON.size.x - 24.0:
							wrong.append("the action %s" % told.action)
			for slot in HubStatus.SLOTS.size() - 1:
				if (page._width(page.slot_words(slot)[1], &"font", &"note_size") + page._width(page.slot_words(slot + 1)[1], &"font", &"note_size")) * 0.5 > HubStatus.WIDE - 6.0:
					wrong.append("the keys of slots %d and %d" % [slot, slot + 1])
		for entry: Array in page.stat_rows():
			if page._width(entry[0], &"font", &"body_size") + page.value_width(entry[1]) > HubStatus.TABLE.size.x - 20.0 or page._width(page.stat_note(entry), &"font", &"note_size") > HubStatus.TABLE.size.x * 2.0 + HubStatus.TABLE_GAP:
				wrong.append("her %s (%s)" % [entry[0], entry[2]])
		check(wrong.is_empty(), "The status page's words fit in %s (not: %s)" % [language, ", ".join(wrong)])
	TranslationServer.set_locale("ja")
	page._pad = false
	page.refresh(before)


func run_tests() -> void:
	await check_evolution_cards()
	check_damage_numbers()
	var main: Node = load("res://game/main.tscn").instantiate()
	main.show_prologue = false
	main.show_opening = false
	main.saving_enabled = false
	main.run_seed = 6
	main.meta.echo = 500
	root.add_child(main)
	await settle()
	var hub = main.get_node("Hub")
	hub.refresh(main.meta)
	centered(hub.get_node("Content"), "The base's content")
	var screen := root.get_visible_rect()
	for page in ["sortie", "upgrade", "status", "codex", "settings"]:
		hub.show_page(page)
		# Measure the resting layout, after the page has slid into place.
		await settle(UIMotion.WINDOW_TIME + 0.05)
		var shown: Control = {"sortie": hub.sortie_page, "upgrade": hub.upgrade_page, "status": hub.status_page, "codex": hub.codex_page, "settings": hub.settings_page}[page]
		check(screen.grow(1).encloses(shown.get_global_rect()), "The %s page stays on the screen" % page)
	for drawn: Control in [hub.sortie_page, hub.upgrade_page, hub.status_page, hub.codex_page, hub.settings_page]:
		check(drawn.mouse_filter == Control.MOUSE_FILTER_STOP, "%s, which draws itself, answers the pointer" % drawn.name)
	hub.show_page("sortie")
	await settle(UIMotion.WINDOW_TIME + 0.05)
	var vista: HubSortie = hub.sortie_page
	check(screen.encloses(vista.action_button.get_global_rect()), "The departure's action stays on the screen")
	check((vista.get_node(^"Vista") as Control).get_global_rect().encloses(screen), "The departure's painting covers the whole screen")
	var set_out := Rect2(vista.global_position + vista._origin + HubSortie.BUTTON.position * vista._zoom, HubSortie.BUTTON.size * vista._zoom)
	check(set_out.grow(1).encloses(vista.action_button.get_global_rect()) and not HubSortie.BUTTON.intersects(HubSortie.STEP_ROW), "Its action keeps its room, clear of the step")
	check_departure(vista, main.meta)
	hub.show_page("status")
	await settle(UIMotion.WINDOW_TIME + 0.05)
	var loadout: HubStatus = hub.status_page
	check(loadout._sky.get_global_rect().encloses(screen), "The status page's night sky covers the whole screen")
	check_loadout(loadout)
	check_bestiary(hub, main.meta)
	hub.show_page("settings")
	await settle(UIMotion.WINDOW_TIME + 0.05)
	var stage: HubSettings = hub.settings_page
	check((stage.get_node(^"Veil") as Control).get_global_rect().encloses(screen), "The settings' veil covers the whole screen")
	check((stage.stage as Control).get_global_rect().encloses(screen), "The field a setting is tried on covers the whole screen")
	check(Rect2(Vector2.ZERO, HubSettings.DESIGN).encloses(HubSettings.LIST) and stage.shown_rows().size() * HubSettings.ROW + (HubSettings.GROUPS.size() - 1) * HubSettings.GROUP_GAP <= HubSettings.LIST.size.y, "Every settings row fits the column")
	for language: String in ["ja", "en"]:
		TranslationServer.set_locale(language)
		check(HubSettings.TRACK_RIGHT - stage.track_left() >= 100.0, "A volume's bar keeps its room beside the longest name in %s" % language)
		for row in stage.shown_rows():
			if HubSettings.kind(row) != &"cycle":
				continue
			for words: String in stage.choices(row):
				var wide := stage._width(tr(HubSettings.CAPTIONS[row]), &"title_font", &"lit_size") + stage._width(words, &"title_font", &"lit_size") + HubSettings.STEP_ROOM * 2.0
				check(wide + 8.0 <= HubSettings.LIST.size.x, "%s and its value %s fit their row, lit (%d)" % [HubSettings.CAPTIONS[row], words, int(wide)])
	TranslationServer.set_locale("ja")
	# The help: its rows, its numbers and its lines fit, in both languages, on
	# either device.
	stage.open_help()
	await settle(UIMotion.WINDOW_TIME + 0.05)
	var help: HelpView = stage.help_view
	check(help.get_global_rect().encloses(screen) and help.close_hint.get_global_rect().end.y <= screen.end.y, "The help fills the screen, its keys on it")
	for language: String in ["ja", "en"]:
		TranslationServer.set_locale(language)
		for index in HelpView.TOPICS.size():
			var topic: Array = HelpView.TOPICS[index]
			check(HelpView.LIST.encloses(HelpView.row_rect(index)), "The help's row %s is in its column" % topic[1])
			for pad: bool in [false, true]:
				help._guide.pad = pad
				var wide := help._width(tr(topic[1]), &"title_font", &"lit_size") + help._width(help.keys_of(index), &"font", &"row_size")
				check(wide + 16.0 <= HelpView.LIST.size.x, "The help's %s and its keys fit their row in %s (%d)" % [topic[1], language, int(wide)])
			help._guide.pad = false
			var lines := help.lines_of(index)
			check(lines.size() <= 2 and help.numbers_width(index) <= HelpView.TOLD_WIDTH, "The help's %s is told in two lines at the most in %s (%d, %d px of numbers)" % [topic[1], language, lines.size(), int(help.numbers_width(index))])
			if language == "ja":
				check(lines.size() <= 1, "And in one in Japanese (%s)" % topic[1])
	TranslationServer.set_locale("ja")
	stage.close_help()
	hub.show_page("upgrade")
	await settle(UIMotion.WINDOW_TIME + 0.05)
	var chart: MetaUpgradePage = hub.upgrade_page
	check(screen.encloses(chart.buy_button.get_global_rect()), "The upgrade's action stays on the screen")
	check(chart._ground.get_global_rect().encloses(screen), "The upgrade's ground covers the whole screen")
	var sheet := Rect2(chart.global_position + chart._origin + MetaUpgradePage.PANEL.position * chart._zoom, MetaUpgradePage.PANEL.size * chart._zoom)
	check(screen.encloses(sheet) and sheet.grow(1.0).encloses(chart.buy_button.get_global_rect()), "The upgrade's panel stays on the screen, the action inside it")
	var window := chart.tree.get_global_rect()
	check(window.position.x <= 0.5 and window.position.y <= 0.5 and window.end.y >= screen.end.y - 0.5 and window.end.x <= sheet.position.x, "The tree's window covers the screen up to the sheet")
	# The panel's words fit it for every upgrade at every rank, in both languages.
	var echo_kept: int = main.meta.echo
	var ranks_kept: Dictionary = main.meta.ranks.duplicate()
	for language: String in ["ja", "en"]:
		TranslationServer.set_locale(language)
		hub.title_label.text = tr("強化")
		check(chart.tree.names.values().all(func(name: Rect2) -> bool: return Rect2(Vector2.ZERO, chart.tree.size).has_point(chart.tree.on_window(name.position)) and Rect2(Vector2.ZERO, chart.tree.size).has_point(chart.tree.on_window(name.end))), "The branches' names are in the tree's window in %s" % language)
		for upgrade in MetaProgress.UPGRADES:
			main.meta.ranks = {}
			chart.selected = upgrade.id
			chart.refresh(main.meta)
			check(chart.row_width(chart.standing_row(upgrade)) <= MetaUpgradePage.PANEL.size.x, "What comes before %s fits the sheet in %s" % [upgrade.id, language])
			var above := MetaProgress.find(upgrade.parent)
			while above != null:
				main.meta.ranks[String(above.id)] = 1
				above = MetaProgress.find(above.parent)
			for rank in upgrade.max_rank() + 1:
				main.meta.ranks[String(upgrade.id)] = rank
				main.meta.echo = 0 if rank % 2 == 0 else 9999
				chart.refresh(main.meta)
				var told: Dictionary = chart.told
				var fits: bool = chart._width(told.name, &"title_font", chart.name_size(told.name)) <= MetaUpgradePage.PANEL.size.x
				var foot := MetaUpgradePage.FIGURE_LINE
				if not told.figure.is_empty():
					fits = fits and chart.row_width(chart.figure_row(told.figure, rank == upgrade.max_rank())) <= MetaUpgradePage.PANEL.size.x
					foot += MetaUpgradePage.NOTE_DROP
				for line in chart.note_lines(told.note):
					fits = fits and chart._width(line, &"font", &"body_size") <= MetaUpgradePage.PANEL.size.x
					foot += MetaUpgradePage.NOTE_STEP
				fits = fits and (not chart.buy_button.visible or chart.buy_button.drawn_width() <= MetaUpgradePage.BUTTON.size.x)
				check(fits and foot - MetaUpgradePage.NOTE_STEP < MetaUpgradePage.BUTTON.position.y + 8.0, "%s at rank %d fits the sheet in %s" % [upgrade.id, rank, language])
	TranslationServer.set_locale("ja")
	main.meta.echo = echo_kept
	main.meta.ranks = ranks_kept
	chart.selected = MetaProgress.ROOT
	chart.refresh(main.meta)
	hub.show_page("home")
	await settle(UIMotion.WINDOW_TIME + 0.05)
	# The lobby's names with what they add, at their longest, end in their rows.
	var lobby: HubLobby = hub.home_page
	for language in ["ja", "en"]:
		TranslationServer.set_locale(language)
		var words := theme_font_width.bind(lobby)
		for index in HubLobby.ENTRIES.size():
			var name_wide: float = words.call(tr(HubLobby.ENTRIES[index][1]), &"font", &"first_lit" if index == 0 else &"row_lit")
			var note: String = [tr(Chapters.ALL.back().display_name), tr("強化できる %d件") % 20, tr("スキルの空き %d枠") % 2, tr("新しい敵 %d体") % 30, ""][index]
			var note_wide: float = words.call(note, &"note_font", &"note")
			var before := HubLobby.MARK_GAP + HubLobby.NOTE_GAP if HubLobby.MARKS.has(HubLobby.ENTRIES[index][0]) else HubLobby.NOTE_GAP
			check((maxf(name_wide, note_wide) if index == 0 else name_wide + before + note_wide) <= HubLobby.MENU_WIDTH, "The lobby's %s fits its row in %s" % [HubLobby.ENTRIES[index][0], language])
	TranslationServer.set_locale("ja")

	# A run: the route map.
	main.start_run()
	await settle(SceneTransition.HOLD_TIME + SceneTransition.REVEAL_TIME + 0.1)
	var run: RunDirector = main.active_run
	# The route's gates: the page fills the screen, and its design space, every
	# gate and the keys at the foot stay on it.
	var gates := run.map_view.page
	check(gates.get_global_rect().is_equal_approx(screen), "The route's gates fill the screen")
	await settle(RouteGates.RISE_TIME + RouteGates.RISE_STAGGER * 3.0 + 0.2)
	check(screen.grow(1.0).encloses(Rect2(gates.global_position + gates._origin, RouteGates.DESIGN * gates._zoom)), "The gates' design space stays on the screen")
	for index in gates.open.size():
		var gate := gates.gate_rect(index)
		check(gate.has_area() and screen.encloses(Rect2(gates.global_position + gate.position, gate.size)), "Gate %d stands on the screen" % (index + 1))
	check(screen.encloses(gates.guide.get_global_rect()), "The gates' keys stay on the screen")
	var trail := gates.trail.rect()
	check(gates.gates.all(func(gate: RouteGateView) -> bool: return gate.position.y - gate.crown() >= trail.end.y - 1.0), "No gate reaches up into the trail, whatever crowns it")
	gates.enter_thread()
	var under := RouteGates.FLOOR + maxf(gates.block_height(gates.selected()), RouteGates.ASK_ROOM.end.y)
	gates._leave_thread()
	check(RouteGates.BLOCK_WIDTH < RouteGates.GATE_GAP and under < RouteGates.HERO.y - RouteGates.HERO_HEIGHT, "What stands under the gate turned to keeps within its own gate's room and clear of her (%.0f)" % under)
	check(trail.position.y >= 0.0 and trail.position.x > RouteGates.EDGE + 320.0 and trail.end.x < RouteGates.DESIGN.x - RouteGates.EDGE - RouteGates.STATUS_WIDTH, "The trail hangs clear of the chapter's name and her state")
	check(RouteGateView.HEIGHT * (1.0 + RouteGateView.GROWTH) * (1.0 + RouteGateView.CREST - RouteGateView.CREST_REST) <= RouteGates.FLOOR - trail.end.y, "A gate turned to, with a crest on its gable, still stands under the trail")
	# An area: the HUD in its corners, off the fight round the hero.
	run.map_view._choose(run.run.route.nodes(0)[0])
	await settle(BattleArea.BANNER_TIME + 0.2)
	var area: BattleArea = run.area
	area.hero.controlled = false
	var hud: ActionHud = area.hud
	var ring := Rect2(Vector2(screen.size) * 0.5 - Vector2(260, 200), Vector2(520, 400))
	var panels: Array[Control] = [hud.vitals.gauge, hud.info, hud.guide, hud.exp_bar, hud.level_label, hud.skill_label]
	for panel in panels:
		check(screen.grow(-4).encloses(panel.get_global_rect()), "%s keeps off the screen's edge" % panel.name)
		check(not panel.get_global_rect().intersects(ring), "%s stays off the ground round the hero" % panel.name)
	# Every part of the HUD is on the screen, off the ground round the hero
	# and clear of the others. Which corner each part keeps to follows the
	# genre's arrangement (docs/SPEC.md, section 4) and is judged on the
	# captures, not here.
	var parts: Array[Control] = [hud.vitals.gauge, hud.goal, hud.echo_row, hud.guide, hud.exp_bar, hud.level_label]
	for key: StringName in hud.slots:
		if hud.slots[key].visible:
			parts.append(hud.slots[key])
	check_apart(parts, screen, ring, "With few action slots")
	# The echo cannot be spent in a fight: it shows as some comes in, and goes.
	check(is_zero_approx(hud.echo_row.modulate.a), "With no echo gained, none is shown")
	area.run.echo += 40
	await settle(ActionHud.ECHO_FADE + 0.2)
	check(hud.echo_row.modulate.a > 0.9 and hud.echo_label.text == UIFormat.amount(area.run.echo), "Echo gained is shown")
	await settle(ActionHud.ECHO_TIME + ActionHud.ECHO_FADE + 0.2)
	check(is_zero_approx(hud.echo_row.modulate.a), "And goes again")
	# The controls are the key guide the other screens use.
	check(hud.guide is KeyGuide and hud.guide.get_child_count() == ActionHud.CONTROLS.size(), "The controls under the fight are a key guide")
	# The health runs inside its painted frame's channel, past the crest.
	var frame_rect := hud.vitals.gauge.frame.get_global_rect()
	var fill_rect := hud.vitals.gauge.bar.get_global_rect()
	check(hud.vitals.gauge.frame.texture == HeroVitals.FRAME and frame_rect.encloses(fill_rect) and is_equal_approx(fill_rect.position.x - frame_rect.position.x, HeroVitals.CAP_LEFT * HeroVitals.ZOOM) and absf(fill_rect.size.x - HeroVitals.BAR_WIDTH) < 1.0, "Health fills the channel of its painted frame")
	# Two skills and the special make five slots, on the screen's middle line:
	# the controls stand over their row, whichever device's caps they
	# show, and every part still keeps clear of the others.
	var slam: SkillData = load("res://data/skills/slam.tres")
	var flash: SkillData = load("res://data/skills/thunder_flash.tres")
	var burst: SpecialData = load("res://data/specials/echo_burst.tres")
	area.hero.motor.equip_skills([slam, flash])
	area.hero.equip_special(burst)
	for pad: bool in [false, true]:
		hud.guide.pad = pad
		hud.guide.refresh()
		await settle()
		var all_parts: Array[Control] = [hud.vitals.gauge, hud.goal, hud.echo_row, hud.guide, hud.exp_bar, hud.level_label]
		var shown := 0
		for key: StringName in hud.slots:
			if hud.slots[key].visible:
				shown += 1
				all_parts.append(hud.slots[key])
		var device := "a gamepad" if pad else "the keyboard"
		check(shown == ActionHud.SLOTS.size(), "All five action slots show on %s" % device)
		check_apart(all_parts, screen, ring, "With all five action slots on %s" % device)
	hud.guide.pad = false
	hud.guide.refresh()
	# An elite out of view is pointed at from the frame kept clear of the
	# HUD; one in view, and the crowd of a field, are not.
	var brute_data: FoeData = load("res://data/foes/raging_charger.tres")
	var far_elite := area.spawn_foe(brute_data, area.hero.global_position + Vector2(2000, 900))
	var near_elite := area.spawn_foe(brute_data, area.hero.global_position + Vector2(200, 0))
	await settle()
	var arrow_at := hud.pointer_spot(far_elite.global_position)
	var middle := screen.get_center().x
	var clear_frame := Rect2(ActionHud.POINTER_INSET.x - 1.0, ActionHud.POINTER_TOP - 1.0, screen.size.x - ActionHud.POINTER_INSET.x * 2.0 + 2.0, screen.size.y - ActionHud.POINTER_TOP - ActionHud.POINTER_BOTTOM + 2.0)
	check(hud.pointer_targets().has(far_elite) and arrow_at != Vector2.INF and clear_frame.has_point(arrow_at) and arrow_at.x > middle, "An elite out of view is pointed at from the edge of the ground kept clear")
	check(hud.pointer_spot(near_elite.global_position) == Vector2.INF, "One in view needs no arrow")
	check(hud.pointer_targets().all(func(foe: Foe) -> bool: return foe.data.elite or foe.data.boss), "A field's crowd is not pointed at")
	far_elite.vanish()
	near_elite.vanish()
	# The level-up cards and the menu over the fight.
	area._on_gems(area.run.progression.required_exp())
	await settle(0.4)
	on_screen(area.choice.get_node("Panel"), "The level-up cards")
	area.choice._select(0)
	await settle()
	var taken := area.run.build.owned()
	check(hud.boons.visible and hud.boons.get_child_count() == 1 and taken.size() == 1 and (hud.boons.get_child(0) as TextureRect).texture == EmblemIcons.texture(taken[0].emblem), "The boon taken shows as its emblem")
	# Every boon there is still keeps to its corner.
	var kept := area.run.build
	area.run.build = RunState.new(9).build
	for boon in RunState.BOONS:
		area.run.build.restore(boon.id, 1)
	await settle(0.1)
	var corner := hud.boons.get_global_rect()
	check(hud.boons.get_child_count() == RunState.BOONS.size() and screen.grow(-4).encloses(corner) and not corner.intersects(ring), "All the boons keep on the screen, off the hero's ground")
	check(hud.slots.values().all(func(slot: ActionSlot) -> bool: return not slot.get_global_rect().intersects(corner)) and not hud.guide.get_global_rect().intersects(corner), "And clear of her actions and the controls")
	area.run.build = kept
	area.settings.show_boons = false
	area._on_settings_changed()
	check(not hud.boons.visible, "A setting puts them away")
	area.settings.show_boons = true
	area._on_settings_changed()
	check(absf(hud.actions.get_global_rect().get_center().x - middle) < 1.5, "Her actions stand on the screen's middle line")
	area.open_menu()
	await settle(0.3)
	var menu := area.menu
	var boons := menu.boons
	var ways: Array[Control] = [menu.resume_button, menu.controls_button, menu.settings_button, menu.abort_button]
	check(not hud.visible and boons.cells.size() == area.run.build.owned().size() and is_zero_approx(boons.told), "The menu puts the HUD away and shows every boon taken, none told until it is turned to")
	check(menu.resume_button.has_focus() and menu.resume_button.get_node_or_null(menu.resume_button.focus_neighbor_right) == boons.cells[0], "The way back is lit first, and right of it stands the build")
	menu.settings_button.grab_focus()
	boons.cells[0].grab_focus()
	await settle(BuildEmblems.TOLD_TIME + 0.1)
	var first_boon: BoonData = area.run.build.owned()[0]
	check(boons.title.text == first_boon.display_name and boons.note.text.get_slice("\n", 0) == first_boon.effect_description(area.run.build.rank(first_boon.id)) and is_equal_approx(boons.told, 1.0), "Turned to, a boon tells its name and what it does")
	check(boons.cells[0].get_node_or_null(boons.cells[0].focus_neighbor_left) == menu.settings_button, "Left of it leads back to the way she left")
	# Every boon there is at its top rank, every curse, in both languages:
	# all on the screen, the ways where they were, nothing over another.
	var ranks_before: Dictionary = area.run.build.ranks.duplicate()
	for boon in RunState.BOONS:
		area.run.build.restore(boon.id, boon.max_level)
	var stood: Array = ways.map(func(way: Control) -> Vector2: return way.position)
	area.run.curses.assign(RunState.CURSES.keys())
	for language in ["ja", "en"]:
		TranslationServer.set_locale(language)
		menu.open()
		await settle()
		var room := boons.room()
		check(boons.cells.size() == RunState.BOONS.size() and screen.encloses(room), "Every boon there is keeps on the screen in %s" % language)
		check(ways.map(func(way: Control) -> Vector2: return way.position) == stood and ways.all(func(way: Control) -> bool: return screen.encloses(way.get_rect()) and not way.get_rect().intersects(room)), "The ways on never move, clear of the build in %s" % language)
		var state := Rect2(menu.state_box.get_child(0).position, Vector2.ZERO)
		for line: Control in menu.state_box.get_children():
			state = state.merge(line.get_rect())
		check(state.end.y <= menu.resume_button.position.y and state.end.x < screen.end.x, "The run's place and curses end over the ways in %s" % language)
		var spilt: Array = []
		for cell in boons.cells:
			boons.turn_to(cell, false, true)
			var told := boons.title.get_rect().merge(boons.note.get_rect())
			told.position += boons.position
			if not screen.encloses(told) or told.end.y > room.position.y or boons.note.get_line_count() > 4:
				spilt.append(boons.title.text)
		check(spilt.is_empty(), "Each boon is told over the emblems in %s: %s" % [language, spilt])
	TranslationServer.set_locale("ja")
	area.run.curses.clear()
	area.run.build.ranks = ranks_before
	area.run.build.changed.emit()
	area.menu.resume()
	await settle()
	check(not paused and hud.visible, "Leaving the menu resumes the fight, its HUD back")
	# Low on health, the edges pulse; well again, they clear.
	area.hero.health.hp = 20
	await settle()
	check(hud.danger.visible and hud.danger.mouse_filter == Control.MOUSE_FILTER_IGNORE, "At a fifth of her health the edges pulse red, taking no input")
	area.hero.health.hp = area.hero.health.max_hp
	await settle()
	check(not hud.danger.visible, "With her health back the edges clear")
	# The result.
	area.hero.health.hp = 1
	area.hero.receive(DamageInfo.make(1000.0, Vector2.RIGHT))
	await settle(RunDirector.FALL_PAUSE + 0.3)
	on_screen(run.end_view._panel, "The result")
	# The largest build there can be, a boon told, both ways on: nothing runs
	# into another, in either language.
	var most: Array = RunState.BOONS.map(func(boon: BoonData) -> Array: return [boon, boon.max_level])
	var view := run.end_view
	for language in ["ja", "en"]:
		TranslationServer.set_locale(language)
		var lost: Dictionary = run.result.duplicate()
		lost.build = most
		lost.echo = 12345
		view.present(lost, true, true)
		view.settle()
		view.retry_button.text = tr("もう一度挑む")
		view._lay()
		var emblems := view._boons.room()
		var ways_on := view.retry_button.get_rect().merge(view._button.get_rect())
		check(emblems.end.y <= RunEndView.DESIGN.y and emblems.end.x < ways_on.position.x and ways_on.end.x < RunEndView.DESIGN.x, "Every boon there is stands clear of the ways on in %s" % language)
		check(view.retry_button.get_rect().end.x <= view._button.position.x + RunEndView.WAYS_ROOM, "The two ways on stand apart in %s" % language)
		var highest := RunEndView.DESIGN.y
		for cell in view._boons.cells:
			view._boons.turn_to(cell, false, true)
			highest = minf(highest, view._boons.position.y + view._boons.title.position.y)
		check(highest >= RunEndView.ECHO_AT.y, "The longest boon told stays under the echo in %s (%d)" % [language, highest])
	TranslationServer.set_locale("ja")
	print("UI layout: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


# How wide words stand in the lobby's font and size of those names.
func theme_font_width(words: String, font: StringName, pixels: StringName, lobby: HubLobby) -> float:
	return lobby.get_theme_font(font, &"HubLobby").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, lobby.get_theme_font_size(pixels, &"HubLobby")).x

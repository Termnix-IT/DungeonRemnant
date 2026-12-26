class_name GameSettings
extends RefCounted

# Player preferences that belong to this machine, not to the adventure:
# kept apart from progress.json so a blocked or restored progress save never
# touches them, and a broken settings file only falls back to the defaults.

const DISPLAY_NAMES: Array[String] = ["ウィンドウ", "全画面"]
# The buses of default_bus_layout.tres: GameAudio's cues, the dungeon's room
# tone and GameMusic's tracks, each under the master volume.
const EFFECTS_BUS := &"Effects"
const AMBIENCE_BUS := &"Ambience"
const MUSIC_BUS := &"Music"
# How hard the camera shakes when she is hit, as a share of the fight's shake (CombatArea.shake).
const SHAKE_NAMES: Array[String] = ["標準", "弱め", "なし"]
const SHAKE_SCALES: Array[float] = [1.0, 0.5, 0.0]
# Whether the fight's HUD shows its line of controls (ActionHud).
const CONTROLS_NAMES: Array[String] = ["ON", "OFF"]
# Whether it shows the boons taken.
const BOONS_NAMES: Array[String] = ["ON", "OFF"]
# The languages the game's words are shown in: written in Japanese, and
# translated by locale/text.csv. Each language is named in its own words,
# the same in every language.
const LANGUAGES: Array[String] = ["ja", "en"]
const LANGUAGE_NAMES: Array[String] = ["日本語", "English"] # not translated
# The first settings stored five volume steps; read them as their level.
const LEGACY_VOLUME_STEPS: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]

var path := "user://settings.cfg"
# Master volume as a linear level from 0 (silent) to 1.
var volume := 1.0
var effects_volume := 1.0
var ambience_volume := 1.0
var music_volume := 0.8
var fullscreen := false
# An index into SHAKE_NAMES.
var shake_level := 0
var show_controls := true
var show_boons := true
# One of LANGUAGES, or "" while none was chosen: then the machine's own
# language decides (machine_language).
var language := ""


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	if file.has_section_key("audio", "volume"):
		volume = clampf(float(file.get_value("audio", "volume", volume)), 0.0, 1.0)
	elif file.has_section_key("audio", "volume_step"):
		var step := clampi(int(file.get_value("audio", "volume_step", 4)), 0, LEGACY_VOLUME_STEPS.size() - 1)
		volume = LEGACY_VOLUME_STEPS[step]
	effects_volume = clampf(float(file.get_value("audio", "effects", effects_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(file.get_value("audio", "ambience", ambience_volume)), 0.0, 1.0)
	music_volume = clampf(float(file.get_value("audio", "music", music_volume)), 0.0, 1.0)
	fullscreen = bool(file.get_value("display", "fullscreen", fullscreen))
	shake_level = clampi(int(file.get_value("display", "shake", shake_level)), 0, SHAKE_NAMES.size() - 1)
	show_controls = bool(file.get_value("display", "controls", show_controls))
	show_boons = bool(file.get_value("display", "boons", show_boons))
	var chosen := String(file.get_value("display", "language", language))
	language = chosen if LANGUAGES.has(chosen) else ""


func save_settings() -> bool:
	var file := ConfigFile.new()
	file.set_value("audio", "volume", volume)
	file.set_value("audio", "effects", effects_volume)
	file.set_value("audio", "ambience", ambience_volume)
	file.set_value("audio", "music", music_volume)
	file.set_value("display", "fullscreen", fullscreen)
	file.set_value("display", "shake", shake_level)
	file.set_value("display", "controls", show_controls)
	file.set_value("display", "boons", show_boons)
	if language != "":
		file.set_value("display", "language", language)
	return file.save(path) == OK


func volume_percent(level: float = volume) -> int:
	return roundi(level * 100.0)


func shake_scale() -> float:
	return SHAKE_SCALES[shake_level]


func apply_volume() -> void:
	for pair: Array in [[&"Master", volume], [EFFECTS_BUS, effects_volume], [AMBIENCE_BUS, ambience_volume], [MUSIC_BUS, music_volume]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus < 0:
			continue
		AudioServer.set_bus_volume_linear(bus, pair[1])
		AudioServer.set_bus_mute(bus, pair[1] <= 0.0)


# Japanese on a Japanese system; English on any other, the language the
# game is translated into.
static func machine_language() -> String:
	return "ja" if OS.get_locale_language() == "ja" else "en"


# The language shown now: the chosen one, else the machine's.
func shown_language() -> String:
	return language if language != "" else machine_language()


# Shows the game's words in the shown language, and names the window in it
# (the project's name, translated in its localized names).
func apply_language() -> void:
	var shown := shown_language()
	TranslationServer.set_locale(shown)
	if DisplayServer.get_name() == "headless":
		return
	var names: Dictionary = ProjectSettings.get_setting("application/config/name_localized", {})
	DisplayServer.window_set_title(String(names.get(shown, ProjectSettings.get_setting("application/config/name"))))


# Headless runs have no window to change.
func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)

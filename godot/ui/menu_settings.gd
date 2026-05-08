## menu_settings.gd — Settings screen
##
## Toggles: language, sound, music, haptics, reduced motion, colorblind mode.

extends Control

@onready var lang_option:       OptionButton = $VBox/LangOption
@onready var sound_toggle:      CheckButton  = $VBox/SoundToggle
@onready var music_toggle:      CheckButton  = $VBox/MusicToggle
@onready var haptics_toggle:    CheckButton  = $VBox/HapticsToggle
@onready var reduced_motion:    CheckButton  = $VBox/ReducedMotion
@onready var colorblind_toggle: CheckButton  = $VBox/ColorblindToggle
@onready var back_button:       Button       = $VBox/BackButton

signal back_pressed

const SUPPORTED_LOCALES: Array = ["en", "hi", "ta", "kn"]

func _ready() -> void:
	_populate_language_option()
	_load_settings()
	sound_toggle.toggled.connect(func(on): _save("sound", on))
	music_toggle.toggled.connect(func(on): _save("music", on))
	haptics_toggle.toggled.connect(func(on): _save("haptics", on))
	reduced_motion.toggled.connect(func(on): _save("reduced_motion", on))
	colorblind_toggle.toggled.connect(func(on): _save("colorblind", on))
	lang_option.item_selected.connect(_on_lang_selected)
	back_button.pressed.connect(func(): back_pressed.emit())

func _populate_language_option() -> void:
	lang_option.clear()
	var labels := ["English", "हिन्दी", "தமிழ்", "ಕನ್ನಡ"]
	for i in range(labels.size()):
		lang_option.add_item(labels[i], i)

func _on_lang_selected(index: int) -> void:
	var locale := SUPPORTED_LOCALES[index]
	TranslationServer.set_locale(locale)
	_save("locale", locale)

func _load_settings() -> void:
	sound_toggle.button_pressed = _load_bool("sound", true)
	music_toggle.button_pressed = _load_bool("music", true)
	haptics_toggle.button_pressed = _load_bool("haptics", true)
	reduced_motion.button_pressed = _load_bool("reduced_motion", false)
	colorblind_toggle.button_pressed = _load_bool("colorblind", false)
	var saved_locale := _load_string("locale", "en")
	var idx := SUPPORTED_LOCALES.find(saved_locale)
	if idx >= 0:
		lang_option.select(idx)

func _save(key: String, value) -> void:
	# Use ProjectSettings user data; no localStorage.
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("settings", key, value)
	cfg.save("user://settings.cfg")

func _load_bool(key: String, default_val: bool) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		return default_val
	return cfg.get_value("settings", key, default_val)

func _load_string(key: String, default_val: String) -> String:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		return default_val
	return cfg.get_value("settings", key, default_val)

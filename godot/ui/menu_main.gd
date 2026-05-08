## menu_main.gd — Main menu screen
##
## Buttons: Play Solo / Pass-and-play / Online, Daily Puzzle, Stats, Settings.

extends Control

signal play_solo_requested(difficulty: AIWorker.Difficulty)
signal play_passplay_requested
signal play_online_requested
signal daily_puzzle_requested
signal how_to_play_requested
signal stats_requested
signal settings_requested

@onready var btn_easy:       Button = $VBox/BtnSoloEasy
@onready var btn_medium:     Button = $VBox/BtnSoloMedium
@onready var btn_hard:       Button = $VBox/BtnSoloHard
@onready var btn_passplay:   Button = $VBox/BtnPassPlay
@onready var btn_online:     Button = $VBox/BtnOnline
@onready var btn_puzzle:     Button = $VBox/BtnDailyPuzzle
@onready var btn_how_to:     Button = $VBox/BtnHowToPlay
@onready var btn_stats:      Button = $VBox/BtnStats
@onready var btn_settings:   Button = $VBox/BtnSettings

func _ready() -> void:
	btn_easy.pressed.connect(func(): play_solo_requested.emit(AIWorker.Difficulty.EASY))
	btn_medium.pressed.connect(func(): play_solo_requested.emit(AIWorker.Difficulty.MEDIUM))
	btn_hard.pressed.connect(func(): play_solo_requested.emit(AIWorker.Difficulty.HARD))
	btn_passplay.pressed.connect(func(): play_passplay_requested.emit())
	btn_online.pressed.connect(func(): play_online_requested.emit())
	btn_puzzle.pressed.connect(func(): daily_puzzle_requested.emit())
	btn_how_to.pressed.connect(func(): how_to_play_requested.emit())
	btn_stats.pressed.connect(func(): stats_requested.emit())
	btn_settings.pressed.connect(func(): settings_requested.emit())

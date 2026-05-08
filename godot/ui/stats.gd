## stats.gd — Player stats screen
##
## Reads from Supabase: player_stats, ratings tables.
## Displays: games played, win rate, longest streak, current streak, ELO rating.

extends Control

@onready var games_label:   Label = $VBox/GamesLabel
@onready var winrate_label: Label = $VBox/WinRateLabel
@onready var streak_label:  Label = $VBox/StreakLabel
@onready var elo_label:     Label = $VBox/EloLabel
@onready var back_button:   Button = $VBox/BackButton

signal back_pressed

func _ready() -> void:
	back_button.pressed.connect(func(): back_pressed.emit())
	_load_stats()

func _load_stats() -> void:
	var user_id := Supabase.current_user_id()
	if user_id.is_empty():
		return
	# Fetch stats.
	var stats_data := await Supabase.select_one(
		"player_stats",
		"player_id=eq.%s&game_type=eq.navakankari" % user_id
	)
	var rating_data := await Supabase.select_one(
		"ratings",
		"player_id=eq.%s&game_type=eq.navakankari" % user_id
	)
	_render(stats_data, rating_data)

func _render(stats: Dictionary, rating: Dictionary) -> void:
	var played: int = stats.get("games_played", 0)
	var won: int = stats.get("games_won", 0)
	var win_rate := 0.0
	if played > 0:
		win_rate = float(won) / float(played) * 100.0
	games_label.text = tr("STATS_GAMES_PLAYED") % played
	winrate_label.text = tr("STATS_WIN_RATE") % ("%.1f%%" % win_rate)
	streak_label.text = tr("STATS_STREAK") % [
		stats.get("current_win_streak", 0),
		stats.get("longest_win_streak", 0)
	]
	elo_label.text = tr("STATS_ELO") % int(rating.get("rating", 1500))

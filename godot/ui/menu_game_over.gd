## menu_game_over.gd — Game over overlay screen

extends CanvasLayer

signal play_again_pressed
signal main_menu_pressed

@onready var result_label: Label  = $Panel/ResultLabel
@onready var play_again:   Button = $Panel/PlayAgainButton
@onready var main_menu:    Button = $Panel/MainMenuButton

func _ready() -> void:
	play_again.pressed.connect(func(): play_again_pressed.emit(); queue_free())
	main_menu.pressed.connect(func(): main_menu_pressed.emit(); queue_free())

func show_result(winner: int, human_player: int) -> void:
	visible = true
	if winner == GameState.EMPTY:
		result_label.text = tr("RESULT_DRAW")
	elif winner == human_player:
		result_label.text = tr("RESULT_WIN")
	else:
		result_label.text = tr("RESULT_LOSS")

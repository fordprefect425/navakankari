## passplay_controller.gd — Pass-and-play controller
##
## Extends GameController behaviour for two local players on one device.
## After each turn: optionally rotates the board 180° and shows a
## "Hand the device to <Player X>" overlay before the next player acts.
##
## Undo is available (rewinds one ply). Disabled in online async mode.

extends Node

class_name PassPlayController

## ── References ────────────────────────────────────────────────────────────

@onready var handoff_overlay: Control = $HandoffOverlay
@onready var handoff_label:   Label   = $HandoffOverlay/Label
@onready var continue_button: Button  = $HandoffOverlay/ContinueButton
@onready var board_pivot:     Node2D  = $BoardPivot  ## parent of BoardView
@onready var undo_button:     Button  = $UndoButton

## ── Config ────────────────────────────────────────────────────────────────

## Whether to flip the board after each turn.
var rotate_board: bool = true

## Player display names.
var player_names: Array = ["Player 1", "Player 2"]

## ── State ─────────────────────────────────────────────────────────────────

## History of (state, move) pairs for undo.
var _history: Array = []  ## Array[{state: GameState, move: Move}]
var _current_state: GameState = null
var _is_rotated: bool = false
var _game_controller: Node = null  ## reference to GameController

## ── Setup ─────────────────────────────────────────────────────────────────

func setup(game_controller: Node, state: GameState) -> void:
	_game_controller = game_controller
	_current_state = state
	continue_button.pressed.connect(_on_continue_pressed)
	undo_button.pressed.connect(_on_undo_pressed)
	handoff_overlay.visible = false
	_refresh_undo_button()

## Call this after each completed move (from GameController).
func on_move_completed(state_before: GameState, state_after: GameState, move: Move) -> void:
	_history.append({"state": state_before, "move": move})
	_current_state = state_after
	_refresh_undo_button()

	if state_after.phase == GameState.Phase.GAME_OVER:
		return

	_show_handoff(state_after.to_move)

## ── Handoff overlay ───────────────────────────────────────────────────────

func _show_handoff(next_player: int) -> void:
	var name_idx := 0 if next_player == GameState.WHITE else 1
	handoff_label.text = tr("PASSPLAY_HANDOFF") % player_names[name_idx]
	handoff_overlay.visible = true
	# Optionally rotate board 180°.
	if rotate_board:
		_is_rotated = not _is_rotated
		var target_rot := 180.0 if _is_rotated else 0.0
		var tw := create_tween()
		tw.tween_property(board_pivot, "rotation_degrees", target_rot, 0.4)\
			.set_ease(Tween.EASE_IN_OUT)

func _on_continue_pressed() -> void:
	handoff_overlay.visible = false

## ── Undo ──────────────────────────────────────────────────────────────────

func _on_undo_pressed() -> void:
	if _history.is_empty():
		return
	var entry: Dictionary = _history.pop_back()
	_current_state = entry["state"]
	_refresh_undo_button()
	# Ask GameController to restore state and re-render.
	if _game_controller.has_method("restore_state"):
		_game_controller.restore_state(_current_state)

func _refresh_undo_button() -> void:
	if undo_button:
		undo_button.disabled = _history.is_empty()

## Returns the state after undoing `plies` half-moves (min 1).
func undo_state(plies: int = 1) -> GameState:
	for _i in range(plies):
		if _history.is_empty():
			break
		var entry: Dictionary = _history.pop_back()
		_current_state = entry["state"]
	_refresh_undo_button()
	return _current_state

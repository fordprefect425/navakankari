## input_controller.gd — Touch input state machine for Navakankari
##
## States:
##   IDLE              — waiting for the player to tap
##   PIECE_SELECTED    — a piece is selected; legal destinations highlighted
##   AWAITING_CAPTURE  — a mill was formed; player must tap an opponent piece
##   AI_THINKING       — AI is computing; input blocked
##
## Signals:
##   move_chosen(move: Move)   — player has fully specified a move (UI layer sends to game logic)

extends Node

class_name InputController

signal move_chosen(move: Move)

## ── State machine ─────────────────────────────────────────────────────────

enum State { IDLE, PIECE_SELECTED, AWAITING_CAPTURE, AI_THINKING }

var _state: State = State.IDLE
var _selected_point: int = -1
var _game_state: GameState = null
var _board_view: BoardView = null

## ── Setup ─────────────────────────────────────────────────────────────────

func setup(board_view: BoardView, initial_game_state: GameState) -> void:
	_board_view = board_view
	_game_state = initial_game_state
	board_view.point_tapped.connect(_on_point_tapped)

## Called by game logic after each move to update local state reference.
func update_game_state(new_state: GameState) -> void:
	_game_state = new_state
	if new_state.must_capture:
		_enter_awaiting_capture()
	else:
		_enter_idle()

func set_ai_thinking(thinking: bool) -> void:
	_state = State.AI_THINKING if thinking else State.IDLE
	_board_view.clear_highlights()

## ── Input handler ─────────────────────────────────────────────────────────

func _on_point_tapped(point: int) -> void:
	match _state:
		State.IDLE:
			_handle_idle_tap(point)
		State.PIECE_SELECTED:
			_handle_selected_tap(point)
		State.AWAITING_CAPTURE:
			_handle_capture_tap(point)
		State.AI_THINKING:
			pass  # ignore input while AI thinks

func _handle_idle_tap(point: int) -> void:
	if _game_state == null:
		return
	match _game_state.phase:
		GameState.Phase.PLACEMENT:
			# Tap any empty point to place.
			if _game_state.board[point] == GameState.EMPTY:
				var m := Move.place(point, _game_state.to_move)
				move_chosen.emit(m)
		GameState.Phase.MOVEMENT, GameState.Phase.FLYING:
			# Tap own piece to select.
			if _game_state.board[point] == _game_state.to_move:
				_enter_piece_selected(point)

func _handle_selected_tap(point: int) -> void:
	if _game_state == null:
		return
	if point == _selected_point:
		# Tap same piece again → deselect.
		_enter_idle()
		return
	if _game_state.board[point] == _game_state.to_move:
		# Tap a different own piece → re-select.
		_enter_piece_selected(point)
		return
	# Attempt to move/fly to destination.
	var move: Move
	if _game_state.phase == GameState.Phase.FLYING:
		move = Move.fly(_selected_point, point, _game_state.to_move)
	else:
		move = Move.slide(_selected_point, point, _game_state.to_move)
	# Validate adjacency (fly is always valid by destination filter).
	var legal := Legal.legal_moves(_game_state)
	var is_legal := false
	for m in legal:
		if m.equals(move) or (m.from == move.from and m.to == move.to):
			is_legal = true
			break
	if is_legal:
		_enter_idle()
		move_chosen.emit(move)
	# else: ignore tap on illegal destination

func _handle_capture_tap(point: int) -> void:
	if _game_state == null:
		return
	if Mills.is_capturable(_game_state, point, _game_state.to_move):
		var m := Move.capture_only(point, _game_state.to_move)
		_enter_idle()
		move_chosen.emit(m)
	# else: ignore tap on invalid capture

## ── State transitions ─────────────────────────────────────────────────────

func _enter_idle() -> void:
	_state = State.IDLE
	_selected_point = -1
	_board_view.clear_highlights()
	_board_view.set_selected_point(-1)

func _enter_piece_selected(point: int) -> void:
	_state = State.PIECE_SELECTED
	_selected_point = point
	_board_view.set_selected_point(point)
	# Compute legal destinations.
	var legal := Legal.legal_moves(_game_state)
	var dests := PackedInt32Array()
	for m in legal:
		if m.from == point:
			dests.append(m.to)
	_board_view.highlight_points(dests)

func _enter_awaiting_capture() -> void:
	_state = State.AWAITING_CAPTURE
	_selected_point = -1
	# Highlight capturable opponent pieces.
	var caps := Mills.legal_capture_points(_game_state, _game_state.to_move)
	_board_view.highlight_points(caps)

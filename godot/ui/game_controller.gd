## game_controller.gd — Central game loop orchestrator
##
## Coordinates: GameState ↔ InputController ↔ BoardView ↔ AIWorker.
## Handles Solo-vs-AI, Pass-and-play, and Online-async modes.
## Does NOT handle networking — that's net/supabase.gd and net/match_subscription.gd.

extends Node

class_name GameController

## ── Configuration ─────────────────────────────────────────────────────────

enum Mode { SOLO_AI, PASS_AND_PLAY, ONLINE_ASYNC }

## Which player the human controls in SOLO_AI mode.
var human_player: int = GameState.WHITE
var ai_difficulty: AIWorker.Difficulty = AIWorker.Difficulty.EASY
var mode: Mode = Mode.SOLO_AI

## ── References (set externally or via setup()) ────────────────────────────

@onready var board_view:          BoardView = $BoardArea/BoardView
@onready var input_controller:    InputController = $InputController
@onready var ai_worker:           AIWorker = $AIWorker
@onready var status_label:        Label = $BottomBar/StatusLabel
@onready var player_pieces_label:   Label = $BottomBar/PlayerPiecesLeft
@onready var opponent_pieces_label: Label = $TopBar/OpponentPiecesLeft

## ── State ─────────────────────────────────────────────────────────────────

var _game_state: GameState = null

## ── Lifecycle ─────────────────────────────────────────────────────────────

func _ready() -> void:
	setup(Mode.SOLO_AI, AIWorker.Difficulty.EASY, GameState.WHITE)
	# Wait two frames so BoardView's deferred _ready() finishes layout
	# before we call render_state() and create touch targets.
	await get_tree().process_frame
	await get_tree().process_frame
	start_game()

## ── Setup ─────────────────────────────────────────────────────────────────

func setup(p_mode: Mode, p_difficulty: AIWorker.Difficulty, p_human: int) -> void:
	mode = p_mode
	ai_difficulty = p_difficulty
	human_player = p_human
	var _e1 := ai_worker.move_ready.connect(_on_ai_move_ready)
	var _e2 := input_controller.move_chosen.connect(_on_move_chosen)

func start_game() -> void:
	_game_state = GameState.new_game()
	board_view.render_state(_game_state)
	input_controller.setup(board_view, _game_state)
	_update_status()
	_maybe_trigger_ai()

## ── Move handling ─────────────────────────────────────────────────────────

func _on_move_chosen(move: Move) -> void:
	_apply_and_animate(move)

func _on_ai_move_ready(move: Move) -> void:
	input_controller.set_ai_thinking(false)
	if move != null:
		_apply_and_animate(move)

func _apply_and_animate(move: Move) -> void:
	var result := Rules.apply(_game_state, move)
	if result.error != "":
		push_warning("GameController: illegal move: " + result.error)
		return

	# Animate.
	match move.type:
		Move.Type.PLACE:
			await board_view.animate_place(move.to, move.player)
		Move.Type.MOVE:
			await board_view.animate_slide(move.from, move.to, move.player)
		Move.Type.FLY:
			await board_view.animate_slide(move.from, move.to, move.player)
		Move.Type.CAPTURE:
			await board_view.animate_capture(move.capture)

	if result.mill_formed:
		var mills_at := Mills.mills_containing(result.new_state, move.to)
		if not mills_at.is_empty():
			await board_view.animate_mill(mills_at[0])

	_game_state = result.new_state
	input_controller.update_game_state(_game_state)
	_update_status()

	if result.game_ended:
		_handle_game_over(result.winner)
		return

	_maybe_trigger_ai()

func _maybe_trigger_ai() -> void:
	if mode != Mode.SOLO_AI:
		return
	if _game_state.to_move == human_player:
		return
	if _game_state.phase == GameState.Phase.GAME_OVER:
		return
	input_controller.set_ai_thinking(true)
	ai_worker.request_move(_game_state, ai_difficulty)

## ── UI feedback ───────────────────────────────────────────────────────────

func _update_status() -> void:
	if status_label == null:
		return
	if _game_state.must_capture:
		status_label.text = "Mill! Capture an opponent's pebble"
		_update_piece_counters()
		return
	match _game_state.phase:
		GameState.Phase.PLACEMENT:
			var left := _game_state.pieces_in_hand_for(_game_state.to_move)
			status_label.text = "Place your pebbles (%d left)" % left
		GameState.Phase.MOVEMENT:
			status_label.text = "Move a pebble"
		GameState.Phase.FLYING:
			status_label.text = "Fly a pebble anywhere"
		GameState.Phase.GAME_OVER:
			pass
	_update_piece_counters()

func _update_piece_counters() -> void:
	if player_pieces_label == null or opponent_pieces_label == null:
		return
	var opp := GameState.BLACK if human_player == GameState.WHITE else GameState.WHITE
	var human_count: int
	var opp_count:   int
	if _game_state.phase == GameState.Phase.PLACEMENT:
		# Show pieces remaining in hand during placement.
		human_count = _game_state.pieces_in_hand_for(human_player)
		opp_count   = _game_state.pieces_in_hand_for(opp)
	else:
		# Show pieces still on the board after placement.
		human_count = _game_state.pieces_on_board_for(human_player)
		opp_count   = _game_state.pieces_on_board_for(opp)
	player_pieces_label.text   = "●".repeat(human_count)
	opponent_pieces_label.text = "●".repeat(opp_count)  # handled by _handle_game_over

func _handle_game_over(winner: int) -> void:
	if status_label:
		if winner == GameState.EMPTY:
			status_label.text = "Draw!"
		elif winner == human_player:
			status_label.text = "You win!"
		else:
			status_label.text = "You lose!"
	# TODO: show game_over menu overlay

## ai_worker.gd — Threaded AI worker
##
## Runs AI computation in a background Thread so the Godot UI never blocks.
## The caller connects to the `move_ready` signal and calls `request_move()`.
## If the AI's time budget expires mid-search, the best-so-far move is returned.
##
## Usage:
##   var worker := AIWorker.new()
##   add_child(worker)
##   worker.move_ready.connect(_on_ai_move)
##   worker.request_move(state, AIWorker.Difficulty.HARD)

extends Node

class_name AIWorker

## ── API ───────────────────────────────────────────────────────────────────

enum Difficulty { EASY, MEDIUM, HARD }

## Emitted on the main thread when the AI has chosen a move.
## move may be null if the game is over or no legal moves exist.
signal move_ready(move: Move)

## Request the AI to compute a move for `state` at the given `difficulty`.
## Returns immediately; listens for `move_ready`.
func request_move(state: GameState, difficulty: Difficulty) -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	_state = state.clone()
	_difficulty = difficulty
	_thread = Thread.new()
	_thread.start(_think)

## ── Internal ──────────────────────────────────────────────────────────────

var _thread: Thread = null
var _state: GameState = null
var _difficulty: Difficulty = Difficulty.EASY

func _think() -> void:
	var move: Move = null
	match _difficulty:
		Difficulty.EASY:
			move = EasyAI.choose_move(_state)
		Difficulty.MEDIUM:
			move = MediumAI.choose_move(_state)
		Difficulty.HARD:
			move = HardAI.choose_move(_state)

	# Emit back on main thread.
	call_deferred("_emit_move", move)

func _emit_move(move: Move) -> void:
	move_ready.emit(move)

func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()

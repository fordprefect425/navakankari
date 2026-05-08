## game_state.gd — Immutable game state for Navakankari
##
## No Godot engine imports — pure GDScript value type.
## AI and rules code calls clone() before mutating to preserve history.

class_name GameState

## ── Enums ─────────────────────────────────────────────────────────────────

enum Phase {
	PLACEMENT,  ## Both players placing pieces from hand
	MOVEMENT,   ## All pieces placed; move to adjacent empty point
	FLYING,     ## A player is down to 3 pieces; may fly to any empty point
	GAME_OVER,  ## Terminal state
}

## Player constants
const EMPTY:  int = 0
const WHITE:  int = 1  ## Player 1
const BLACK:  int = 2  ## Player 2

## ── Fields ────────────────────────────────────────────────────────────────

## 24-element array of EMPTY/WHITE/BLACK.
var board: PackedInt32Array

## Current phase (from Phase enum).
var phase: Phase

## Which player's turn it is: WHITE (1) or BLACK (2).
var to_move: int

## Pieces still to be placed from each player's hand.
## .x = white remaining, .y = black remaining.
var pieces_in_hand: Vector2i

## Pieces currently on the board (updated incrementally).
## .x = white on board, .y = black on board.
var pieces_on_board: Vector2i

## True when a mill was just formed and the moving player must
## choose a capture before the turn advances.
var must_capture: bool

## Full move history (Array[Move]). Used for undo and async sync.
var move_history: Array  # Array[Move]

## Number of half-moves (plies) since last capture or mill.
## Used for detecting dead-end draws.
var plies_without_progress: int

## ── Constructor ───────────────────────────────────────────────────────────

## Returns a fresh GameState for the start of a Navakankari game.
static func new_game() -> GameState:
	var s := GameState.new()
	s.board = PackedInt32Array()
	s.board.resize(Board.POINT_COUNT)
	s.board.fill(EMPTY)
	s.phase = Phase.PLACEMENT
	s.to_move = WHITE
	s.pieces_in_hand = Vector2i(9, 9)   # 9 pebbles each
	s.pieces_on_board = Vector2i(0, 0)
	s.must_capture = false
	s.move_history = []
	s.plies_without_progress = 0
	return s

## ── Deep copy ─────────────────────────────────────────────────────────────

## Returns a full deep copy of this state.
## AI calls this before every branch of the search tree.
func clone() -> GameState:
	var c := GameState.new()
	c.board = board.duplicate()
	c.phase = phase
	c.to_move = to_move
	c.pieces_in_hand = pieces_in_hand
	c.pieces_on_board = pieces_on_board
	c.must_capture = must_capture
	# Shallow copy of history is fine for AI (we don't need the history in search)
	c.move_history = move_history.duplicate()
	c.plies_without_progress = plies_without_progress
	return c

## ── Helpers ───────────────────────────────────────────────────────────────

func opponent() -> int:
	return BLACK if to_move == WHITE else WHITE

func pieces_on_board_for(player: int) -> int:
	return pieces_on_board.x if player == WHITE else pieces_on_board.y

func pieces_in_hand_for(player: int) -> int:
	return pieces_in_hand.x if player == WHITE else pieces_in_hand.y

## Total pieces (hand + board) for a player — used for flying-phase trigger.
func total_pieces_for(player: int) -> int:
	return pieces_on_board_for(player) + pieces_in_hand_for(player)

## True when the given player is allowed to fly (total on board == 3 AND no pieces in hand).
func is_flying(player: int) -> bool:
	return pieces_on_board_for(player) == 3 and pieces_in_hand_for(player) == 0

## Zobrist-hash the board for the transposition table.
## Uses a simple multiplicative hash; good enough for AI depth-limited search.
func hash_key() -> int:
	var h: int = 0
	for i in range(Board.POINT_COUNT):
		h = h * 31 + board[i] * (i + 1)
	h = h * 7 + to_move
	h = h * 3 + int(phase)
	return h

## Friendly string for debugging.
func to_string_debug() -> String:
	return "GameState(phase=%s, to_move=%s, hand=%s, board=%s)" % [
		Phase.keys()[phase],
		"WHITE" if to_move == WHITE else "BLACK",
		str(pieces_in_hand),
		str(Array(board))
	]

## hard_ai.gd — Hard AI wrapper
##
## Minimax with iterative deepening, depth cap 8, Zobrist transposition table,
## and mill-threat extension search. Deliberately capped below perfect play
## so the game remains fun. 1-second wall-clock budget per move.
## Target: ~ELO 1500, wins ≥80% vs. Easy AI.

class_name HardAI

const DEPTH := Minimax.MAX_DEPTH_HARD

static func choose_move(state: GameState) -> Move:
	if state.must_capture:
		# Pick the most valuable capture (use EasyAI's heuristic).
		var caps := Legal.legal_captures(state, state.to_move)
		if not caps.is_empty():
			return EasyAI._best_capture(state, caps)
		return null
	return Minimax.best_move(state, DEPTH, state.to_move)

## medium_ai.gd — Medium AI wrapper
##
## Minimax with alpha-beta, depth cap 4, no transposition table.
## Target: ~ELO 1100.

class_name MediumAI

const DEPTH := 4

static func choose_move(state: GameState) -> Move:
	if state.must_capture:
		var caps := Legal.legal_captures(state, state.to_move)
		if not caps.is_empty():
			return caps[randi() % caps.size()]
		return null
	return Minimax.best_move(state, DEPTH, state.to_move)

## eval.gd — Static evaluation function for Navakankari minimax
##
## Score = 100 * (own_pieces - opp_pieces)
##       +  50 * (own_mills - opp_mills)
##       +  20 * (own_potential_mills - opp_potential_mills)
##       +   5 * (own_mobility - opp_mobility)      [movement/flying phase only]
##
## Returns a score from the perspective of `perspective_player`.
## Positive = good for perspective_player. Terminal states return ±INF.

class_name Eval

const INF_SCORE: int = 999999

## ── Main entry point ──────────────────────────────────────────────────────

static func evaluate(state: GameState, perspective_player: int) -> int:
	# Terminal checks.
	if state.phase == GameState.Phase.GAME_OVER:
		return INF_SCORE * (1 if state.to_move != perspective_player else -1)

	var opp := GameState.BLACK if perspective_player == GameState.WHITE else GameState.WHITE

	# Piece counts.
	var own_pieces  := state.pieces_on_board_for(perspective_player) + state.pieces_in_hand_for(perspective_player)
	var opp_pieces  := state.pieces_on_board_for(opp) + state.pieces_in_hand_for(opp)

	# Mills.
	var own_mills := Mills.formed_mill_indices(state, perspective_player).size()
	var opp_mills := Mills.formed_mill_indices(state, opp).size()

	# Potential mills (two-in-a-row with empty third).
	var own_pot := _potential_mills(state, perspective_player)
	var opp_pot := _potential_mills(state, opp)

	# Mobility (only meaningful after placement).
	var own_mob := 0
	var opp_mob := 0
	if state.phase != GameState.Phase.PLACEMENT:
		own_mob = Legal.mobility(state, perspective_player)
		opp_mob = Legal.mobility(state, opp)

	return 100 * (own_pieces - opp_pieces) \
		 +  50 * (own_mills  - opp_mills) \
		 +  20 * (own_pot    - opp_pot) \
		 +   5 * (own_mob    - opp_mob)

## ── Potential mills ───────────────────────────────────────────────────────

## Count lines where `player` has exactly 2 pieces and the third is empty.
static func _potential_mills(state: GameState, player: int) -> int:
	var count := 0
	for mill in Board.MILLS:
		var own_count := 0
		var empty_count := 0
		for p in mill:
			if state.board[p] == player:
				own_count += 1
			elif state.board[p] == GameState.EMPTY:
				empty_count += 1
		if own_count == 2 and empty_count == 1:
			count += 1
	return count

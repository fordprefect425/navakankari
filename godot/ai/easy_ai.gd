## easy_ai.gd — Easy AI for Navakankari
##
## Algorithm: weighted random selection over legal moves.
## Priority (highest first):
##   1. Completes a mill (100 pts)
##   2. Captures an opponent piece (70 pts)
##   3. Blocks opponent's imminent mill (50 pts)
##   4. Corner or cross-point control (10 pts)
##   5. Any other legal move (1 pt)
##
## No lookahead — O(1) per call. Target: wins ≥75% vs. random play.

class_name EasyAI

## Corners and cross-points are strategically valuable.
static var PREFERRED_POINTS: PackedInt32Array = PackedInt32Array([
	1, 4, 7, 9, 10, 11, 12, 13, 14, 16, 19, 22,  # cross connectors
	0, 2, 6, 8, 15, 17, 21, 23                     # corners
])

static func choose_move(state: GameState) -> Move:
	var moves := Legal.legal_moves(state)
	if moves.is_empty():
		return null

	# If must_capture, pick the best capture target.
	if state.must_capture:
		return _best_capture(state, moves)

	# Score each move.
	var best_score := -1
	var best_moves: Array = []

	for m in moves:
		var score := _score_move(state, m)
		if score > best_score:
			best_score = score
			best_moves = [m]
		elif score == best_score:
			best_moves.append(m)

	# Random among equally scored moves.
	return best_moves[randi() % best_moves.size()]

## ── Scoring ──────────────────────────────────────────────────────────────

static func _score_move(state: GameState, move: Move) -> int:
	var s_after := state.clone()
	s_after.board[move.to] = state.to_move
	if move.from >= 0:
		s_after.board[move.from] = GameState.EMPTY

	# 1. Forms a mill?
	if Mills.forms_new_mill(state, s_after, move.to):
		return 100

	# 2. Capture embedded (move submitted with capture in one step)?
	if move.capture >= 0:
		return 70

	# 3. Blocks opponent's imminent mill (opponent can form mill next turn)?
	if _blocks_opponent_mill(state, move):
		return 50

	# 4. Preferred strategic point?
	if PREFERRED_POINTS.has(move.to):
		return 10

	return 1

static func _blocks_opponent_mill(state: GameState, move: Move) -> bool:
	var opponent := GameState.BLACK if state.to_move == GameState.WHITE else GameState.WHITE
	# After our move, check if opponent no longer has an imminent mill at move.to.
	# Simpler heuristic: does the destination break one of opponent's two-in-a-rows?
	for m_idx in Board.mill_indices_for_point(move.to):
		var line: PackedInt32Array = Board.MILLS[m_idx]
		var opp_count := 0
		for p in line:
			if state.board[p] == opponent:
				opp_count += 1
		if opp_count == 2:
			return true  # placing here blocks a potential mill
	return false

## ── Capture selection ─────────────────────────────────────────────────────

static func _best_capture(state: GameState, moves: Array) -> Move:
	# Prefer capturing pieces that are NOT in a mill (guaranteed non-protected).
	# Then prefer corner or cross pieces (harder to reform mills).
	var best: Move = moves[0]
	var best_score := -1
	for m in moves:
		var score := 0
		if not Mills.is_in_mill(state, m.capture, state.opponent()):
			score += 10  # prefer unprotected (shouldn't happen since legal_captures filters)
		if PREFERRED_POINTS.has(m.capture):
			score += 5   # prefer taking from strong positions
		if score > best_score:
			best_score = score
			best = m
	return best

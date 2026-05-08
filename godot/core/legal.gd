## legal.gd — Legal move generator for Navakankari
##
## No Godot engine imports — pure GDScript.
## The top-level entry point is legal_moves(state) which dispatches by phase.

class_name Legal

## ── Public API ────────────────────────────────────────────────────────────

## Returns all legal moves for the current player in `state`.
## When state.must_capture == true, returns only legal capture moves.
## The Move objects have .player set to state.to_move.
static func legal_moves(state: GameState) -> Array:  # Array[Move]
	if state.phase == GameState.Phase.GAME_OVER:
		return []

	if state.must_capture:
		return _legal_captures_as_moves(state)

	match state.phase:
		GameState.Phase.PLACEMENT:
			return legal_placements(state)
		GameState.Phase.MOVEMENT:
			return legal_movements(state)
		GameState.Phase.FLYING:
			return legal_flights(state)

	return []

## ── Placement phase ───────────────────────────────────────────────────────

## Every empty board point is a legal placement destination.
## Returns Array[Move] of Place moves (without capture — capture is decided after).
static func legal_placements(state: GameState) -> Array:  # Array[Move]
	var result: Array = []
	if state.pieces_in_hand_for(state.to_move) == 0:
		return result
	for p in range(Board.POINT_COUNT):
		if state.board[p] == GameState.EMPTY:
			result.append(Move.place(p, state.to_move))
	return result

## ── Movement phase ────────────────────────────────────────────────────────

## Own pieces may slide to an adjacent empty point.
static func legal_movements(state: GameState) -> Array:  # Array[Move]
	var result: Array = []
	for p in range(Board.POINT_COUNT):
		if state.board[p] != state.to_move:
			continue
		for nb in Board.ADJACENCY[p]:
			if state.board[nb] == GameState.EMPTY:
				result.append(Move.slide(p, nb, state.to_move))
	return result

## ── Flying phase ──────────────────────────────────────────────────────────

## Own pieces may fly to any empty point.
static func legal_flights(state: GameState) -> Array:  # Array[Move]
	var result: Array = []
	# Collect empty destinations.
	var empty_pts := PackedInt32Array()
	for p in range(Board.POINT_COUNT):
		if state.board[p] == GameState.EMPTY:
			empty_pts.append(p)
	# Each own piece can fly to any empty destination.
	for p in range(Board.POINT_COUNT):
		if state.board[p] != state.to_move:
			continue
		for dest in empty_pts:
			if dest != p:
				result.append(Move.fly(p, dest, state.to_move))
	return result

## ── Capture phase (after mill formation) ─────────────────────────────────

## Returns all legal captures for the current player (calls Mills module).
## Returned as Move objects of type CAPTURE.
static func legal_captures(state: GameState, capturing_player: int) -> Array:  # Array[Move]
	var result: Array = []
	for pt in Mills.legal_capture_points(state, capturing_player):
		result.append(Move.capture_only(pt, capturing_player))
	return result

## ── Internal: must-capture wrapper ───────────────────────────────────────

static func _legal_captures_as_moves(state: GameState) -> Array:
	return legal_captures(state, state.to_move)

## ── Utility ───────────────────────────────────────────────────────────────

## True when the current player has no legal moves.
## Used for win detection in movement phase.
static func has_no_legal_moves(state: GameState) -> bool:
	return legal_moves(state).is_empty()

## Count of legal moves (for eval function).
static func mobility(state: GameState, player: int) -> int:
	var saved_to_move := state.to_move
	state.to_move = player
	var count := legal_moves(state).size()
	state.to_move = saved_to_move
	return count

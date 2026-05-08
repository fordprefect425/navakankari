## mills.gd — Mill detection for Navakankari
##
## No Godot engine imports — pure GDScript.
##
## Key rules:
##   • A mill is three of the same player's pieces on one of the 16 board lines.
##   • A piece is "in a mill" if it's part of any complete mill line for its owner.
##   • "New mill" = a mill that did NOT exist in the prior state on the exact same line
##     with the exact same pieces. (Reforming is allowed and treated as new for capture.)
##   • A capture is only allowed after a new mill is formed.
##   • Opponent pieces inside a mill are protected UNLESS all opponent pieces are in mills.

class_name Mills

## ── Core detection ─────────────────────────────────────────────────────────

## Returns all mill line indices (into Board.MILLS) that are fully formed by
## `player` in the given state. Each index appears at most once.
static func formed_mill_indices(state: GameState, player: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	for m_idx in range(Board.MILLS.size()):
		var line: PackedInt32Array = Board.MILLS[m_idx]
		if state.board[line[0]] == player \
				and state.board[line[1]] == player \
				and state.board[line[2]] == player:
			result.append(m_idx)
	return result

## Returns all mill lines containing `point` that are currently complete for `player`.
static func mills_containing(state: GameState, point: int) -> Array:
	var result: Array = []  # Array[PackedInt32Array]
	for m_idx in Board.mill_indices_for_point(point):
		var line: PackedInt32Array = Board.MILLS[m_idx]
		if state.board[line[0]] == state.board[point] \
				and state.board[line[1]] == state.board[point] \
				and state.board[line[2]] == state.board[point]:
			result.append(line)
	return result

## True if `point` is part of any complete mill for `player` in `state`.
static func is_in_mill(state: GameState, point: int, player: int) -> bool:
	if state.board[point] != player:
		return false
	for m_idx in Board.mill_indices_for_point(point):
		var line: PackedInt32Array = Board.MILLS[m_idx]
		if state.board[line[0]] == player \
				and state.board[line[1]] == player \
				and state.board[line[2]] == player:
			return true
	return false

## ── New-mill detection ────────────────────────────────────────────────────

## Returns true if a new mill was formed by moving/placing the piece at `moved_point`
## in `state_after`, compared to `state_before`.
##
## "New" means: a mill line that contains `moved_point` is complete in state_after
## but was NOT complete for the same player in state_before.
##
## Edge-case: reforming the exact same mill (same line, same pieces) IS treated as
## new — per default Navakankari rules (mill break + reform = valid capture trigger).
static func forms_new_mill(state_before: GameState, state_after: GameState, moved_point: int) -> bool:
	var player: int = state_after.board[moved_point]
	if player == GameState.EMPTY:
		return false
	# Which mill lines does moved_point sit on?
	for m_idx in Board.mill_indices_for_point(moved_point):
		var line: PackedInt32Array = Board.MILLS[m_idx]
		# Is this line complete in state_after?
		if state_after.board[line[0]] == player \
				and state_after.board[line[1]] == player \
				and state_after.board[line[2]] == player:
			# Was it already complete in state_before? If yes, it's not *new*.
			if state_before.board[line[0]] == player \
					and state_before.board[line[1]] == player \
					and state_before.board[line[2]] == player:
				continue  # existed before — not a new mill on this line
			return true  # newly completed
	return false

## ── Capture legality ─────────────────────────────────────────────────────

## Returns true if the given opponent point is a legal capture target.
## A piece is capturable if it is NOT in a mill —
## UNLESS all opponent pieces are in mills, in which case any may be captured.
static func is_capturable(state: GameState, point: int, capturing_player: int) -> bool:
	var opponent: int = GameState.BLACK if capturing_player == GameState.WHITE else GameState.WHITE
	if state.board[point] != opponent:
		return false
	if not is_in_mill(state, point, opponent):
		return true  # not protected — always capturable
	# Protected — only capturable if ALL opponent pieces are in mills.
	return all_opponent_pieces_in_mills(state, capturing_player)

## True when every opponent piece on the board is part of a mill.
static func all_opponent_pieces_in_mills(state: GameState, capturing_player: int) -> bool:
	var opponent: int = GameState.BLACK if capturing_player == GameState.WHITE else GameState.WHITE
	for p in range(Board.POINT_COUNT):
		if state.board[p] == opponent and not is_in_mill(state, p, opponent):
			return false
	return true

## Returns every legal capture point for `capturing_player` in the current state.
static func legal_capture_points(state: GameState, capturing_player: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	var opponent: int = GameState.BLACK if capturing_player == GameState.WHITE else GameState.WHITE
	var all_in_mills := all_opponent_pieces_in_mills(state, capturing_player)
	for p in range(Board.POINT_COUNT):
		if state.board[p] != opponent:
			continue
		if all_in_mills or not is_in_mill(state, p, opponent):
			result.append(p)
	return result

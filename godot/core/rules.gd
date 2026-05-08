## rules.gd — Move application and win detection for Navakankari
##
## No Godot engine imports — pure GDScript.
## Entry point: Rules.apply(state, move) -> Result
## The returned Result is a value object; the caller gets a new state without mutating the input.

class_name Rules

## ── Result type ───────────────────────────────────────────────────────────

class Result:
	var new_state: GameState
	var mill_formed: bool       ## A new mill was completed this half-move
	var awaiting_capture: bool  ## Player must now choose a capture before turn ends
	var game_ended: bool        ## The game is now over
	var winner: int             ## WHITE, BLACK, or EMPTY (draw / not ended)
	var error: String           ## Non-empty if the move was rejected as illegal

	static func ok(s: GameState, mill: bool, cap: bool, ended: bool, win: int) -> Result:
		var r := Result.new()
		r.new_state = s
		r.mill_formed = mill
		r.awaiting_capture = cap
		r.game_ended = ended
		r.winner = win
		r.error = ""
		return r

	static func err(msg: String) -> Result:
		var r := Result.new()
		r.new_state = null
		r.mill_formed = false
		r.awaiting_capture = false
		r.game_ended = false
		r.winner = GameState.EMPTY
		r.error = msg
		return r

## ── Public API ────────────────────────────────────────────────────────────

## Apply `move` to `state` and return a Result containing the new state.
## The input `state` is never mutated — we clone inside.
static func apply(state: GameState, move: Move) -> Result:
	if state.phase == GameState.Phase.GAME_OVER:
		return Result.err("game is already over")
	if move.player != state.to_move and move.type != Move.Type.CAPTURE:
		return Result.err("wrong player")

	match move.type:
		Move.Type.PLACE:
			return _apply_place(state, move)
		Move.Type.MOVE:
			return _apply_slide(state, move)
		Move.Type.FLY:
			return _apply_fly(state, move)
		Move.Type.CAPTURE:
			return _apply_capture(state, move)

	return Result.err("unknown move type")

## ── Placement ─────────────────────────────────────────────────────────────

static func _apply_place(state: GameState, move: Move) -> Result:
	if state.phase != GameState.Phase.PLACEMENT:
		return Result.err("not in placement phase")
	if state.board[move.to] != GameState.EMPTY:
		return Result.err("destination occupied")
	if state.pieces_in_hand_for(state.to_move) == 0:
		return Result.err("no pieces in hand")

	var s := state.clone()
	var player := s.to_move
	s.board[move.to] = player
	_inc_on_board(s, player)
	_dec_in_hand(s, player)
	s.move_history.append(move)

	var mill := Mills.forms_new_mill(state, s, move.to)
	if mill and move.capture < 0:
		# Mill formed but no capture specified yet — caller must send a capture move.
		s.must_capture = true
		return Result.ok(s, true, true, false, GameState.EMPTY)

	if mill and move.capture >= 0:
		var cap_result := _do_capture(s, move.capture)
		if cap_result != "":
			return Result.err(cap_result)
		s.must_capture = false

	_advance_turn(s)
	_update_phase(s)
	var ended := _check_game_over(s)
	return Result.ok(s, mill, false, ended.game_ended, ended.winner)

## ── Slide (movement phase) ────────────────────────────────────────────────

static func _apply_slide(state: GameState, move: Move) -> Result:
	if state.phase != GameState.Phase.MOVEMENT:
		return Result.err("not in movement phase")
	if state.board[move.from] != state.to_move:
		return Result.err("no own piece at source")
	if state.board[move.to] != GameState.EMPTY:
		return Result.err("destination occupied")
	if not Board.are_adjacent(move.from, move.to):
		return Result.err("destination not adjacent")

	var s := state.clone()
	var player := s.to_move
	s.board[move.from] = GameState.EMPTY
	s.board[move.to] = player
	s.move_history.append(move)

	var mill := Mills.forms_new_mill(state, s, move.to)
	if mill and move.capture < 0:
		s.must_capture = true
		return Result.ok(s, true, true, false, GameState.EMPTY)

	if mill and move.capture >= 0:
		var cap_result := _do_capture(s, move.capture)
		if cap_result != "":
			return Result.err(cap_result)
		s.must_capture = false

	s.plies_without_progress += 1
	_advance_turn(s)
	_update_phase(s)
	var ended := _check_game_over(s)
	return Result.ok(s, mill, false, ended.game_ended, ended.winner)

## ── Fly (flying phase) ────────────────────────────────────────────────────

static func _apply_fly(state: GameState, move: Move) -> Result:
	if state.phase != GameState.Phase.FLYING:
		return Result.err("not in flying phase")
	if state.board[move.from] != state.to_move:
		return Result.err("no own piece at source")
	if state.board[move.to] != GameState.EMPTY:
		return Result.err("destination occupied")
	if move.from == move.to:
		return Result.err("must move to a different point")

	var s := state.clone()
	var player := s.to_move
	s.board[move.from] = GameState.EMPTY
	s.board[move.to] = player
	s.move_history.append(move)

	var mill := Mills.forms_new_mill(state, s, move.to)
	if mill and move.capture < 0:
		s.must_capture = true
		return Result.ok(s, true, true, false, GameState.EMPTY)

	if mill and move.capture >= 0:
		var cap_result := _do_capture(s, move.capture)
		if cap_result != "":
			return Result.err(cap_result)
		s.must_capture = false

	s.plies_without_progress += 1
	_advance_turn(s)
	_update_phase(s)
	var ended := _check_game_over(s)
	return Result.ok(s, mill, false, ended.game_ended, ended.winner)

## ── Capture (standalone, sent after must_capture) ─────────────────────────

static func _apply_capture(state: GameState, move: Move) -> Result:
	if not state.must_capture:
		return Result.err("no mill pending — capture not expected")
	if not Mills.is_capturable(state, move.capture, state.to_move):
		return Result.err("that piece is not a legal capture target")

	var s := state.clone()
	var cap_err := _do_capture(s, move.capture)
	if cap_err != "":
		return Result.err(cap_err)
	s.must_capture = false
	s.plies_without_progress = 0  # capture resets the clock
	s.move_history.append(move)

	_advance_turn(s)
	_update_phase(s)
	var ended := _check_game_over(s)
	return Result.ok(s, false, false, ended.game_ended, ended.winner)

## ── Internal helpers ──────────────────────────────────────────────────────

static func _do_capture(s: GameState, point: int) -> String:
	if s.board[point] == GameState.EMPTY:
		return "capture target is empty"
	if s.board[point] == s.to_move:
		return "cannot capture own piece"
	var opp := s.board[point]
	s.board[point] = GameState.EMPTY
	_dec_on_board(s, opp)
	return ""

static func _advance_turn(s: GameState) -> void:
	s.to_move = GameState.BLACK if s.to_move == GameState.WHITE else GameState.WHITE

static func _inc_on_board(s: GameState, player: int) -> void:
	if player == GameState.WHITE:
		s.pieces_on_board.x += 1
	else:
		s.pieces_on_board.y += 1

static func _dec_on_board(s: GameState, player: int) -> void:
	if player == GameState.WHITE:
		s.pieces_on_board.x -= 1
	else:
		s.pieces_on_board.y -= 1

static func _dec_in_hand(s: GameState, player: int) -> void:
	if player == GameState.WHITE:
		s.pieces_in_hand.x -= 1
	else:
		s.pieces_in_hand.y -= 1

## Phase transitions after each move.
static func _update_phase(s: GameState) -> void:
	# Stay in placement until BOTH players have placed all 9.
	if s.phase == GameState.Phase.PLACEMENT:
		if s.pieces_in_hand == Vector2i(0, 0):
			s.phase = GameState.Phase.MOVEMENT

	# Transition to FLYING when a player drops to exactly 3 pieces.
	# Either or both players could be flying simultaneously.
	if s.phase == GameState.Phase.MOVEMENT:
		var white_fly := s.is_flying(GameState.WHITE)
		var black_fly := s.is_flying(GameState.BLACK)
		if white_fly or black_fly:
			s.phase = GameState.Phase.FLYING

## Win detection — call after phase update.
static func _check_game_over(s: GameState) -> Result:
	# Win condition 1: opponent has fewer than 3 pieces
	# (only meaningful after all pieces placed).
	if s.pieces_in_hand == Vector2i(0, 0):
		if s.pieces_on_board.x < 3:
			return Result.ok(s, false, false, true, GameState.BLACK)
		if s.pieces_on_board.y < 3:
			return Result.ok(s, false, false, true, GameState.WHITE)

	# Win condition 2: current player has no legal moves (movement phase only).
	if s.phase == GameState.Phase.MOVEMENT:
		if Legal.has_no_legal_moves(s):
			# Current player (to_move) is blocked — their opponent wins.
			var winner := GameState.BLACK if s.to_move == GameState.WHITE else GameState.WHITE
			return Result.ok(s, false, false, true, winner)

	# Draw: 50-ply rule (no captures or placements for 50 half-moves).
	if s.plies_without_progress >= 50:
		return Result.ok(s, false, false, true, GameState.EMPTY)

	return Result.ok(s, false, false, false, GameState.EMPTY)

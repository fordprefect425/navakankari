## test_rules.gd — Rules engine tests
##
## Per build plan §3.6: four scripted games to known outcomes.
##   Game 1: White wins by reducing Black to < 3 pieces
##   Game 2: White wins by leaving Black with no legal moves
##   Game 3: Mill formation triggers capture correctly
##   Game 4: Illegal moves are rejected

extends GutTest

## ── Helpers ──────────────────────────────────────────────────────────────

## Apply a move and assert no error.
func _apply_ok(state: GameState, move: Move) -> GameState:
	var result := Rules.apply(state, move)
	assert_eq(result.error, "", "move '%s' should succeed" % move.to_string_debug())
	return result.new_state

## Apply and assert error message contains the expected substring.
func _apply_err(state: GameState, move: Move, expected_fragment: String) -> void:
	var result := Rules.apply(state, move)
	assert_ne(result.error, "", "expected an error for move '%s'" % move.to_string_debug())
	assert_true(result.error.to_lower().contains(expected_fragment.to_lower()),
		"error '%s' should contain '%s'" % [result.error, expected_fragment])

## ── Unit tests: placement ────────────────────────────────────────────────

func test_placement_places_piece() -> void:
	var s := GameState.new_game()
	var s2 := _apply_ok(s, Move.place(0, GameState.WHITE))
	assert_eq(s2.board[0], GameState.WHITE)
	assert_eq(s2.pieces_in_hand.x, 8)
	assert_eq(s2.to_move, GameState.BLACK)

func test_placement_rejects_occupied() -> void:
	var s := GameState.new_game()
	s.board[0] = GameState.BLACK
	_apply_err(s, Move.place(0, GameState.WHITE), "occupied")

func test_placement_transitions_to_movement() -> void:
	# Manually set up state where both have placed all 9.
	var s := GameState.new_game()
	s.pieces_in_hand = Vector2i(1, 0)
	# Fill board with alternating, no mills.
	var whites := [0, 2, 6, 8, 21, 23, 15, 17]  # 8 whites already
	var blacks := [3, 5, 9, 14, 18, 20, 11, 12, 13]  # 9 blacks
	for p in whites: s.board[p] = GameState.WHITE
	for p in blacks: s.board[p] = GameState.BLACK
	s.pieces_on_board = Vector2i(8, 9)
	# Place white's last piece (no mill formed).
	var s2 := _apply_ok(s, Move.place(16, GameState.WHITE))
	assert_eq(s2.phase, GameState.Phase.MOVEMENT,
		"should transition to MOVEMENT after all pieces placed")

## ── Unit tests: movement ─────────────────────────────────────────────────

func test_slide_moves_piece() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.pieces_in_hand = Vector2i(0, 0)
	s.board[0] = GameState.WHITE
	var s2 := _apply_ok(s, Move.slide(0, 1, GameState.WHITE))
	assert_eq(s2.board[0], GameState.EMPTY)
	assert_eq(s2.board[1], GameState.WHITE)
	assert_eq(s2.to_move, GameState.BLACK)

func test_slide_rejects_non_adjacent() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.board[0] = GameState.WHITE
	_apply_err(s, Move.slide(0, 23, GameState.WHITE), "adjacent")

func test_slide_rejects_occupied_destination() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.board[0] = GameState.WHITE
	s.board[1] = GameState.BLACK
	_apply_err(s, Move.slide(0, 1, GameState.WHITE), "occupied")

## ── Unit tests: mill + capture ───────────────────────────────────────────

func test_mill_sets_must_capture() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.pieces_in_hand = Vector2i(0, 0)
	s.board[0] = GameState.WHITE
	s.board[2] = GameState.WHITE
	s.board[3] = GameState.BLACK  # black has a piece to capture
	# Move white piece to 1 → forms mill [0,1,2].
	s.board[5] = GameState.WHITE  # from-piece to move
	var s2_result := Rules.apply(s, Move.slide(5, 1, GameState.WHITE))
	assert_true(s2_result.mill_formed)
	assert_true(s2_result.awaiting_capture)
	assert_true(s2_result.new_state.must_capture)

func test_capture_removes_opponent_piece() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.pieces_in_hand = Vector2i(0, 0)
	s.board[0] = GameState.WHITE
	s.board[1] = GameState.WHITE
	s.board[2] = GameState.WHITE   # mill exists
	s.board[3] = GameState.BLACK
	s.must_capture = true
	s.pieces_on_board = Vector2i(9, 9)
	var s2 := _apply_ok(s, Move.capture_only(3, GameState.WHITE))
	assert_eq(s2.board[3], GameState.EMPTY)
	assert_eq(s2.pieces_on_board.y, 8)
	assert_false(s2.must_capture)

func test_capture_rejects_own_piece() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.board[5] = GameState.WHITE  # own piece
	s.must_capture = true
	_apply_err(s, Move.capture_only(5, GameState.WHITE), "own piece")

## ── Game 1: win by reducing opponent to 2 pieces ─────────────────────────

func test_game1_win_by_attrition() -> void:
	# Set up: White has 5 pieces, Black has 3 on board (hand empty).
	# After white's capture, black drops to 2 → white wins.
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.pieces_in_hand = Vector2i(0, 0)
	s.pieces_on_board = Vector2i(5, 3)
	# Black pieces: 21, 22, 23 — mill [21,22,23].
	s.board[21] = GameState.BLACK
	s.board[22] = GameState.BLACK
	s.board[23] = GameState.BLACK
	# White pieces scattered (no mill, so black's mill is complete but white to capture):
	s.board[0]  = GameState.WHITE
	s.board[3]  = GameState.WHITE
	s.board[6]  = GameState.WHITE
	s.board[8]  = GameState.WHITE
	s.board[15] = GameState.WHITE
	s.must_capture = true  # White just formed a mill off-board
	# White captures the exposed black at 23 (all black in mills — any capturable).
	var result := Rules.apply(s, Move.capture_only(23, GameState.WHITE))
	assert_false(result.error != "", "capture should succeed: " + result.error)
	assert_true(result.game_ended, "game should end after black drops to 2")
	assert_eq(result.winner, GameState.WHITE)

## ── Game 2: win by leaving opponent no moves ──────────────────────────────

func test_game2_win_by_blocking() -> void:
	# White to move; Black has pieces at 1, 0, 9, 21 — all Black's
	# neighbors are occupied by White. Black to move has 0 legal moves → White wins.
	# Set up state where BLACK is to move and has no moves.
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.pieces_in_hand = Vector2i(0, 0)
	s.to_move = GameState.BLACK

	# Black single piece at point 7 (neighbors: 4, 6, 8).
	s.board[7] = GameState.BLACK
	# Block all neighbors with white:
	s.board[4] = GameState.WHITE
	s.board[6] = GameState.WHITE
	s.board[8] = GameState.WHITE
	s.pieces_on_board = Vector2i(3, 1)

	# Trigger win check by applying a harmless white "slide" in a previous turn.
	# Actually, just call _check_game_over via a dummy slide into the current state.
	# Easiest: make White apply a slide that doesn't change blocking, then check result.
	# White at 0, slide to 9 (adjacent): after the move it's Black's turn → no moves → White wins.
	s.board[0] = GameState.WHITE
	s.board[9] = GameState.EMPTY
	s.to_move = GameState.WHITE

	var result := Rules.apply(s, Move.slide(0, 9, GameState.WHITE))
	assert_eq(result.error, "")
	assert_true(result.game_ended, "game should end when black has no moves")
	assert_eq(result.winner, GameState.WHITE)

## ── Game 3: flying phase transitions ─────────────────────────────────────

func test_game3_flying_phase_triggered() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.pieces_in_hand = Vector2i(0, 0)
	# White has 4 pieces; after a capture below they'll have 3 → flying.
	s.board[0]  = GameState.WHITE
	s.board[2]  = GameState.WHITE
	s.board[21] = GameState.WHITE
	s.board[23] = GameState.WHITE
	s.board[9]  = GameState.BLACK  # will be captured
	s.pieces_on_board = Vector2i(4, 1)
	s.must_capture = true
	# Capture black at 9 → white on board = 4 (not 3 yet).
	var r1 := Rules.apply(s, Move.capture_only(9, GameState.WHITE))
	assert_eq(r1.error, "")
	# White still has 4 → movement phase, not flying yet. (Need one more cap.)
	# Now simulate black capturing a white piece by making a state where white = 3.
	var s2 := r1.new_state.clone()
	s2.to_move = GameState.WHITE
	s2.board[0] = GameState.EMPTY
	s2.pieces_on_board.x -= 1   # white now has 3
	s2.phase = GameState.Phase.MOVEMENT
	# Apply any valid slide as white to trigger phase re-evaluation.
	# Actually just call _update_phase via apply:
	s2.board[22] = GameState.WHITE  # extra piece for a slide
	s2.board[23] = GameState.EMPTY
	s2.pieces_on_board.x += 1  # keep count right
	var r2 := Rules.apply(s2, Move.slide(22, 23, GameState.WHITE))
	assert_eq(r2.error, "")
	# White has 3 on board → should be FLYING now.
	assert_eq(r2.new_state.phase, GameState.Phase.FLYING,
		"phase should be FLYING when white has 3 pieces")

## ── Illegal move rejections ──────────────────────────────────────────────

func test_wrong_player_rejected() -> void:
	var s := GameState.new_game()
	_apply_err(s, Move.place(0, GameState.BLACK), "wrong player")

func test_capture_without_must_capture_rejected() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.board[3] = GameState.BLACK
	s.must_capture = false
	_apply_err(s, Move.capture_only(3, GameState.WHITE), "no mill pending")

func test_game_over_state_rejects_moves() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.GAME_OVER
	_apply_err(s, Move.place(0, GameState.WHITE), "already over")

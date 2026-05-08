## test_legal.gd — Legal move generator tests
##
## Per build plan §3.5: contrived states with known move counts.

extends GutTest

## ── Helpers ──────────────────────────────────────────────────────────────

func _make_movement_state(white_pts: PackedInt32Array, black_pts: PackedInt32Array) -> GameState:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.pieces_in_hand = Vector2i(0, 0)
	for p in white_pts:
		s.board[p] = GameState.WHITE
	for p in black_pts:
		s.board[p] = GameState.BLACK
	s.pieces_on_board = Vector2i(white_pts.size(), black_pts.size())
	return s

## ── Placement phase ──────────────────────────────────────────────────────

func test_placement_all_24_empty_board() -> void:
	var s := GameState.new_game()
	var moves := Legal.legal_placements(s)
	assert_eq(moves.size(), 24, "all 24 points available for first placement")

func test_placement_decreases_with_occupied_points() -> void:
	var s := GameState.new_game()
	s.board[0] = GameState.WHITE
	s.board[1] = GameState.BLACK
	s.pieces_in_hand = Vector2i(8, 9)  # white placed 1 already
	var moves := Legal.legal_placements(s)
	assert_eq(moves.size(), 22, "22 points remain after 2 occupied")

func test_placement_zero_when_no_hand_pieces() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.PLACEMENT
	s.pieces_in_hand = Vector2i(0, 9)
	var moves := Legal.legal_placements(s)
	assert_eq(moves.size(), 0, "no placement moves when hand is empty")

func test_placement_moves_are_type_place() -> void:
	var s := GameState.new_game()
	for m in Legal.legal_placements(s):
		assert_eq(m.type, Move.Type.PLACE)

## ── Movement phase ───────────────────────────────────────────────────────

func test_movement_piece_at_corner_has_2_neighbors() -> void:
	# Point 0 has neighbors [1, 9] — both empty → 2 legal moves.
	var s := _make_movement_state(PackedInt32Array([0]), PackedInt32Array())
	var moves := Legal.legal_movements(s)
	assert_eq(moves.size(), 2, "corner piece at 0 has exactly 2 movement options")

func test_movement_piece_at_cross_has_4_neighbors() -> void:
	# Point 4 (top-mid cross) has neighbors [1,3,5,7] — all empty → 4 legal moves.
	var s := _make_movement_state(PackedInt32Array([4]), PackedInt32Array())
	var moves := Legal.legal_movements(s)
	assert_eq(moves.size(), 4, "cross point 4 has 4 movement options")

func test_movement_blocked_by_own_piece() -> void:
	# White at 0 and 1 — 0 can only go to 9 (1 is blocked by own piece).
	var s := _make_movement_state(PackedInt32Array([0, 1]), PackedInt32Array())
	# From 0: neighbor 1 (blocked), neighbor 9 (open) = 1 move.
	# From 1: neighbor 0 (blocked), neighbor 2 (open), neighbor 4 (open) = 2 moves.
	var moves := Legal.legal_movements(s)
	assert_eq(moves.size(), 3)

func test_movement_blocked_by_opponent_piece() -> void:
	# White at 1; Black at 0, 2, 4 — all white's neighbors occupied → 0 moves.
	var s := _make_movement_state(PackedInt32Array([1]), PackedInt32Array([0, 2, 4]))
	var moves := Legal.legal_movements(s)
	assert_eq(moves.size(), 0, "completely surrounded white has 0 moves")

func test_movement_moves_are_type_move() -> void:
	var s := _make_movement_state(PackedInt32Array([0]), PackedInt32Array())
	for m in Legal.legal_movements(s):
		assert_eq(m.type, Move.Type.MOVE)

## ── Flying phase ─────────────────────────────────────────────────────────

func test_flying_3_pieces_21_empty_gives_3x21_moves() -> void:
	# 3 white pieces, 0 black, 21 empty points → 3 × 21 = 63 fly moves.
	var s := _make_movement_state(PackedInt32Array([0, 1, 2]), PackedInt32Array())
	s.phase = GameState.Phase.FLYING
	s.pieces_on_board = Vector2i(3, 0)
	var moves := Legal.legal_flights(s)
	# 21 empty destinations for each of 3 pieces.
	assert_eq(moves.size(), 3 * 21)

func test_flying_moves_are_type_fly() -> void:
	var s := _make_movement_state(PackedInt32Array([0, 1, 2]), PackedInt32Array())
	s.phase = GameState.Phase.FLYING
	for m in Legal.legal_flights(s):
		assert_eq(m.type, Move.Type.FLY)

func test_flying_cannot_fly_to_own_point() -> void:
	var s := _make_movement_state(PackedInt32Array([0, 1, 2]), PackedInt32Array())
	s.phase = GameState.Phase.FLYING
	for m in Legal.legal_flights(s):
		assert_true(m.from != m.to, "fly from != to")
		assert_eq(s.board[m.to], GameState.EMPTY, "fly destination is empty")

## ── Capture ──────────────────────────────────────────────────────────────

func test_legal_captures_excludes_protected() -> void:
	# Black mill at [0,1,2], unprotected black at 23.
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.board[0] = GameState.BLACK
	s.board[1] = GameState.BLACK
	s.board[2] = GameState.BLACK
	s.board[23] = GameState.BLACK
	var caps := Legal.legal_captures(s, GameState.WHITE)
	assert_eq(caps.size(), 1)
	assert_eq(caps[0].capture, 23)

## ── has_no_legal_moves ────────────────────────────────────────────────────

func test_has_no_legal_moves_when_surrounded() -> void:
	var s := _make_movement_state(PackedInt32Array([1]), PackedInt32Array([0, 2, 4]))
	assert_true(Legal.has_no_legal_moves(s))

func test_has_legal_moves_when_free() -> void:
	var s := _make_movement_state(PackedInt32Array([0]), PackedInt32Array())
	assert_false(Legal.has_no_legal_moves(s))

## ── legal_moves dispatch ─────────────────────────────────────────────────

func test_legal_moves_dispatches_by_phase() -> void:
	var s1 := GameState.new_game()  # PLACEMENT
	assert_eq(Legal.legal_moves(s1).size(), 24)

	var s2 := _make_movement_state(PackedInt32Array([0]), PackedInt32Array())
	assert_eq(Legal.legal_moves(s2).size(), 2)  # MOVEMENT from corner

	var s3 := _make_movement_state(PackedInt32Array([0, 1, 2]), PackedInt32Array())
	s3.phase = GameState.Phase.FLYING
	assert_eq(Legal.legal_moves(s3).size(), 3 * 21)

func test_legal_moves_game_over_returns_empty() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.GAME_OVER
	assert_eq(Legal.legal_moves(s).size(), 0)

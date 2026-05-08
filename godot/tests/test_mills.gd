## test_mills.gd — Mill detection tests
##
## Per build plan §3.4:
##   ✓ All 16 mill lines detected correctly
##   ✓ forms_new_mill() detects new mill after a move
##   ✓ Reform-same-mill edge case
##   ✓ is_in_mill() correctly identifies protected pieces
##   ✓ Capture legality (all in mills → all capturable)

extends GutTest

## ── Helpers ──────────────────────────────────────────────────────────────

func _state_with_mill(mill_idx: int, player: int) -> GameState:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.pieces_in_hand = Vector2i(0, 0)
	var line: PackedInt32Array = Board.MILLS[mill_idx]
	for p in line:
		s.board[p] = player
	return s

## ── Tests: formed_mill_indices ───────────────────────────────────────────

func test_all_16_mills_detected() -> void:
	for i in range(16):
		var s := _state_with_mill(i, GameState.WHITE)
		var found := Mills.formed_mill_indices(s, GameState.WHITE)
		assert_true(found.has(i),
			"mill line %d detected when all 3 pieces placed" % i)

func test_no_mill_on_empty_board() -> void:
	var s := GameState.new_game()
	var found := Mills.formed_mill_indices(s, GameState.WHITE)
	assert_eq(found.size(), 0)

func test_incomplete_mill_not_detected() -> void:
	var s := GameState.new_game()
	s.board[0] = GameState.WHITE
	s.board[1] = GameState.WHITE
	# Point 2 empty — mill [0,1,2] is NOT complete.
	var found := Mills.formed_mill_indices(s, GameState.WHITE)
	assert_false(found.has(0), "incomplete mill line 0 not detected")

## ── Tests: mills_containing ──────────────────────────────────────────────

func test_mills_containing_returns_correct_lines() -> void:
	# Set mill [0,1,2] (line index 0) for WHITE.
	var s := GameState.new_game()
	s.board[0] = GameState.WHITE
	s.board[1] = GameState.WHITE
	s.board[2] = GameState.WHITE
	var m := Mills.mills_containing(s, 1)  # point 1 is in mill [0,1,2] and [1,4,7]
	# Only [0,1,2] is complete here.
	assert_eq(m.size(), 1)
	assert_eq(m[0][0], 0)
	assert_eq(m[0][1], 1)
	assert_eq(m[0][2], 2)

## ── Tests: forms_new_mill ────────────────────────────────────────────────

func test_forms_new_mill_on_placement() -> void:
	var before := GameState.new_game()
	before.board[0] = GameState.WHITE
	before.board[1] = GameState.WHITE
	# before: point 2 empty — no mill.
	var after := before.clone()
	after.board[2] = GameState.WHITE
	assert_true(Mills.forms_new_mill(before, after, 2),
		"placing point 2 completes mill [0,1,2]")

func test_no_new_mill_when_incomplete() -> void:
	var before := GameState.new_game()
	before.board[0] = GameState.WHITE
	var after := before.clone()
	after.board[1] = GameState.WHITE
	assert_false(Mills.forms_new_mill(before, after, 1),
		"only 2 in a row — no mill yet")

func test_forms_new_mill_on_move() -> void:
	# Before: WHITE at 3, 4, 10 (no mill). Move 10 → 11: completes [9,10,11]? No.
	# Try: WHITE at 9, 10; move from elsewhere to 11 to form [9,10,11].
	var before := GameState.new_game()
	before.board[9]  = GameState.WHITE
	before.board[10] = GameState.WHITE
	before.board[6]  = GameState.WHITE  # piece that will move to 11
	var after := before.clone()
	after.board[6] = GameState.EMPTY
	after.board[11] = GameState.WHITE
	assert_true(Mills.forms_new_mill(before, after, 11),
		"moving to 11 completes mill [9,10,11]")

func test_reform_same_mill_counts_as_new() -> void:
	# Mill [0,1,2] exists in both before and after — but after, the piece at 1
	# briefly moved away and came back (break + reform). Treat as new.
	var before := GameState.new_game()
	before.board[0] = GameState.WHITE
	before.board[1] = GameState.WHITE
	before.board[2] = GameState.WHITE  # mill exists in before

	# After: piece at 4 moved to reform. We simulate "before" without 1:
	var state_broken := before.clone()
	state_broken.board[1] = GameState.EMPTY
	# Now reform:
	var state_reformed := state_broken.clone()
	state_reformed.board[1] = GameState.WHITE
	# Mill existed before state_broken, but state_broken is the "before" we compare.
	assert_true(Mills.forms_new_mill(state_broken, state_reformed, 1),
		"reforming a mill after breaking it is treated as new")

func test_no_new_mill_if_line_already_complete() -> void:
	# If the same mill was already there before the move, it's not new.
	var before := GameState.new_game()
	before.board[0] = GameState.WHITE
	before.board[1] = GameState.WHITE
	before.board[2] = GameState.WHITE  # mill [0,1,2] already complete
	# Move 9 → 3: doesn't affect mill [0,1,2].
	var after := before.clone()
	after.board[9] = GameState.EMPTY
	after.board[3] = GameState.WHITE
	assert_false(Mills.forms_new_mill(before, after, 3),
		"moving a non-mill piece doesn't retroactively form a new mill at [0,1,2]")

## ── Tests: is_in_mill ───────────────────────────────────────────────────

func test_is_in_mill_true() -> void:
	var s := GameState.new_game()
	s.board[0] = GameState.WHITE
	s.board[1] = GameState.WHITE
	s.board[2] = GameState.WHITE
	assert_true(Mills.is_in_mill(s, 0, GameState.WHITE))
	assert_true(Mills.is_in_mill(s, 1, GameState.WHITE))
	assert_true(Mills.is_in_mill(s, 2, GameState.WHITE))

func test_is_in_mill_false_for_opponent() -> void:
	var s := GameState.new_game()
	s.board[0] = GameState.WHITE
	s.board[1] = GameState.WHITE
	s.board[2] = GameState.WHITE
	# BLACK has nothing — not in mill.
	assert_false(Mills.is_in_mill(s, 0, GameState.BLACK))

## ── Tests: capture legality ──────────────────────────────────────────────

func test_protected_piece_not_capturable() -> void:
	var s := GameState.new_game()
	# Black mill at [0,1,2].
	s.board[0] = GameState.BLACK
	s.board[1] = GameState.BLACK
	s.board[2] = GameState.BLACK
	# Black also has a non-mill piece.
	s.board[23] = GameState.BLACK
	# White tries to capture point 1 (in black's mill).
	assert_false(Mills.is_capturable(s, 1, GameState.WHITE),
		"piece inside opponent mill is not capturable when other pieces exist outside")

func test_unprotected_piece_capturable() -> void:
	var s := GameState.new_game()
	s.board[0] = GameState.BLACK
	s.board[1] = GameState.BLACK
	s.board[2] = GameState.BLACK
	s.board[23] = GameState.BLACK  # NOT in a mill
	assert_true(Mills.is_capturable(s, 23, GameState.WHITE))

func test_all_in_mills_any_capturable() -> void:
	var s := GameState.new_game()
	# Black's only pieces are in two mills: [0,1,2] and [21,22,23].
	for p in [0, 1, 2, 21, 22, 23]:
		s.board[p] = GameState.BLACK
	# All black pieces are in mills — so any may be captured.
	assert_true(Mills.is_capturable(s, 0, GameState.WHITE))
	assert_true(Mills.is_capturable(s, 22, GameState.WHITE))

func test_legal_capture_points_excludes_protected() -> void:
	var s := GameState.new_game()
	# Black mill at [0,1,2], plus unprotected black at 23.
	s.board[0] = GameState.BLACK
	s.board[1] = GameState.BLACK
	s.board[2] = GameState.BLACK
	s.board[23] = GameState.BLACK
	var caps := Mills.legal_capture_points(s, GameState.WHITE)
	assert_true(caps.has(23))
	assert_false(caps.has(0))
	assert_false(caps.has(1))
	assert_false(caps.has(2))

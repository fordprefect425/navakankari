## test_state.gd — GameState construction and clone() tests

extends GutTest

func test_new_game_board_is_empty() -> void:
	var s := GameState.new_game()
	for i in range(Board.POINT_COUNT):
		assert_eq(s.board[i], GameState.EMPTY,
			"point %d is empty at game start" % i)

func test_new_game_phase_is_placement() -> void:
	var s := GameState.new_game()
	assert_eq(s.phase, GameState.Phase.PLACEMENT)

func test_new_game_white_moves_first() -> void:
	var s := GameState.new_game()
	assert_eq(s.to_move, GameState.WHITE)

func test_new_game_pieces_in_hand() -> void:
	var s := GameState.new_game()
	assert_eq(s.pieces_in_hand, Vector2i(9, 9))

func test_new_game_pieces_on_board() -> void:
	var s := GameState.new_game()
	assert_eq(s.pieces_on_board, Vector2i(0, 0))

func test_new_game_no_must_capture() -> void:
	var s := GameState.new_game()
	assert_false(s.must_capture)

func test_new_game_empty_history() -> void:
	var s := GameState.new_game()
	assert_eq(s.move_history.size(), 0)

func test_clone_is_independent() -> void:
	var s := GameState.new_game()
	var c := s.clone()
	# Mutate the clone's board and verify original is unchanged.
	c.board[0] = GameState.WHITE
	assert_eq(s.board[0], GameState.EMPTY,
		"original board unaffected after cloning")

func test_clone_copies_all_fields() -> void:
	var s := GameState.new_game()
	s.phase = GameState.Phase.MOVEMENT
	s.to_move = GameState.BLACK
	s.pieces_in_hand = Vector2i(0, 0)
	s.pieces_on_board = Vector2i(9, 9)
	s.must_capture = true
	s.plies_without_progress = 5
	var c := s.clone()
	assert_eq(c.phase, s.phase)
	assert_eq(c.to_move, s.to_move)
	assert_eq(c.pieces_in_hand, s.pieces_in_hand)
	assert_eq(c.pieces_on_board, s.pieces_on_board)
	assert_eq(c.must_capture, s.must_capture)
	assert_eq(c.plies_without_progress, s.plies_without_progress)

func test_opponent_helper() -> void:
	var s := GameState.new_game()
	assert_eq(s.opponent(), GameState.BLACK)
	s.to_move = GameState.BLACK
	assert_eq(s.opponent(), GameState.WHITE)

func test_is_flying_false_initially() -> void:
	var s := GameState.new_game()
	assert_false(s.is_flying(GameState.WHITE))
	assert_false(s.is_flying(GameState.BLACK))

func test_is_flying_true_at_3_pieces() -> void:
	var s := GameState.new_game()
	s.pieces_in_hand = Vector2i(0, 0)
	s.pieces_on_board = Vector2i(3, 5)
	assert_true(s.is_flying(GameState.WHITE))
	assert_false(s.is_flying(GameState.BLACK))

func test_hash_key_differs_by_board_state() -> void:
	var s1 := GameState.new_game()
	var s2 := GameState.new_game()
	s2.board[0] = GameState.WHITE
	assert_ne(s1.hash_key(), s2.hash_key(),
		"different board positions produce different hash keys")

func test_hash_key_differs_by_player() -> void:
	var s1 := GameState.new_game()
	var s2 := s1.clone()
	s2.to_move = GameState.BLACK
	assert_ne(s1.hash_key(), s2.hash_key(),
		"different to_move produces different hash keys")

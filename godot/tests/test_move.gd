## test_move.gd — Move type and JSON round-trip tests

extends GutTest

func _round_trip(m: Move) -> Move:
	return Move.from_json(m.to_json())

func test_place_fields() -> void:
	var m := Move.place(5, GameState.WHITE)
	assert_eq(m.type, Move.Type.PLACE)
	assert_eq(m.from, -1)
	assert_eq(m.to, 5)
	assert_eq(m.capture, -1)
	assert_eq(m.player, GameState.WHITE)

func test_slide_fields() -> void:
	var m := Move.slide(3, 4, GameState.BLACK)
	assert_eq(m.type, Move.Type.MOVE)
	assert_eq(m.from, 3)
	assert_eq(m.to, 4)
	assert_eq(m.capture, -1)

func test_fly_fields() -> void:
	var m := Move.fly(7, 22, GameState.WHITE)
	assert_eq(m.type, Move.Type.FLY)
	assert_eq(m.from, 7)
	assert_eq(m.to, 22)

func test_capture_field_included() -> void:
	var m := Move.place(1, GameState.WHITE, 21)
	assert_eq(m.capture, 21)

func test_place_round_trip() -> void:
	var m := Move.place(7, GameState.WHITE)
	var r := _round_trip(m)
	assert_true(m.equals(r), "Place round-trips cleanly")
	assert_eq(r.player, GameState.WHITE)

func test_move_round_trip() -> void:
	var m := Move.slide(10, 9, GameState.BLACK, 3)
	var r := _round_trip(m)
	assert_true(m.equals(r), "Move round-trips cleanly")
	assert_eq(r.capture, 3)

func test_fly_round_trip() -> void:
	var m := Move.fly(6, 23, GameState.WHITE)
	var r := _round_trip(m)
	assert_true(m.equals(r), "Fly round-trips cleanly")

func test_capture_only_round_trip() -> void:
	var m := Move.capture_only(14, GameState.BLACK)
	var r := _round_trip(m)
	assert_true(m.equals(r), "Capture-only round-trips cleanly")

func test_json_has_no_from_for_place() -> void:
	var m := Move.place(3, GameState.WHITE)
	var d := m.to_json()
	assert_false(d.has("from"), "PLACE json omits 'from' key")

func test_json_has_from_for_move() -> void:
	var m := Move.slide(0, 1, GameState.WHITE)
	var d := m.to_json()
	assert_true(d.has("from"), "MOVE json includes 'from' key")
	assert_eq(d["from"], 0)

func test_json_omits_capture_when_absent() -> void:
	var m := Move.slide(1, 2, GameState.WHITE)
	var d := m.to_json()
	assert_false(d.has("capture"), "json omits 'capture' when -1")

func test_json_includes_capture_when_present() -> void:
	var m := Move.slide(1, 4, GameState.BLACK, 7)
	var d := m.to_json()
	assert_true(d.has("capture"))
	assert_eq(d["capture"], 7)

func test_equality() -> void:
	var a := Move.slide(1, 4, GameState.WHITE)
	var b := Move.slide(1, 4, GameState.BLACK)  # player differs — equals ignores player
	assert_true(a.equals(b), "equals() ignores player field")

func test_inequality() -> void:
	var a := Move.slide(1, 4, GameState.WHITE)
	var b := Move.slide(4, 1, GameState.WHITE)
	assert_false(a.equals(b))

func test_type_string_in_json() -> void:
	assert_eq(Move.place(0).to_json()["type"], "place")
	assert_eq(Move.slide(0, 1).to_json()["type"], "move")
	assert_eq(Move.fly(0, 23).to_json()["type"], "fly")
	assert_eq(Move.capture_only(5).to_json()["type"], "capture")

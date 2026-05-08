## board_view.gd — Visual board renderer for Navakankari
##
## Draws three concentric squares + cross connectors as Line2D children.
## A dedicated _PebbleLayer child (added last) renders all dots, pebbles and
## rings via its own _draw() override — this guarantees pebbles sit on top of
## the board lines in the draw order.
##
## Signals:
##   point_tapped(point_index: int)  — emitted when a touch target is hit

extends Node2D

class_name BoardView

## Emitted when the player taps one of the 24 board points.
signal point_tapped(point_index: int)

## ── Constants ─────────────────────────────────────────────────────────────

const TOUCH_SIZE  := 64.0
const BOARD_SIZE  := 900.0
const LINE_WIDTH  := 4.0

const LINE_COLOR  := Color(0.60, 0.37, 0.10)   ## warm terracotta lines — nudged for ≥3:1 headroom
const DOT_COLOR   := Color(0.83, 0.57, 0.12)   ## amber empty-point dot
const DOT_RADIUS  := 9.0
const SEL_COLOR   := Color(0.95, 0.78, 0.15)   ## gold — selected ring
const LEGAL_COLOR := Color(0.30, 0.80, 0.45)   ## green — legal-move ring

## Pebble fill colours.
## WHITE_COL: ivory.  BLACK_COL: raised so pebble body meets WCAG 1.4.11 ≥3:1
## against the dark wood background (computed ~3.3:1 at this value).
const WHITE_COL := Color(0.95, 0.92, 0.85)
const BLACK_COL := Color(0.78, 0.14, 0.07)

## Pebble rim ring colours (always drawn to anchor piece against the board).
const WHITE_RIM := Color(0.55, 0.45, 0.20, 0.80)
const BLACK_RIM := Color(0.90, 0.35, 0.10, 0.90)

## ── Canonical point positions (normalised 0..1, then scaled) ─────────────
const NORM_POSITIONS: Array = [
	Vector2(0.0, 0.0),      # 0
	Vector2(0.5, 0.0),      # 1
	Vector2(1.0, 0.0),      # 2
	Vector2(1.0/6, 1.0/6),  # 3
	Vector2(0.5, 1.0/6),    # 4
	Vector2(5.0/6, 1.0/6),  # 5
	Vector2(2.0/6, 2.0/6),  # 6
	Vector2(0.5, 2.0/6),    # 7
	Vector2(4.0/6, 2.0/6),  # 8
	Vector2(0.0, 0.5),      # 9
	Vector2(1.0/6, 0.5),    # 10
	Vector2(2.0/6, 0.5),    # 11
	Vector2(4.0/6, 0.5),    # 12
	Vector2(5.0/6, 0.5),    # 13
	Vector2(1.0, 0.5),      # 14
	Vector2(2.0/6, 4.0/6),  # 15
	Vector2(0.5, 4.0/6),    # 16
	Vector2(4.0/6, 4.0/6),  # 17
	Vector2(1.0/6, 5.0/6),  # 18
	Vector2(0.5, 5.0/6),    # 19
	Vector2(5.0/6, 5.0/6),  # 20
	Vector2(0.0, 1.0),      # 21
	Vector2(0.5, 1.0),      # 22
	Vector2(1.0, 1.0),      # 23
]

## ── Inner draw layer ──────────────────────────────────────────────────────
## Added as the LAST child of BoardView so its _draw() runs after all Line2D
## children — pebbles are always rendered on top of the board lines.

class _PebbleLayer extends Node2D:
	var board: BoardView = null

	func _draw() -> void:
		if board == null or board._point_positions.is_empty():
			return

		for i in range(Board.POINT_COUNT):
			var p:  Vector2 = board._point_positions[i]
			var occ: int    = board._draw_board[i]    if board._draw_board.size()    > i else 0
			var sc:  float  = board._point_scales[i]  if board._point_scales.size()  > i else 1.0

			if occ == GameState.EMPTY:
				draw_circle(p, BoardView.DOT_RADIUS, BoardView.DOT_COLOR)
			else:
				var base_col: Color = BoardView.WHITE_COL if occ == GameState.WHITE \
						else BoardView.BLACK_COL
				if board._flash_colors.has(i):
					base_col = board._flash_colors[i]
				var r := BoardView.DOT_RADIUS * 2.4 * sc
				if r > 0.5:
					draw_circle(p, r, base_col)
					# Rim ring — always drawn so both piece colours read clearly.
					var rim: Color = BoardView.WHITE_RIM if occ == GameState.WHITE \
							else BoardView.BLACK_RIM
					draw_arc(p, r, 0.0, TAU, 32, rim, BoardView.DOT_RADIUS * 0.35)

			# Legal destination ring (green).
			if board._highlighted_points.has(i):
				draw_arc(p, BoardView.DOT_RADIUS * 2.8, 0.0, TAU, 32,
					Color(BoardView.LEGAL_COLOR, 0.85), 3.0)
				draw_circle(p, BoardView.DOT_RADIUS * 2.8,
					Color(BoardView.LEGAL_COLOR, 0.18))

			# Selected pebble ring (gold).
			if i == board._selected_point:
				draw_arc(p, BoardView.DOT_RADIUS * 3.2, 0.0, TAU, 32,
					Color(BoardView.SEL_COLOR, 0.95), 4.0)
				draw_circle(p, BoardView.DOT_RADIUS * 3.2,
					Color(BoardView.SEL_COLOR, 0.12))

		# Sliding phantom pebble drawn on top of everything.
		if board._slide_active:
			var col: Color = BoardView.WHITE_COL if board._slide_player == GameState.WHITE \
					else BoardView.BLACK_COL
			var rim: Color = BoardView.WHITE_RIM if board._slide_player == GameState.WHITE \
					else BoardView.BLACK_RIM
			var r := BoardView.DOT_RADIUS * 2.4
			draw_circle(board._slide_pos, r, col)
			draw_arc(board._slide_pos, r, 0.0, TAU, 32, rim, BoardView.DOT_RADIUS * 0.35)

## ── State ─────────────────────────────────────────────────────────────────

var _point_positions:  Array[Vector2] = []
var _touch_areas:      Array[Area2D]  = []
var _highlight_tweens: Array[Tween]   = []
var _pebble_layer:     _PebbleLayer   = null   ## the top-of-stack draw node

var _draw_board:   Array[int]   = []    ## occupancy per point (0/1/2)
var _point_scales: Array[float] = []    ## scale per point for pop animations

var _highlighted_points: PackedInt32Array = PackedInt32Array()
var _selected_point: int = -1

## Sliding animation state.
var _slide_active := false
var _slide_pos    := Vector2.ZERO
var _slide_player := 0

## Per-point flash colour override (mill flash / capture fade).
var _flash_colors: Dictionary = {}

## ── Setup ─────────────────────────────────────────────────────────────────

func _ready() -> void:
	await get_tree().process_frame
	_compute_positions()
	_draw_board_lines()
	_create_touch_targets()

func _compute_positions() -> void:
	_point_positions.resize(Board.POINT_COUNT)
	var parent_size := Vector2(1080, 1080)
	var p := get_parent()
	if p is Control:
		parent_size = (p as Control).size
		if parent_size == Vector2.ZERO:
			parent_size = Vector2(1080, 1080)
	var margin := (parent_size - Vector2(BOARD_SIZE, BOARD_SIZE)) * 0.5
	for i in range(Board.POINT_COUNT):
		_point_positions[i] = (NORM_POSITIONS[i] as Vector2) * BOARD_SIZE + margin

	_draw_board.resize(Board.POINT_COUNT)
	for i in range(Board.POINT_COUNT):
		_draw_board[i] = 0
	_point_scales.resize(Board.POINT_COUNT)
	for i in range(Board.POINT_COUNT):
		_point_scales[i] = 1.0

func _draw_board_lines() -> void:
	var drawn: Dictionary = {}
	for a in range(Board.POINT_COUNT):
		for b in Board.ADJACENCY[a]:
			var key := "%d-%d" % [mini(a, b), maxi(a, b)]
			if drawn.has(key):
				continue
			drawn[key] = true
			var line := Line2D.new()
			line.width = LINE_WIDTH
			line.default_color = LINE_COLOR
			line.begin_cap_mode = Line2D.LINE_CAP_ROUND
			line.end_cap_mode   = Line2D.LINE_CAP_ROUND
			line.add_point(_point_positions[a])
			line.add_point(_point_positions[b])
			add_child(line)

func _create_touch_targets() -> void:
	_touch_areas.resize(Board.POINT_COUNT)
	for i in range(Board.POINT_COUNT):
		var area := Area2D.new()
		area.position = _point_positions[i]
		area.name = "Point_%d" % i
		area.input_pickable = true
		var shape := CollisionShape2D.new()
		var rect  := RectangleShape2D.new()
		rect.size  = Vector2(TOUCH_SIZE, TOUCH_SIZE)
		shape.shape = rect
		area.add_child(shape)
		add_child(area)
		_touch_areas[i] = area

	# Add the pebble layer LAST so it renders on top of all Line2D children.
	_pebble_layer = _PebbleLayer.new()
	_pebble_layer.board = self
	add_child(_pebble_layer)
	_pebble_layer.queue_redraw()

## ── Input ─────────────────────────────────────────────────────────────────

const HIT_RADIUS := 44.0

func _input(event: InputEvent) -> void:
	if _point_positions.is_empty():
		return
	var press_pos: Vector2 = Vector2.ZERO
	var pressed := false
	if event is InputEventMouseButton \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and (event as InputEventMouseButton).pressed:
		press_pos = to_local((event as InputEventMouseButton).position)
		pressed = true
	elif event is InputEventScreenTouch \
			and (event as InputEventScreenTouch).pressed:
		press_pos = to_local((event as InputEventScreenTouch).position)
		pressed = true
	if not pressed:
		return
	var best_dist := HIT_RADIUS
	var best_pt   := -1
	for i in range(_point_positions.size()):
		var d: float = _point_positions[i].distance_to(press_pos)
		if d < best_dist:
			best_dist = d
			best_pt   = i
	if best_pt >= 0:
		get_viewport().set_input_as_handled()
		point_tapped.emit(best_pt)

## ── Redraw helper ─────────────────────────────────────────────────────────

func _qr() -> void:
	if _pebble_layer:
		_pebble_layer.queue_redraw()

func _notify_redraw(board: Array) -> void:
	if _draw_board.size() != Board.POINT_COUNT:
		_draw_board.resize(Board.POINT_COUNT)
	for i in range(Board.POINT_COUNT):
		_draw_board[i] = board[i]
	_qr()

## ── Public API ────────────────────────────────────────────────────────────

func render_state(state: GameState) -> void:
	_notify_redraw(state.board)

func set_selected_point(pt: int) -> void:
	_selected_point = pt
	_qr()

func animate_place(point: int, player: int) -> void:
	_draw_board[point] = player
	_point_scales[point] = 0.0
	_qr()
	var tw := create_tween()
	var cb := func(v: float) -> void:
		_point_scales[point] = v
		_qr()
	var _xp := tw.tween_method(cb, 0.0, 1.0, 0.25)\
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
	await tw.finished
	_point_scales[point] = 1.0
	_qr()

func animate_slide(from_pt: int, to_pt: int, player: int) -> void:
	_draw_board[from_pt] = GameState.EMPTY
	_slide_player = player
	_slide_active = true
	_slide_pos    = _point_positions[from_pt]
	_qr()
	var src: Vector2 = _point_positions[from_pt]
	var dst: Vector2 = _point_positions[to_pt]
	var tw := create_tween()
	var cb := func(v: Vector2) -> void:
		_slide_pos = v
		_qr()
	var _xs := tw.tween_method(cb, src, dst, 0.3)\
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	await tw.finished
	_slide_active      = false
	_draw_board[to_pt] = player
	_point_scales[to_pt] = 1.0
	_qr()

func animate_mill(mill_line: PackedInt32Array) -> void:
	var tw := create_tween()
	var cb1 := func(v: float) -> void:
		for pt: int in mill_line:
			if _draw_board.size() > pt and _draw_board[pt] != GameState.EMPTY:
				var base: Color = WHITE_COL if _draw_board[pt] == GameState.WHITE \
						else BLACK_COL
				_flash_colors[pt] = base.lerp(Color.GOLD, v)
		_qr()
	var _xm1 := tw.tween_method(cb1, 0.0, 1.0, 0.3)
	var _xm2 := tw.tween_interval(0.2)
	var cb2 := func(v: float) -> void:
		for pt: int in mill_line:
			if _draw_board.size() > pt and _draw_board[pt] != GameState.EMPTY:
				var base: Color = WHITE_COL if _draw_board[pt] == GameState.WHITE \
						else BLACK_COL
				_flash_colors[pt] = Color.GOLD.lerp(base, v)
		_qr()
	var _xm3 := tw.tween_method(cb2, 0.0, 1.0, 0.1)
	await tw.finished
	for pt: int in mill_line:
		_flash_colors.erase(pt)
	_qr()

func animate_capture(point: int) -> void:
	var tw := create_tween()
	var cb := func(v: float) -> void:
		_point_scales[point] = v
		_qr()
	var _xc := tw.tween_method(cb, 1.0, 0.0, 0.4).set_ease(Tween.EASE_IN)
	await tw.finished
	_draw_board[point]    = GameState.EMPTY
	_point_scales[point]  = 1.0
	_qr()

func highlight_points(points: PackedInt32Array) -> void:
	clear_highlights()
	_highlighted_points = points
	_qr()

func clear_highlights() -> void:
	for tw: Tween in _highlight_tweens:
		tw.kill()
	_highlight_tweens.clear()
	_highlighted_points = PackedInt32Array()
	_qr()

## ── Internal ──────────────────────────────────────────────────────────────

func _update_point_visual(point: int, occupant: int) -> void:
	if _draw_board.size() != Board.POINT_COUNT:
		_draw_board.resize(Board.POINT_COUNT)
	_draw_board[point] = occupant
	_qr()

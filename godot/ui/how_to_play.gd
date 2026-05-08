## how_to_play.gd — Scrollable rules reference for Navakankari
##
## Standalone screen accessible from the main menu.
## Each section has annotated mini-board diagrams drawn via _draw().
##
## Signals:
##   back_pressed — player tapped the back button

extends Control

signal back_pressed

## ── Palette (matches board_view.gd) ──────────────────────────────────────
const C_LINE   := Color(0.78, 0.53, 0.16)
const C_DOT    := Color(0.78, 0.53, 0.16)
const C_WHITE  := Color(0.95, 0.92, 0.85)
const C_BLACK  := Color(0.15, 0.08, 0.04)
const C_GOLD   := Color(0.95, 0.75, 0.10)
const C_TEXT   := Color(0.85, 0.80, 0.72)
const C_HEAD   := Color(0.92, 0.80, 0.45)
const C_DIM    := Color(0.50, 0.45, 0.40)
const C_SEL    := Color(0.30, 0.75, 0.45)   ## green highlight (legal moves)

## ── Lifecycle ─────────────────────────────────────────────────────────────

func _ready() -> void:
	$TopBar/BackButton.pressed.connect(func(): back_pressed.emit())
	_build_content($Scroll/VBox)

## ── Content builder ───────────────────────────────────────────────────────

func _build_content(vbox: VBoxContainer) -> void:
	_spacer(vbox, 8)

	# ── Intro ─────────────────────────────────────────────────────────────
	_header(vbox, "Navakankari")
	_body(vbox,
		"A classical Indian strategy game for two players. " +
		"Place and move pebbles on a board of three nested squares. " +
		"Form rows of three to capture your opponent's pebbles."
	)

	# ── The Board ─────────────────────────────────────────────────────────
	_section(vbox, "The Board")
	_body(vbox,
		"24 points arranged on three concentric squares, connected " +
		"by four cross-lines. Pebbles sit on the points."
	)
	_diagram(vbox, 300, _draw_empty_board)
	_callout(vbox, "★ Cross-points (where lines cross the squares) " +
		"belong to more mill lines — control them early.")

	# ── Phase 1 ───────────────────────────────────────────────────────────
	_section(vbox, "Phase 1 — Placement")
	_body(vbox, "Each player places one pebble per turn on any empty point " +
		"until all 9 pebbles are on the board.")
	_rule_row(vbox, "Form a Mill",
		"3 pebbles in a row along any line = a Mill.\n" +
		"Immediately remove one opponent pebble.",
		180, _draw_mill_example)
	_rule_row(vbox, "Capture Rules",
		"You cannot capture a pebble that is part of a mill — " +
		"unless ALL opponent pebbles are in mills.",
		180, _draw_capture_example)

	# ── Phase 2 ───────────────────────────────────────────────────────────
	_section(vbox, "Phase 2 — Movement")
	_body(vbox, "Once all 18 pebbles are placed, players slide one pebble per " +
		"turn to an adjacent empty point along a board line.")
	_rule_row(vbox, "Adjacent Only",
		"You can only move to a directly connected neighbour " +
		"(shown by arrows). Forming a mill still lets you capture.",
		180, _draw_movement_example)

	# ── Phase 3 ───────────────────────────────────────────────────────────
	_section(vbox, "Phase 3 — Flying")
	_body(vbox, "When reduced to exactly 3 pebbles, a player may 'fly': " +
		"move their pebble to ANY empty point, not just adjacent ones.")
	_diagram(vbox, 180, _draw_flying_example)

	# ── Win Conditions ────────────────────────────────────────────────────
	_section(vbox, "How to Win")
	_win_item(vbox, "Reduce your opponent to 2 pebbles",
		"With only 2, they can never form a mill.")
	_win_item(vbox, "Leave your opponent with no legal moves",
		"If they cannot slide or fly anywhere on their turn, you win.")

	# ── Tips ──────────────────────────────────────────────────────────────
	_section(vbox, "Strategy Tips")
	var tips := [
		"Open by placing on cross-points — they belong to more potential mills.",
		"Break and reform the same mill: slide out, slide back next turn for a free capture each time.",
		"Block two potential mills with one pebble when possible.",
		"In Flying phase, aim for positions that threaten mills in two directions at once.",
		"Don't give your opponent easy captures by leaving isolated pebbles.",
	]
	for t in tips:
		_tip(vbox, t)

	_spacer(vbox, 80)

## ── Layout helpers ────────────────────────────────────────────────────────

func _spacer(p: Control, h: int) -> void:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	p.add_child(s)

func _header(p: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", C_GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	_spacer(p, 4)

func _section(p: Control, text: String) -> void:
	_spacer(p, 24)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", C_HEAD)
	p.add_child(l)
	var div := ColorRect.new()
	div.color = Color(C_LINE, 0.45)
	div.custom_minimum_size = Vector2(0, 2)
	p.add_child(div)
	_spacer(p, 6)

func _body(p: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", C_TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)

func _callout(p: Control, text: String) -> void:
	_spacer(p, 8)
	var bg := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(C_GOLD, 0.08)
	style.border_color = Color(C_GOLD, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	bg.add_theme_stylebox_override("panel", style)
	p.add_child(bg)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", C_GOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bg.add_child(l)

func _diagram(p: Control, sz: int, draw_fn: Callable) -> void:
	_spacer(p, 8)
	var c := _DiagramCanvas.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c._draw_fn = draw_fn
	c._sz = float(sz)
	p.add_child(c)
	_spacer(p, 8)

func _rule_row(p: Control, title: String, body: String, sz: int, draw_fn: Callable) -> void:
	_spacer(p, 10)
	var title_l := Label.new()
	title_l.text = "▸  " + title
	title_l.add_theme_font_size_override("font_size", 18)
	title_l.add_theme_color_override("font_color", C_WHITE)
	p.add_child(title_l)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	p.add_child(hbox)
	# Diagram
	var c := _DiagramCanvas.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c._draw_fn = draw_fn
	c._sz = float(sz)
	hbox.add_child(c)
	# Body
	var bl := Label.new()
	bl.text = body
	bl.add_theme_font_size_override("font_size", 16)
	bl.add_theme_color_override("font_color", C_TEXT)
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox.add_child(bl)

func _win_item(p: Control, title: String, body: String) -> void:
	_spacer(p, 8)
	var hbox := HBoxContainer.new()
	p.add_child(hbox)
	var icon := Label.new()
	icon.text = "🏆"
	icon.add_theme_font_size_override("font_size", 20)
	hbox.add_child(icon)
	_spacer(hbox, 8)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(col)
	var tl := Label.new()
	tl.text = title
	tl.add_theme_font_size_override("font_size", 17)
	tl.add_theme_color_override("font_color", C_WHITE)
	col.add_child(tl)
	var bl := Label.new()
	bl.text = body
	bl.add_theme_font_size_override("font_size", 15)
	bl.add_theme_color_override("font_color", C_DIM)
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(bl)

func _tip(p: Control, text: String) -> void:
	_spacer(p, 6)
	var l := Label.new()
	l.text = "•  " + text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", C_TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)

## ── Board geometry helpers ────────────────────────────────────────────────

static func _pt(i: int, inner: float, pad: float) -> Vector2:
	const N: Array = [
		Vector2(0,.0),Vector2(.5,.0),Vector2(1,.0),
		Vector2(1.0/6,1.0/6),Vector2(.5,1.0/6),Vector2(5.0/6,1.0/6),
		Vector2(2.0/6,2.0/6),Vector2(.5,2.0/6),Vector2(4.0/6,2.0/6),
		Vector2(0,.5),Vector2(1.0/6,.5),Vector2(2.0/6,.5),
		Vector2(4.0/6,.5),Vector2(5.0/6,.5),Vector2(1,.5),
		Vector2(2.0/6,4.0/6),Vector2(.5,4.0/6),Vector2(4.0/6,4.0/6),
		Vector2(1.0/6,5.0/6),Vector2(.5,5.0/6),Vector2(5.0/6,5.0/6),
		Vector2(0,1),Vector2(.5,1),Vector2(1,1),
	]
	return (N[i] as Vector2) * inner + Vector2(pad, pad)

static func _edges() -> Array:
	return [
		[0,1],[1,2],[0,9],[2,14],[1,4],[9,21],[14,23],[21,22],[22,23],
		[3,4],[4,5],[3,10],[5,13],[4,7],[10,18],[13,20],[18,19],[19,20],
		[6,7],[7,8],[6,11],[8,12],[7,16],[11,15],[12,17],[15,16],[16,17],
		[9,10],[10,11],[12,13],[13,14],[16,19],[19,22],
	]

static func _draw_board_base(c: Control, inner: float, pad: float,
		highlight_edges: Array = [], lw: float = 0.0) -> void:
	var base_lw := maxf(1.5, inner * 0.013)
	if lw == 0.0: lw = base_lw
	for e in _edges():
		var col := C_LINE
		var w := lw
		for h in highlight_edges:
			if (e[0] == h[0] and e[1] == h[1]) or (e[0] == h[1] and e[1] == h[0]):
				col = C_GOLD
				w = lw * 2.5
				break
		c.draw_line(_pt(e[0], inner, pad), _pt(e[1], inner, pad), col, w)

static func _dot(c: Control, i: int, inner: float, pad: float, r: float = 0.0) -> void:
	if r == 0.0: r = maxf(3.0, inner * 0.022)
	c.draw_circle(_pt(i, inner, pad), r, C_DOT)

static func _pebble(c: Control, i: int, inner: float, pad: float,
		color: Color, r: float = 0.0) -> void:
	if r == 0.0: r = maxf(6.0, inner * 0.055)
	var p := _pt(i, inner, pad)
	c.draw_circle(p, r, color)
	c.draw_arc(p, r, 0, TAU, 24, Color(0.0, 0.0, 0.0, 0.4), maxf(1.0, r * 0.12))

static func _arrow(c: Control, from_p: Vector2, to_p: Vector2, col: Color) -> void:
	var dir := (to_p - from_p).normalized()
	c.draw_line(from_p, to_p, col, 2.0)
	var perp := Vector2(-dir.y, dir.x) * 5.0
	c.draw_line(to_p, to_p - dir * 9 + perp, col, 2.0)
	c.draw_line(to_p, to_p - dir * 9 - perp, col, 2.0)

## ── Diagram draw callables ────────────────────────────────────────────────

static func _draw_empty_board(c: Control, sz: float) -> void:
	var pad := sz * 0.06
	var inner := sz - pad * 2.0
	var dot_r := maxf(3.5, inner * 0.024)
	_draw_board_base(c, inner, pad)
	for i in range(24):
		_dot(c, i, inner, pad, dot_r)
	# Label cross-points in gold
	for cp in [1, 4, 7, 9, 10, 11, 12, 13, 14, 16, 19, 22]:
		var p := _pt(cp, inner, pad)
		c.draw_circle(p, dot_r * 1.5, Color(C_GOLD, 0.30))
		c.draw_arc(p, dot_r * 1.5, 0, TAU, 24, C_GOLD, 1.2)

static func _draw_mill_example(c: Control, sz: float) -> void:
	var pad := sz * 0.08
	var inner := sz - pad * 2.0
	var peb_r := maxf(7.0, inner * 0.060)
	var dot_r := maxf(3.0, inner * 0.022)
	# Highlight mill edge [0,1,2]
	_draw_board_base(c, inner, pad, [[0,1],[1,2]])
	for i in range(24): _dot(c, i, inner, pad, dot_r)
	# White mill
	for i in [0, 1, 2]: _pebble(c, i, inner, pad, C_WHITE, peb_r)
	# Other pieces
	for i in [9, 21, 10]: _pebble(c, i, inner, pad, C_BLACK, peb_r)
	# Badge
	var badge_p := _pt(1, inner, pad) + Vector2(0, -peb_r - 14)
	c.draw_string(ThemeDB.fallback_font, badge_p - Vector2(18, 0),
		"MILL!", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, C_GOLD)

static func _draw_capture_example(c: Control, sz: float) -> void:
	var pad := sz * 0.08
	var inner := sz - pad * 2.0
	var peb_r := maxf(7.0, inner * 0.060)
	var dot_r := maxf(3.0, inner * 0.022)
	_draw_board_base(c, inner, pad, [[0,1],[1,2]])
	for i in range(24): _dot(c, i, inner, pad, dot_r)
	for i in [0, 1, 2]: _pebble(c, i, inner, pad, C_WHITE, peb_r)
	# Black pieces — one is the target
	for i in [3, 10]: _pebble(c, i, inner, pad, C_BLACK, peb_r)
	# Capture target
	var tp := _pt(9, inner, pad)
	_pebble(c, 9, inner, pad, C_BLACK, peb_r)
	c.draw_arc(tp, peb_r + 5, 0, TAU, 32, Color.RED, 2.5)
	var x := peb_r * 0.55
	c.draw_line(tp + Vector2(-x,-x), tp + Vector2(x,x), Color.RED, 2.2)
	c.draw_line(tp + Vector2(x,-x), tp + Vector2(-x,x), Color.RED, 2.2)

static func _draw_movement_example(c: Control, sz: float) -> void:
	var pad := sz * 0.08
	var inner := sz - pad * 2.0
	var peb_r := maxf(7.0, inner * 0.060)
	var dot_r := maxf(3.0, inner * 0.022)
	_draw_board_base(c, inner, pad)
	for i in range(24): _dot(c, i, inner, pad, dot_r)
	# White pebble at cross-point 4
	_pebble(c, 4, inner, pad, C_WHITE, peb_r)
	# Highlight adjacent destinations
	for dest in [1, 3, 5, 7]:
		var dp := _pt(dest, inner, pad)
		c.draw_circle(dp, dot_r * 2.2, Color(C_SEL, 0.30))
		var fp := _pt(4, inner, pad)
		var dir := (dp - fp).normalized()
		_arrow(c, fp + dir * (peb_r + 3), dp - dir * (dot_r * 2.2 + 2), C_SEL)

static func _draw_flying_example(c: Control, sz: float) -> void:
	var pad := sz * 0.08
	var inner := sz - pad * 2.0
	var peb_r := maxf(7.0, inner * 0.060)
	var dot_r := maxf(3.0, inner * 0.022)
	_draw_board_base(c, inner, pad)
	for i in range(24): _dot(c, i, inner, pad, dot_r)
	# Three white pieces (flying player)
	for i in [6, 8, 15]: _pebble(c, i, inner, pad, C_WHITE, peb_r)
	# Show dashed lines from piece 8 to far points (flying)
	var targets := [0, 1, 2, 21, 22, 23]
	var fp := _pt(8, inner, pad)
	for t in targets:
		var tp2 := _pt(t, inner, pad)
		var dir := (tp2 - fp).normalized()
		var start2 := fp + dir * (peb_r + 4)
		var end2 := tp2 - dir * (dot_r + 3)
		# Dashed line
		var steps := int(start2.distance_to(end2) / 8)
		for s in range(steps):
			if s % 2 == 0:
				var a2 := start2.lerp(end2, float(s) / float(steps))
				var b2 := start2.lerp(end2, float(s + 1) / float(steps))
				c.draw_line(a2, b2, Color(C_GOLD, 0.60), 1.5)
	# Label
	c.draw_string(ThemeDB.fallback_font, Vector2(pad, sz - pad * 0.5),
		"Fly anywhere!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_GOLD)

## ── Inner canvas class ────────────────────────────────────────────────────

class _DiagramCanvas extends Control:
	var _draw_fn: Callable
	var _sz: float = 200.0
	func _draw() -> void:
		if _draw_fn.is_valid():
			_draw_fn.call(self, _sz)

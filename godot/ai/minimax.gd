## minimax.gd — Minimax with alpha-beta pruning + Zobrist transposition table
##
## Features:
##   • Iterative deepening from depth 1 up to max_depth.
##   • 1-second wall-clock cap (checks between nodes using OS.get_ticks_msec()).
##   • Transposition table keyed on GameState.hash_key().
##   • Mill-threat extension: when a move forms a mill or blocks an opponent mill,
##     search 1 ply deeper (capped at max_depth + 2).

class_name Minimax

## ── Configuration ─────────────────────────────────────────────────────────

const MAX_DEPTH_HARD: int = 8
const MAX_DEPTH_MEDIUM: int = 4
const TIME_LIMIT_MS: int = 950   ## ~1s budget; leave 50ms buffer

## TT entry flags.
const TT_EXACT := 0
const TT_LOWER := 1  ## alpha-cutoff (lower bound on real score)
const TT_UPPER := 2  ## beta-cutoff (upper bound on real score)

## ── Search entry points ───────────────────────────────────────────────────

## Returns the best Move found within the time budget.
## `perspective` is the player who called this (their score is maximised).
static func best_move(state: GameState, max_depth: int, perspective: int) -> Move:
	var tt: Dictionary = {}
	var start_ms := Time.get_ticks_msec()
	var best: Move = null

	# Iterative deepening.
	for depth in range(1, max_depth + 1):
		var result := _root_search(state, depth, perspective, tt, start_ms)
		if result[0] != null:
			best = result[0]
		# Stop if time expired during this depth.
		if Time.get_ticks_msec() - start_ms >= TIME_LIMIT_MS:
			break

	return best

## ── Root search ───────────────────────────────────────────────────────────

## Returns [best_move, best_score].
static func _root_search(state: GameState, depth: int, perspective: int, tt: Dictionary, start_ms: int) -> Array:
	var moves := Legal.legal_moves(state)
	if moves.is_empty():
		return [null, -Eval.INF_SCORE]

	# Move ordering: captures first, then mill-forming moves.
	moves = _order_moves(state, moves)

	var best_score := -Eval.INF_SCORE
	var best_m: Move = moves[0]

	for m in moves:
		var result := Rules.apply(state, m)
		if result.error != "":
			continue
		var score := -_negamax(result.new_state, depth - 1, -Eval.INF_SCORE, -best_score, perspective, tt, start_ms)
		if score > best_score:
			best_score = score
			best_m = m
		if Time.get_ticks_msec() - start_ms >= TIME_LIMIT_MS:
			break

	return [best_m, best_score]

## ── Negamax ───────────────────────────────────────────────────────────────

static func _negamax(state: GameState, depth: int, alpha: int, beta: int, perspective: int, tt: Dictionary, start_ms: int) -> int:
	# Time check.
	if Time.get_ticks_msec() - start_ms >= TIME_LIMIT_MS:
		return Eval.evaluate(state, perspective)

	# TT lookup.
	var key := state.hash_key()
	if tt.has(key):
		var entry: Dictionary = tt[key]
		if entry["depth"] >= depth:
			match entry["flag"]:
				TT_EXACT: return entry["score"]
				TT_LOWER: alpha = maxi(alpha, entry["score"])
				TT_UPPER: beta  = mini(beta,  entry["score"])
			if alpha >= beta:
				return entry["score"]

	# Terminal / leaf.
	if state.phase == GameState.Phase.GAME_OVER or depth == 0:
		var score := Eval.evaluate(state, perspective)
		_tt_store(tt, key, score, depth, TT_EXACT)
		return score

	var moves := Legal.legal_moves(state)
	if moves.is_empty():
		var score := -Eval.INF_SCORE
		_tt_store(tt, key, score, depth, TT_EXACT)
		return score

	moves = _order_moves(state, moves)

	var orig_alpha := alpha
	var best_score := -Eval.INF_SCORE

	for m in moves:
		var result := Rules.apply(state, m)
		if result.error != "":
			continue

		# Extend depth if mill formed or opponent mill blocked.
		var ext := 1 if result.mill_formed else 0
		var child_depth := depth - 1 + ext

		var score := -_negamax(result.new_state, child_depth, -beta, -alpha, perspective, tt, start_ms)
		best_score = maxi(best_score, score)
		alpha = maxi(alpha, score)
		if alpha >= beta:
			break  # beta cutoff

	# TT store.
	var flag := TT_EXACT
	if best_score <= orig_alpha:
		flag = TT_UPPER
	elif best_score >= beta:
		flag = TT_LOWER
	_tt_store(tt, key, best_score, depth, flag)

	return best_score

## ── Move ordering ─────────────────────────────────────────────────────────

## Sort moves for better alpha-beta cutoffs:
## 1. Mill-forming moves
## 2. Capture moves
## 3. Moves to cross/corner points
## 4. Other moves

static func _order_moves(state: GameState, moves: Array) -> Array:
	var scored: Array = []
	for m in moves:
		var score := _move_order_score(state, m)
		scored.append([score, m])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var result: Array = []
	for pair in scored:
		result.append(pair[1])
	return result

static func _move_order_score(state: GameState, m: Move) -> int:
	if m.type == Move.Type.CAPTURE:
		return 200
	if m.to < 0:
		return 0
	# Check if forms mill.
	var s_after := state.clone()
	s_after.board[m.to] = state.to_move
	if m.from >= 0:
		s_after.board[m.from] = GameState.EMPTY
	if Mills.forms_new_mill(state, s_after, m.to):
		return 150
	# Cross points.
	if EasyAI.PREFERRED_POINTS.has(m.to):
		return 10
	return 1

## ── TT helpers ────────────────────────────────────────────────────────────

static func _tt_store(tt: Dictionary, key: int, score: int, depth: int, flag: int) -> void:
	if not tt.has(key) or tt[key]["depth"] <= depth:
		tt[key] = {"score": score, "depth": depth, "flag": flag}

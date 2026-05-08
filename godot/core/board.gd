## board.gd — Navakankari board topology
##
## Pure data: no Godot engine imports, no Node, no Resource.
## All constants are static so callers can use Board.ADJACENCY etc.
##
## Board numbering (Indian Navakankari, no diagonals):
##
##   0 ——— 1 ——— 2          outer square
##   |     |     |
##   3 — 4 — 5              middle square (inner ring starts here)
##   |   |   |
##   6 — 7 — 8              inner square
##   |   |   |
##   9—10—11             (these are not a square — see full diagram below)
##
## Canonical linear numbering (matches GDD and backend):
##
##   0 ——————— 1 ——————— 2
##   |         |         |
##   |   3 ——— 4 ——— 5   |
##   |   |     |     |   |
##   |   |  6— 7 —8  |   |
##   |   |  |     |  |   |
##   9—10—11     12—13—14
##   |   |  |     |  |   |
##   |   | 15—16—17  |   |
##   |   |     |     |   |
##   |  18——19——20   |   |
##   |         |         |
##  21————22————23

class_name Board

const POINT_COUNT: int = 24

## Adjacency list for the Navakankari board.
## Index = point ID. Value = array of connected point IDs.
## Indian variant: no diagonal connectors (only the 4 cardinal cross-lines).
static var ADJACENCY: Array = [
	PackedInt32Array([1, 9]),          # 0  outer top-left
	PackedInt32Array([0, 2, 4]),       # 1  outer top-mid
	PackedInt32Array([1, 14]),         # 2  outer top-right
	PackedInt32Array([4, 10]),         # 3  mid top-left
	PackedInt32Array([1, 3, 5, 7]),    # 4  mid top-mid (cross)
	PackedInt32Array([4, 13]),         # 5  mid top-right
	PackedInt32Array([7, 11]),         # 6  inner top-left
	PackedInt32Array([4, 6, 8]),       # 7  inner top-mid (cross)
	PackedInt32Array([7, 12]),         # 8  inner top-right
	PackedInt32Array([0, 10, 21]),     # 9  outer left-mid
	PackedInt32Array([3, 9, 11, 18]), # 10  mid left-mid (cross)
	PackedInt32Array([6, 10, 15]),    # 11  inner left-mid
	PackedInt32Array([8, 13, 17]),    # 12  inner right-mid
	PackedInt32Array([5, 12, 14, 20]),# 13  mid right-mid (cross)
	PackedInt32Array([2, 13, 23]),    # 14  outer right-mid
	PackedInt32Array([11, 16]),       # 15  inner bot-left
	PackedInt32Array([15, 17, 19]),   # 16  inner bot-mid (cross)
	PackedInt32Array([12, 16]),       # 17  inner bot-right
	PackedInt32Array([10, 19]),       # 18  mid bot-left
	PackedInt32Array([16, 18, 20, 22]),# 19 mid bot-mid (cross)
	PackedInt32Array([13, 19]),       # 20  mid bot-right
	PackedInt32Array([9, 22]),        # 21  outer bot-left
	PackedInt32Array([19, 21, 23]),   # 22  outer bot-mid
	PackedInt32Array([14, 22]),       # 23  outer bot-right
]

## 16 mill lines (triples of point indices).
## A "mill" is three collinear pieces on any of these lines.
static var MILLS: Array = [
	# Outer square — horizontal
	PackedInt32Array([0, 1, 2]),
	PackedInt32Array([21, 22, 23]),
	# Outer square — vertical
	PackedInt32Array([0, 9, 21]),
	PackedInt32Array([2, 14, 23]),
	# Middle square — horizontal
	PackedInt32Array([3, 4, 5]),
	PackedInt32Array([18, 19, 20]),
	# Middle square — vertical
	PackedInt32Array([3, 10, 18]),
	PackedInt32Array([5, 13, 20]),
	# Inner square — horizontal
	PackedInt32Array([6, 7, 8]),
	PackedInt32Array([15, 16, 17]),
	# Inner square — vertical
	PackedInt32Array([6, 11, 15]),
	PackedInt32Array([8, 12, 17]),
	# Cross connectors — top/bottom
	PackedInt32Array([1, 4, 7]),
	PackedInt32Array([16, 19, 22]),
	# Cross connectors — left/right
	PackedInt32Array([9, 10, 11]),
	PackedInt32Array([12, 13, 14]),
]

## Returns true if point_b is adjacent to point_a.
static func are_adjacent(point_a: int, point_b: int) -> bool:
	return ADJACENCY[point_a].has(point_b)

## Returns all mill indices (into MILLS) that contain the given point.
## Cached lazily per-class since constants can't be computed inline in GDScript 4.
static var _point_to_mills: Array = []

static func mill_indices_for_point(point: int) -> PackedInt32Array:
	if _point_to_mills.is_empty():
		_build_point_to_mills_cache()
	return _point_to_mills[point]

static func _build_point_to_mills_cache() -> void:
	_point_to_mills.resize(POINT_COUNT)
	for p in range(POINT_COUNT):
		var indices := PackedInt32Array()
		for m_idx in range(MILLS.size()):
			if MILLS[m_idx].has(p):
				indices.append(m_idx)
		_point_to_mills[p] = indices

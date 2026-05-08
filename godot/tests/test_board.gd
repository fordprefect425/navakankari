## test_board.gd — Board topology tests
## Verifications per build plan §3.1:
##   ✓ 24 points
##   ✓ 32 unique directed edges in adjacency (16 undirected * 2)
##   ✓ 16 mill lines
##   ✓ Every point appears in exactly 2 mills
##   ✓ Adjacency is symmetric (no one-way edges)
##   ✓ No self-loops

extends GutTest

func test_point_count() -> void:
	assert_eq(Board.POINT_COUNT, 24, "board has 24 points")
	assert_eq(Board.ADJACENCY.size(), 24, "adjacency list has 24 entries")

func test_mill_count() -> void:
	assert_eq(Board.MILLS.size(), 16, "board has 16 mill lines")

func test_each_mill_has_three_points() -> void:
	for i in range(Board.MILLS.size()):
		assert_eq(Board.MILLS[i].size(), 3,
			"mill %d has 3 points" % i)

func test_adjacency_is_symmetric() -> void:
	for a in range(Board.POINT_COUNT):
		for b in Board.ADJACENCY[a]:
			assert_true(Board.ADJACENCY[b].has(a),
				"adjacency is symmetric: %d <-> %d" % [a, b])

func test_no_self_loops() -> void:
	for p in range(Board.POINT_COUNT):
		assert_false(Board.ADJACENCY[p].has(p),
			"point %d has no self-loop" % p)

func test_unique_edge_count() -> void:
	# Count undirected unique edges by counting each pair (a < b) once.
	var seen: Dictionary = {}
	var count := 0
	for a in range(Board.POINT_COUNT):
		for b in Board.ADJACENCY[a]:
			var key := "%d-%d" % [mini(a, b), maxi(a, b)]
			if not seen.has(key):
				seen[key] = true
				count += 1
	assert_eq(count, 32, "board has exactly 32 unique undirected edges")

func test_every_point_in_exactly_two_mills() -> void:
	var mill_count: PackedInt32Array
	mill_count.resize(Board.POINT_COUNT)
	mill_count.fill(0)
	for mill in Board.MILLS:
		for p in mill:
			mill_count[p] += 1
	for p in range(Board.POINT_COUNT):
		assert_eq(mill_count[p], 2,
			"point %d appears in exactly 2 mills (found %d)" % [p, mill_count[p]])

func test_are_adjacent_helper() -> void:
	assert_true(Board.are_adjacent(0, 1))
	assert_true(Board.are_adjacent(1, 0))
	assert_false(Board.are_adjacent(0, 2))  # not directly connected
	assert_false(Board.are_adjacent(0, 23)) # opposite corners

func test_mill_indices_for_point_cached() -> void:
	# Point 1 is in mills [0,1,2] and [1,4,7] — indices 0 and 12 in MILLS.
	var idx := Board.mill_indices_for_point(1)
	assert_eq(idx.size(), 2, "point 1 is in 2 mills")
	# Call again to exercise cache.
	var idx2 := Board.mill_indices_for_point(1)
	assert_eq(idx.size(), idx2.size(), "cached result is consistent")

func test_all_mill_points_in_range() -> void:
	for mill in Board.MILLS:
		for p in mill:
			assert_true(p >= 0 and p < Board.POINT_COUNT,
				"mill point %d is in valid range" % p)

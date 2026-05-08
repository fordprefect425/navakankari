## test_smoke.gd
## Trivial smoke test — verifies the GUT runner itself is working.
## Run via: godot --headless -s addons/gut/gut_cmdln.gd -gconfig=tests/gut_config.json

extends GutTest

func test_runner_is_alive() -> void:
	assert_true(true, "GUT runner is functional")

func test_basic_math() -> void:
	assert_eq(2 + 2, 4, "basic arithmetic works")

func test_array_operations() -> void:
	var arr: Array = [1, 2, 3]
	assert_eq(arr.size(), 3)
	arr.append(4)
	assert_eq(arr.size(), 4)
	assert_eq(arr.back(), 4)

# tests/ — GUT test suite

## Prerequisites

Install the [GUT (Godot Unit Test)](https://github.com/bitwes/Gut) addon:

1. In the Godot editor: **AssetLib → search "GUT" → Download & Install**.
2. Or manually: download the latest release zip, extract `addons/gut/` into `godot/addons/gut/`.
3. Enable it: **Project → Project Settings → Plugins → GUT → Enable**.

## Running tests

### In-editor
Open the GUT panel (bottom dock), click **Run All**.

### Headless (CI)
```bash
godot --headless \
  -s addons/gut/gut_cmdln.gd \
  -gconfig=tests/gut_config.json \
  -gexit
```

Expected output ends with `All tests passed.` and exit code 0.

## Test files

| File | Tests |
|---|---|
| `test_smoke.gd` | GUT runner smoke test |
| `test_board.gd` | Board graph: 24 points, 32 edges, 16 mills |
| `test_state.gd` | GameState construction, clone(), field values |
| `test_move.gd` | Move JSON round-trip for Place/Move/Fly |
| `test_mills.gd` | All 16 mill lines + reform-same-mill edge case |
| `test_legal.gd` | Legal move counts for contrived states |
| `test_rules.gd` | Four scripted games to known outcomes |

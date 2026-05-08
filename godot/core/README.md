# core/ — Pure game logic

**No Godot engine imports allowed here.**

All scripts in this folder use only built-in GDScript types (`Array`, `Dictionary`,
`PackedInt32Array`, etc.) with zero `Node`, `Resource`, or engine-specific calls.

## Why this matters

1. **Headless testing** — the GUT runner can import and test these scripts without
   starting a full Godot scene, making CI fast.
2. **Edge Function parity** — the validator in `supabase/functions/make-move/validators/navakankari.ts`
   is a TypeScript port of this logic. Keeping the GDScript side free of engine
   dependencies makes the porting mechanical.
3. **Future portability** — if we ever swap the UI layer (e.g. to Godot Web), none of
   the game logic changes.

## Files

| File | Purpose |
|---|---|
| `board.gd` | 24-point graph: adjacency list + 16 mill lines |
| `game_state.gd` | Immutable(ish) state struct: board array, phase, turn, hands |
| `move.gd` | Move value type: Place / Move / Fly + JSON ser/deser |
| `mills.gd` | Mill detection: `mills_containing()`, `forms_new_mill()` |
| `legal.gd` | Legal move generator, dispatches by phase |
| `rules.gd` | `apply(state, move) -> Result`: mutation + win detection |

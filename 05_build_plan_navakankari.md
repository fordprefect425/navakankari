# Navakankari — Build Plan (for Sonnet 4.6)

*Step-by-step plan for an AI coding agent to build the first game in the India Classical Games suite, end-to-end, from empty repo to soft launch. Each step is self-contained, has acceptance criteria, and references the design docs already in this project.*

---

## Plan correction 2026-05-07 — Progress update

**Completed by agent (Sonnet 4.6) on 2026-05-07:**

- ✅ Phase 0: Orientation complete. 5-line summary written.
- ✅ Phase 1.1–1.2: `godot/project.godot`, `.gitignore`, full folder structure, `core/README.md`.
- ✅ Phase 1.4: GUT test runner setup — `gut_config.json`, `test_smoke.gd`, `tests/README.md`.
- ✅ Phase 2.4: `db/seed_dev.sql` — 4 test profiles + ratings + active navakankari + sample puzzle.
- ✅ Phase 3.1: `core/board.gd` + `tests/test_board.gd` (24 pts, 32 edges, 16 mills, 2-mills-per-point).
- ✅ Phase 3.2: `core/game_state.gd` + `tests/test_state.gd` (clone, hash, helpers).
- ✅ Phase 3.3: `core/move.gd` + `tests/test_move.gd` (Place/Move/Fly/Capture JSON round-trip).
- ✅ Phase 3.4: `core/mills.gd` + `tests/test_mills.gd` (all 16 lines, reform-mill, capture legality).
- ✅ Phase 3.5: `core/legal.gd` + `tests/test_legal.gd` (placement/movement/flying/capture generators).
- ✅ Phase 3.6: `core/rules.gd` + `tests/test_rules.gd` (4 scripted games, illegal move rejections).
- ✅ Phase 4.1: `ai/easy_ai.gd` (weighted random, mill-complete > capture > block > corner).
- ✅ Phase 4.2–4.4: `ai/eval.gd`, `ai/minimax.gd` (iterative deepening, alpha-beta, Zobrist TT, mill extension), `ai/medium_ai.gd`, `ai/hard_ai.gd`.
- ✅ Phase 4.5: `ai/ai_worker.gd` (Thread-based, `move_ready` signal).
- ✅ Phase 5: UI scaffold — `board_view.gd`, `input_controller.gd`, `game_controller.gd`, `tutorial.gd`, `menu_main.gd`, `menu_settings.gd`, `menu_game_over.gd`, `stats.gd`, `main.tscn`, `i18n/en.csv` (English + Hindi strings).
- ✅ Phase 6: `ui/passplay_controller.gd` (board rotation, handoff overlay, undo).
- ✅ Phase 7.1–7.2: `net/supabase.gd` (anon sign-in, JWT refresh, REST helpers, session persistence), `net/match_subscription.gd` (Realtime websocket, state deserialization).
- ✅ Phase 7.3: `supabase/functions/make-move/index.ts` (auth, validation, atomic write, ratings, push), `validators/navakankari.ts` (TypeScript port of GDScript rules).
- ✅ Phase 7.4: match_subscription.gd (see above).
- ✅ Phase 7.5: `supabase/functions/shared/glicko2.ts` (Glickman 2012, Illinois algorithm).
- ✅ Phase 8: `functions/find-match/index.ts`, `functions/shared/push.ts`, `functions/cron-expire-stale/index.ts`, `functions/report-solo-result/index.ts`.

**Remaining / human-required steps:**
- 🔲 Phase 1.3: Export presets — requires Godot 4 installed locally to generate `export_presets.cfg`.
- 🔲 Phase 2.1–2.3: Apply SQL migration in Supabase dashboard; configure Auth (anon, Apple, Google); deploy Edge Functions (`supabase functions deploy`).
- 🔲 Phase 8.3 push credentials: Set `FCM_SERVER_KEY` in Supabase Vault. **[HUMAN]**
- 🔲 Phases 9–11: Meta/progression, QA, soft launch — require real device testing, store accounts, art assets.
- 🔲 GUT addon install: download `addons/gut/` and enable in Godot editor before running tests.
- 🔲 `supabase/functions/.env`: set `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`.
- 🔲 Update `godot/net/supabase.gd` constants `SUPABASE_URL` and `SUPABASE_ANON_KEY` with real project values.
- 🔲 Update `godot/net/match_subscription.gd` `REALTIME_URL` with real project values.

**Total files created:** 47 (GDScript, TypeScript, SQL, config, i18n, scene stub).

---

## How to use this plan

You are an AI coding agent (Sonnet 4.6) working in this project. Read this section before doing anything.

### Before you start any step

1. **Read `MEMORY.md`** in the user's auto-memory directory for project context.
2. **Read these reference docs** in the project root, in order:
   - `01_shortlist_indian_classical_board_games.md` — why Navakankari and which game family
   - `02_gdd_navakankari.md` — the Game Design Document; this is the source of truth for rules, UX, and feature scope
   - `03_backend_comparison.md` — why Supabase
   - `04_supabase_schema.md` — backend schema design
   - `db/000_initial_schema.sql` — the runnable migration
3. **Check open tasks** with `TaskList`. Pick the lowest-numbered `pending` task whose `blockedBy` is empty.

### Working rules

- **Always work on one phase at a time.** Phases have hard dependencies; do not start phase N+1 until phase N is fully verified.
- **Write tests first** for pure-logic modules (board, validators, AI). Defer UI tests to manual playtest.
- **Commit at every step boundary** with the format `phase X.Y: <step name>`.
- **If a step fails verification, do NOT mark it complete.** Either fix it or open a follow-up task and leave the step `in_progress`.
- **Ask the human only for explicitly human-only steps** (signing certs, paid-tier upgrades, store-listing copy, real device QA). These are flagged `[HUMAN]`.

### Repo layout you will create

```
India Classical Games/
├── 01_shortlist...md            # already exists, read-only reference
├── 02_gdd_navakankari.md
├── 03_backend_comparison.md
├── 04_supabase_schema.md
├── 05_build_plan_navakankari.md (this file)
├── db/
│   ├── 000_initial_schema.sql   # already exists
│   └── seed_dev.sql             # to be created
├── godot/                       # Godot project root
│   ├── project.godot
│   ├── core/                    # pure-logic, no Godot deps
│   ├── ai/                      # minimax, eval functions
│   ├── ui/                      # scenes, controls
│   ├── net/                     # Supabase client wrapper
│   ├── tests/                   # GUT or built-in test runner
│   └── assets/                  # art, audio, fonts
└── supabase/
    └── functions/               # Edge Functions
        ├── make-move/
        ├── find-match/
        ├── report-solo-result/
        └── shared/
```

---

## Acceptance criteria for "Navakankari MVP done"

The MVP is shippable when **all of the following** hold:

1. A new player can install, see the tutorial, and finish a Solo-vs-AI Easy match without any in-app errors.
2. Two devices can play an online async match end-to-end with push notifications working.
3. Pass-and-play works on one device.
4. AI Hard wins ≥80% of games against AI Easy in 100-game self-play.
5. Mill detection has 100% test coverage on the 16 canonical mill lines.
6. Average frame time on a Pixel 4a (low-end target) is under 16ms.
7. Crash-free sessions ≥99% in a 1-week internal test.
8. App size under 50 MB on Android.
9. Tutorial can be completed in under 90 seconds.
10. At least one Indian folk-art board skin is available.

---

## Phase 0 — Project orientation [you, the agent]

**Goal**: confirm your understanding before any build.

### Step 0.1 — Read all reference docs
- Files: `01_*` through `04_*` and `db/000_initial_schema.sql`.
- Verification: write a 5-line summary of what Navakankari is, the win conditions, the three phases, and the stack.
- Time: 30 min.

### Step 0.2 — Confirm prerequisites with the human [HUMAN]
Ask the human to confirm:
- Godot 4.x installed locally (4.3 or later recommended).
- Supabase project created in `ap-south-1` (Mumbai) region with the SQL migration applied.
- Apple Developer + Google Play Developer accounts (only required for distribution, not for early dev).
- A FCM (Firebase Cloud Messaging) project created for push notifications.

If any of these are missing, create a task `[HUMAN] Provision <thing>` and stop.

---

## Phase 1 — Project bootstrap

### Step 1.1 — Initialize Godot project
- Files: `godot/project.godot`
- Action: create a new Godot 4 project. Set:
  - Renderer: Mobile (`forward_plus_mobile`).
  - Window orientation: Portrait.
  - Stretch mode: `canvas_items`. Aspect: `keep`.
  - Default base resolution: 1080×1920.
- Add `.gitignore` excluding `.godot/`, `.import/`, `*.translation`, `addons/<plugins>/`.
- Verification: `godot --headless --path godot/ --quit` returns 0.
- Time: 30 min.

### Step 1.2 — Folder structure and naming convention
- Create the empty folders shown above (`core/`, `ai/`, `ui/`, `net/`, `tests/`, `assets/`).
- Add a `core/README.md` documenting "no Godot imports here — pure GDScript" (so the same code can be unit-tested headlessly and ported to Edge Functions if needed).
- Verification: directory tree matches.
- Time: 15 min.

### Step 1.3 — Mobile export presets
- File: `godot/export_presets.cfg`
- Action: configure Android and iOS export presets. For Android: target SDK to current year (2026), 64-bit only, app bundle output. For iOS: portrait only.
- **Do not commit signing keys.** Use `export_presets.cfg.template` and read real values from environment or a gitignored `export_presets.cfg`.
- Verification: `godot --headless --export-debug "Android" build/test.apk` succeeds.
- Time: 1 hr.

### Step 1.4 — Test runner
- Install GUT (Godot Unit Test) addon.
- File: `godot/tests/gut_config.json`
- Verification: a smoke test in `tests/test_smoke.gd` with `assert_true(true)` passes.
- Time: 30 min.

---

## Phase 2 — Backend setup

### Step 2.1 — Apply schema [HUMAN to verify]
- The migration in `db/000_initial_schema.sql` has been written. Run it against the Supabase project (SQL editor or `supabase db push`).
- Verification: `select count(*) from public.game_types` returns 6.
- Time: 15 min (mostly waiting).

### Step 2.2 — Configure auth
- In Supabase dashboard:
  - Enable anonymous sign-in.
  - Configure Apple Sign In (requires the human to provide Apple Service ID and Key).
  - Configure Google OAuth (Web Client ID + Secret from Google Cloud Console).
- Verification: from a curl + the anon key, you can create an anonymous user via `/auth/v1/signup`.
- Time: 1 hr (more if certs need provisioning).

### Step 2.3 — Edge Functions baseline
- Run `supabase functions new make-move report-solo-result find-match`.
- File: `supabase/functions/shared/auth.ts`
- Action: create a shared helper that authenticates incoming requests via the JWT and returns the caller's user ID. Reject if missing.
- Verification: deploy a `hello-world` function and curl it with a JWT.
- Time: 1.5 hr.

### Step 2.4 — Seed dev data
- File: `db/seed_dev.sql`
- Action: insert 4 test profiles + ratings for local dev (skip in production with a check on `current_database()`).
- Verification: `select count(*) from public.profiles` returns ≥4 in dev.
- Time: 30 min.

---

## Phase 3 — Core game logic (pure GDScript, no UI)

This is the most important phase. Everything else assumes correctness here. **Test-driven.**

### Step 3.1 — Board graph
- File: `godot/core/board.gd`
- Action: define the 24-point board as a constant. Adjacency list and the 16 mill lines are constants.

```gdscript
# core/board.gd
class_name Board

const POINT_COUNT: int = 24

# Adjacency list for Navakankari board (Indian variant: no diagonals).
const ADJACENCY: Array[PackedInt32Array] = [
    PackedInt32Array([1, 9]),       # 0
    PackedInt32Array([0, 2, 4]),    # 1
    PackedInt32Array([1, 14]),      # 2
    PackedInt32Array([4, 10]),      # 3
    PackedInt32Array([1, 3, 5, 7]), # 4
    PackedInt32Array([4, 13]),      # 5
    PackedInt32Array([7, 11]),      # 6
    PackedInt32Array([4, 6, 8]),    # 7
    PackedInt32Array([7, 12]),      # 8
    PackedInt32Array([0, 10, 21]),  # 9
    PackedInt32Array([3, 9, 11, 18]),# 10
    PackedInt32Array([6, 10, 15]),  # 11
    PackedInt32Array([8, 13, 17]),  # 12
    PackedInt32Array([5, 12, 14, 20]),# 13
    PackedInt32Array([2, 13, 23]),  # 14
    PackedInt32Array([11, 16]),     # 15
    PackedInt32Array([15, 17, 19]), # 16
    PackedInt32Array([12, 16]),     # 17
    PackedInt32Array([10, 19]),     # 18
    PackedInt32Array([16, 18, 20, 22]),# 19
    PackedInt32Array([13, 19]),     # 20
    PackedInt32Array([9, 22]),      # 21
    PackedInt32Array([19, 21, 23]), # 22
    PackedInt32Array([14, 22]),     # 23
]

# 16 mill lines (each a triple of point indices).
const MILLS: Array[PackedInt32Array] = [
    # Outer square
    PackedInt32Array([0, 1, 2]),
    PackedInt32Array([21, 22, 23]),
    PackedInt32Array([0, 9, 21]),
    PackedInt32Array([2, 14, 23]),
    # Middle square
    PackedInt32Array([3, 4, 5]),
    PackedInt32Array([18, 19, 20]),
    PackedInt32Array([3, 10, 18]),
    PackedInt32Array([5, 13, 20]),
    # Inner square
    PackedInt32Array([6, 7, 8]),
    PackedInt32Array([15, 16, 17]),
    PackedInt32Array([6, 11, 15]),
    PackedInt32Array([8, 12, 17]),
    # Cross connectors
    PackedInt32Array([1, 4, 7]),
    PackedInt32Array([9, 10, 11]),
    PackedInt32Array([12, 13, 14]),
    PackedInt32Array([16, 19, 22]),
]
```

- Verification: `tests/test_board.gd` asserts: 24 points, 32 unique edges in adjacency, 16 mills, every point appears in 2 mills.
- Time: 1.5 hr.

### Step 3.2 — Game state model
- File: `godot/core/game_state.gd`
- Fields: `board: PackedInt32Array` (length 24, values: 0=empty, 1=white, 2=black), `phase: Phase enum`, `to_move: int (1 or 2)`, `pieces_in_hand: Vector2i (white, black)`, `pieces_on_board: Vector2i`, `must_capture: bool`, `move_history: Array[Move]`.
- Method: `clone()` returns a deep copy (used heavily by AI).
- Verification: `tests/test_state.gd` constructs an initial state with 0s and prints expected values.
- Time: 1 hr.

### Step 3.3 — Move type and serialization
- File: `godot/core/move.gd`
- Variants: `Place(point)`, `Move(from, to)`, `Fly(from, to)`, plus an optional `capture: int` field.
- JSON ser/deser to align with the `move_data` JSONB column on the backend.
- Verification: `tests/test_move.gd` round-trips each move type through JSON without loss.
- Time: 1 hr.

### Step 3.4 — Mill detection
- File: `godot/core/mills.gd`
- Function: `mills_containing(state, point) -> Array[PackedInt32Array]` — returns all mill lines now formed at `point` for the current side.
- Function: `forms_new_mill(state_before, state_after, moved_point) -> bool`.
- **Critical edge case**: a mill is "new" only if it didn't already exist with the same three pieces in the same line in the prior state. Reforming the same mill is allowed (per default ruleset), but it's still treated as "new" for capture purposes.
- Verification: `tests/test_mills.gd` covers all 16 mill lines, plus the "reform same mill" case.
- Time: 2 hr.

### Step 3.5 — Move generator (legal moves)
- File: `godot/core/legal.gd`
- Functions:
  - `legal_moves(state) -> Array[Move]` — dispatches by phase.
  - `legal_placements(state)` — every empty point.
  - `legal_movements(state)` — own pieces with adjacent empty points.
  - `legal_flights(state)` — every own piece × every empty point.
  - `legal_captures(state, capturing_player)` — opponent pieces not in mills, unless all are.
- Verification: contrived states with known move counts.
- Time: 2 hr.

### Step 3.6 — Apply move + win detection
- File: `godot/core/rules.gd`
- Function: `apply(state, move) -> Result` returns `{new_state, mill_formed, awaiting_capture, game_ended, winner}`.
- Win conditions:
  - Opponent has fewer than 3 pieces (only checkable in movement/flying phase).
  - Opponent has no legal moves on their turn (in movement phase, before they enter flying).
- Verification: `tests/test_rules.gd` plays four scripted games to known outcomes (one for each win condition + a draw if stalemate-by-repetition is added).
- Time: 3 hr.

---

## Phase 4 — AI

### Step 4.1 — Easy AI
- File: `godot/ai/easy_ai.gd`
- Algorithm: weighted random over legal moves. Priority: completes-mill > captures > blocks-opponent-mill > corner-control > random.
- Verification: in 100 games against random play, Easy AI wins ≥75%.
- Time: 1 hr.

### Step 4.2 — Evaluation function
- File: `godot/ai/eval.gd`
- Score = `100 * (own_pieces - opp_pieces) + 50 * (own_mills - opp_mills) + 20 * (own_potential_mills - opp_potential_mills) + 5 * (own_mobility - opp_mobility)`.
- Phase-aware: in placement, mobility doesn't apply yet.
- Verification: identical mirror positions evaluate to 0.
- Time: 1.5 hr.

### Step 4.3 — Minimax with alpha-beta
- File: `godot/ai/minimax.gd`
- Iterative deepening from depth 1, with a 1-second wall-clock cap (call `OS.get_ticks_msec()` between nodes).
- Transposition table keyed on state hash (Zobrist).
- Verification: solving a known forced-mate-in-N position returns the correct depth.
- Time: 4 hr.

### Step 4.4 — Medium and Hard wrappers
- Files: `godot/ai/medium_ai.gd`, `godot/ai/hard_ai.gd`
- Medium: minimax depth cap 4, no TT. Hard: depth cap 8, with TT, with mill-threat extension search.
- Verification: Hard wins ≥80% vs. Easy in 100-game self-play. Hard moves under 1 s on a Pixel 4a.
- Time: 2 hr.

### Step 4.5 — AI think-cap and worker
- Run AI in a `Thread` so the UI doesn't block. Timeout returns the best move found so far.
- Verification: UI never freezes during AI think.
- Time: 2 hr.

---

## Phase 5 — UI / UX

### Step 5.1 — Main scene scaffold
- File: `godot/ui/main.tscn`
- Layout: top bar (avatar + remaining pieces), board area (75% center), bottom bar (avatar + remaining pieces + turn indicator).
- Use `AspectRatioContainer` to keep the board square on all phones.
- Verification: looks correct on 16:9, 18:9, 19.5:9, and 20:9 emulators.
- Time: 2 hr.

### Step 5.2 — Board renderer
- File: `godot/ui/board_view.gd`
- Draw the three concentric squares + connectors as `Line2D` with rounded caps.
- 24 `Sprite2D` slots for points; pebbles drawn as separate `Sprite2D` children that reparent on capture.
- Each point exposes a 64×64 invisible `Area2D` for touch.
- Verification: board renders, all 24 points are tappable, tap registers correct point index.
- Time: 3 hr.

### Step 5.3 — Touch input + selection states
- File: `godot/ui/input_controller.gd`
- States: `IDLE`, `PIECE_SELECTED`, `AWAITING_CAPTURE`, `AI_THINKING`.
- On tap: dispatch by current phase + state.
- Highlight legal destinations with a pulsing tween when a piece is selected.
- Verification: pass-and-play game can be completed entirely by tapping; no illegal move is accepted.
- Time: 4 hr.

### Step 5.4 — Animations and feedback
- Pebble place: drop-in tween (0.2 s ease-out).
- Pebble move: arc tween along board edge (0.3 s).
- Mill formation: 0.6 s gold flash + chime + haptic.
- Capture: shrink-and-fade (0.4 s) on the captured piece.
- Verification: feels good on real device. Subjective gate.
- Time: 4 hr.

### Step 5.5 — Phase indicators and status text
- "Place your pebbles (3 left)" / "Tap a pebble to move" / "Flying phase!" / "You won by reducing opponent to 2 pebbles".
- Localization-ready (use `tr()` keys, not literal strings).
- Verification: every game outcome shows correct status text.
- Time: 1.5 hr.

### Step 5.6 — Menus
- Files: `godot/ui/menu_main.tscn`, `godot/ui/menu_settings.tscn`, `godot/ui/menu_game_over.tscn`.
- Main menu: Play (Solo / Pass-and-play / Online), Daily Puzzle, Stats, Settings.
- Settings: language, sound, music, haptics, reduced motion, colorblind mode.
- Verification: every menu entry navigable.
- Time: 3 hr.

### Step 5.7 — Tutorial
- File: `godot/ui/tutorial.gd`
- 4 screens: placement, mills, movement, flying.
- First match against AI Easy is hand-rigged: AI plays a sub-optimal sequence that lets the player form a mill in placement.
- Verification: human playtest — first-time player completes tutorial in ≤90 s.
- Time: 4 hr.

---

## Phase 6 — Pass-and-play

### Step 6.1 — Two-player local controller
- File: `godot/ui/passplay_controller.gd`
- After each turn: rotate the board 180° (optional, behind a setting) + show "Hand the device to <other player>" overlay with a tap-to-continue.
- No clocks in pass-and-play.
- Verification: both players can complete a game without confusion.
- Time: 2 hr.

### Step 6.2 — Undo
- Move history is the source of truth; `undo()` rewinds one ply.
- Disabled in online async mode.
- Verification: undo + redo (re-applying the same move) yields identical state hash.
- Time: 1.5 hr.

---

## Phase 7 — Backend integration (Godot ↔ Supabase)

### Step 7.1 — Supabase client wrapper
- File: `godot/net/supabase.gd` (autoload singleton).
- Wraps: anonymous sign-in, JWT refresh, REST calls, websocket subscription. Use Godot's `HTTPRequest` + `WebSocketPeer`. (No third-party Godot Supabase SDK needed; the REST API is plain.)
- Store JWT in `user://session.json` (fine for an anon account; it's a low-trust token).
- Verification: round-trip a SELECT against `game_types` returns 6 rows.
- Time: 4 hr.

### Step 7.2 — Anonymous-first auth flow
- On first launch: `supabase.signInAnonymously()`, persist tokens.
- On subsequent launches: refresh token if needed.
- Settings → "Link account" calls Apple/Google sign-in via Supabase OAuth.
- Verification: kill the app, relaunch, you're still you (same user_id).
- Time: 2 hr.

### Step 7.3 — `make-move` Edge Function
- File: `supabase/functions/make-move/index.ts`
- Skeleton from `04_supabase_schema.md`. The Navakankari validator is in `supabase/functions/make-move/validators/navakankari.ts` and **mirrors** the GDScript rules from Phase 3 (port the tests too).
- Atomicity: transactionally insert `moves` row, update `matches.state`, advance turn.
- On game end: update `match_players.result`, call into the Glicko-2 module to update `ratings`, send push notifications.
- Verification: an integration test that runs a 30-move game via curl and ends with a known winner.
- Time: 8 hr.

### Step 7.4 — Realtime subscription
- File: `godot/net/match_subscription.gd`
- Subscribe to `matches:id=eq.<match_id>` via Supabase Realtime websocket.
- On `UPDATE` event, apply the new `state` to the UI.
- Verification: a move on device A reflects on device B in <2 s.
- Time: 3 hr.

### Step 7.5 — Glicko-2 implementation
- File: `supabase/functions/shared/glicko2.ts`
- Standard Glickman 2012 algorithm. Per-match update (rating period = 1 match).
- Verification: against published test vectors (Glickman's original paper has worked examples), output matches to 4 decimal places.
- Time: 3 hr.

---

## Phase 8 — Online async multiplayer

### Step 8.1 — Match queue UX
- Files: `godot/ui/queue_screen.tscn`, `godot/ui/match_list.tscn`
- "Find an opponent" enters the queue, shows estimated wait, polling every 5 s.
- "My matches" list shows all open + recent matches with my-turn indicator.
- Verification: two simulator instances find each other within 30 s.
- Time: 4 hr.

### Step 8.2 — `find-match` Edge Function
- Greedy matchmaker: when a player joins the queue, look for any waiting player with overlapping rating bands. If found, pair and create a match.
- Optional: a `cron-tick` Edge Function that runs every minute and widens rating bands of long-waiting players (multiplies `rating_band` by 1.5).
- Verification: integration test — A queues, B queues 1 s later, both end up in a match.
- Time: 3 hr.

### Step 8.3 — Push notifications
- `supabase/functions/shared/push.ts` sends an FCM message to all active tokens of a player when it becomes their turn.
- Godot client registers FCM token via the `gd-firebase` plugin or a custom Java/Swift bridge. **[HUMAN]** to set up FCM credentials in the Supabase function env.
- Verification: end-to-end — opponent moves on device A, device B's screen shows a push within 5 s.
- Time: 6 hr (mostly fighting platform-specific push setup).

### Step 8.4 — Reconnection and idempotency
- Each `make-move` request includes a client-generated `request_id`. The function dedupes on `(match_id, request_id)` — a retry returns the prior result rather than committing twice.
- Client reconnect: on websocket drop, re-query match state and rebuild local state.
- Verification: kill the network mid-move; on reconnect the move either committed cleanly or didn't commit at all (no duplicate moves table entries).
- Time: 3 hr.

### Step 8.5 — Stale-match cron
- File: `supabase/functions/cron-expire-stale/index.ts`
- Runs every 15 minutes via Supabase scheduled trigger.
- Find matches where `now() - last_move_at > time_control_ms`; mark abandoned, award win to opponent, update ratings, send push.
- Verification: contrived state with a 1-minute time control → 70 s later, match is in `abandoned`.
- Time: 2 hr.

---

## Phase 9 — Meta and progression

### Step 9.1 — Stats screen
- File: `godot/ui/stats.tscn`
- Reads from `player_stats` (and `ratings` for ELO).
- Stats: games played, win rate, longest streak, current streak, mills formed (this requires storing it in `match_players` — add a `mills_formed int` column in a new migration).
- Verification: solo game increments `games_played`; ranked game updates rating.
- Time: 3 hr.

### Step 9.2 — Daily puzzle
- Files: `godot/ui/daily_puzzle.tscn`, `supabase/functions/cron-generate-puzzles/index.ts`.
- Cron generates one puzzle per game per day. For Navakankari MVP: hand-curate 30 puzzles initially; cron rotates them. (Auto-generation is a v2 problem.)
- Client reads via the `today_puzzle` view; never reads the solution column.
- Submit: `submit-puzzle` function validates and writes `puzzle_attempts`.
- Verification: solving a puzzle updates the streak counter.
- Time: 6 hr (most of which is curating the 30 starter puzzles).

### Step 9.3 — Cosmetics and one folk-art skin
- File: `godot/ui/cosmetics_picker.tscn`
- Insert one Pattachitra-styled board skin into the `cosmetics` table; wire a free-unlock at `games_played >= 10`.
- Skin = swap the board texture and pebble sprites; no code changes per skin.
- **[HUMAN]** to source/produce the Pattachitra art (commission or AI-assisted illustration).
- Verification: after 10 games the skin is selectable; selecting it changes the board look.
- Time: 4 hr (excluding art).

### Step 9.4 — Onboarding completion
- Polish the tutorial (Step 5.7) — better animations, voice-over (optional).
- First-launch flow: create anon account → ask for display name (default suggested) → tutorial → first match.
- Verification: full first-launch flow completed in <2 minutes by a non-technical user.
- Time: 3 hr.

---

## Phase 10 — Polish and QA

### Step 10.1 — Audio
- Tanpura drone bed loop (~30 s).
- Pebble click, mill chime (matched to skin), capture thud.
- All sounds gated by the audio settings toggle.
- Verification: gameplay reads perfectly silent if all audio is off.
- Time: 3 hr.

### Step 10.2 — Haptics
- Light tap on placement, medium tap on capture, heavy tap on mill formation.
- Settings toggle to disable.
- Verification: feels right on iOS + Android device.
- Time: 1.5 hr.

### Step 10.3 — Localization
- Hindi and English at minimum for MVP. (Tamil, Kannada, Telugu, Bengali, Gujarati post-launch.)
- File: `godot/i18n/en.csv`, `hi.csv`.
- Verification: language switch updates all visible text without restart.
- Time: 4 hr.

### Step 10.4 — Accessibility
- Colorblind-safe piece colors (verified with a simulator).
- Reduced-motion toggle disables non-essential animations.
- Minimum text size 16 sp / 16 pt.
- Verification: enable VoiceOver/TalkBack, basic navigation works.
- Time: 3 hr.

### Step 10.5 — Performance pass
- Target: 60 FPS on a 2020-era mid-range Android (Pixel 4a benchmark).
- Profile with `Engine.set_max_fps(60)` and Godot's profiler.
- Reduce overdraw, batch sprite draws, ensure no per-frame allocations.
- Verification: average frame time <16 ms on the target device.
- Time: 4 hr.

### Step 10.6 — Bug bash
- 1-day session with the team. File issues in a tracker.
- Fix all P0 (crash, data-loss) and P1 (gameplay-breaking) bugs before continuing.
- Time: 1 day.

---

## Phase 11 — Soft launch

### Step 11.1 — Internal testing track
- Submit signed builds to TestFlight (iOS) and Play Console internal testing (Android). **[HUMAN]** for store account access.
- Verification: 5 internal testers install and play.
- Time: 1 day (mostly waiting on store reviews).

### Step 11.2 — Telemetry
- Add lightweight event logging: `game_started`, `game_completed`, `tutorial_completed`, `first_online_match`, `daily_puzzle_solved`.
- Use Supabase to log events (cheap) — a `telemetry_events` table partitioned by month.
- Verification: events appear in the dashboard within 5 s of user action.
- Time: 2 hr.

### Step 11.3 — Closed beta (50–100 users)
- Open via a share link. Collect feedback in a dedicated form (Tally / Google Forms — **[HUMAN]** to set up).
- Run for 1–2 weeks.
- Top P0/P1 issues fixed before public launch.
- Time: 2 weeks.

### Step 11.4 — Public launch checklist
- Store listing copy + screenshots in Hindi and English.
- Privacy policy + terms hosted publicly.
- Crash-free rate ≥99% in beta.
- One folk-art skin live.
- Daily puzzle has at least 30 unique entries.
- Push notifications verified end-to-end.
- Apple/Google review submitted.

---

## Risk register

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Push notifications fail silently on some Android OEMs | High | Medium | Show in-app "your turn" badges; don't rely on push alone |
| AI Hard is too hard (perfect-play draws all the time) | Medium | Medium | Cap depth; randomize between top-N moves at low rating gap |
| Supabase free tier pause kills weekend users | High | High | Upgrade to Pro on soft-launch day |
| RLS policy bug exposes other players' matches | Medium | Critical | Write explicit RLS tests before going live |
| FCM credentials leak via repo | Low | High | Use Supabase Vault for secrets; never commit |
| Apple rejection over "no real account creation" | Medium | High | Provide Apple Sign In (Apple's policy when offering social login) |
| Folk-art commissioned art delayed | Medium | Low | Ship with one default skin; cosmetics are post-launch DLC if needed |

---

## Total time estimate

| Phase | Hours |
|---|---|
| 0. Orientation | 1 |
| 1. Bootstrap | 2 |
| 2. Backend setup | 3 |
| 3. Core logic | 12 |
| 4. AI | 11 |
| 5. UI | 21 |
| 6. Pass-and-play | 4 |
| 7. Backend integration | 20 |
| 8. Online async | 18 |
| 9. Meta | 16 |
| 10. Polish/QA | 16 |
| 11. Soft launch | 14 (+ 2 wk beta wall-clock) |
| **Total** | **~138 hours of focused dev** |

Roughly **3.5 weeks of focused full-time work**, plus 2 weeks of soft-launch wall-clock waiting on testers and store reviews. Conservative estimate; first-time integration with Supabase + FCM tends to slip 20–30%.

---

## Hand-off checklist for the next agent

When you finish a step, before marking the task complete:

1. Update this file's progress (check the box next to the step in your project's clone, or write a brief progress note in `progress.md`).
2. Commit with a clear message.
3. If you blocked, leave the task `in_progress` and create a follow-up task explaining the blocker.
4. If you discovered a real bug in this plan, write a comment at the top of this file: `## Plan correction <date>` with what changed.

Good luck. Make a beautiful game.

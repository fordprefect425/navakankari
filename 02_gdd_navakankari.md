# Navakankari — Game Design Document (v0.1)

*Game #1 in the India Classical Games suite. Working title: **Navakankari** (Sanskrit, "nine pebbles"). Regional names: Daadi (Telugu), Saalu Mane Ata / Char-Par (Kannada), Navkakri (Gujarati).*

---

## 1. Pitch

A two-player Indian alignment game played on three concentric squares — place nine pebbles, form three-in-a-row "mills" to capture opponents, last player with three pebbles wins. Family-friendly, tea-break short, infinitely re-skinnable in regional folk-art styles.

## 2. Why this game first

This is the simplest game in the six-game shortlist (lowest complexity, smallest state, least polish needed to feel finished). Building it first gives us a working **end-to-end product**: accounts, online async backend, pass-and-play UX, AI difficulty curve, and cosmetic system. Every subsequent game in the suite reuses that platform.

Target MVP: 2–3 weeks of dev plus 1–2 weeks of platform setup.

## 3. Core loop (30-second test)

```
1. ACTION    → Tap a point to place / select-and-move a pebble
2. FEEDBACK  → Pebble snaps to point; if it forms a mill, board flashes
                + chime; opponent piece marked for capture
3. REWARD    → Capture animation, score tick, shrinking opponent count
4. REPEAT    → Opponent's turn; one tap closer to victory or to flying phase
```

The capture moment is the dopamine beat. We design the whole game to make mill formation feel *satisfying* — animation, sound, and a brief visual celebration without breaking pace.

## 4. Mechanics

### Board

- 24 playable points where lines meet on three concentric squares with four cross-line connectors (a graph, not a grid).
- Adjacency is fixed and small (most points have 2–4 neighbors).

### Pieces

- Each player gets 9 pebbles. Visual styling per skin (cowries, neem seeds, marble pieces).

### Phases

| # | Phase | Trigger | Move type |
|---|---|---|---|
| 1 | **Placement** | Game start | Place one piece on any vacant point |
| 2 | **Movement** | Both players placed all 9 | Move one piece to an adjacent vacant point |
| 3 | **Flying** | A player drops to 3 pieces | That player can "fly" a piece to *any* vacant point |

### Mills (capture mechanic)

A "mill" is three of your pieces aligned on one of the board's 16 lines. Forming a mill (placing or moving the third piece into line) lets you remove **one** of the opponent's pieces — but a piece in an opponent's mill is protected unless **all** their pieces are in mills.

### Win conditions

A player loses when **either**:
- They have fewer than 3 pieces left (can't form mills any more), **or**
- They have no legal moves on their turn (in Movement phase, before they enter Flying).

### Rules variants we will support

The game has more regional variation than people think. We ship one canonical rule set and expose the rest as toggles.

| Variant | Default | Notes |
|---|---|---|
| Mill-piece protection | ON | Can't capture a piece inside an opponent's mill (unless all their pieces are in mills) |
| Re-mill on same line | OFF (most strict) | Some traditions allow; off keeps games shorter |
| Flying phase | ON at 3 pieces | Some variants only allow flying at 2 pieces; we ship 3 |
| Diagonal connectors | OFF | The Indian Navakankari board typically has the 4 cardinal connectors only; some Nine Men's Morris variants add diagonals |

## 5. AI design

| Tier | Algorithm | Approx. ELO | Build cost |
|---|---|---|---|
| **Easy** | Weighted random legal moves: mill-formation > capture > corner-control > random | ~600 | 1 day |
| **Medium** | Minimax with alpha-beta, depth 4–5, hand-tuned eval | ~1100 | 3–4 days |
| **Hard** | Minimax depth 7+ with transposition table, mill-threat pattern recognition | ~1500 | 1 week |

Navakankari is a theoretically solved game (perfect play is a draw). We deliberately cap "Hard" below perfect play so it remains beatable and fun. No ML needed — classical search is fast enough on mobile CPU.

**Eval function ideas**: pieces on board, number of mills formed, number of *potential* mills (two-in-a-row with empty third), piece mobility (count of legal moves), opponent-piece-in-mill blockers.

**Move-think cap on mobile**: 1 second wall-clock per AI move on Hard, with iterative deepening so the bot moves smoothly even mid-thought.

## 6. UX / Touch design

### Layout

- Portrait-first (one-handed phone use). Landscape supported but not optimized.
- Board takes the central 75% of the screen. Top: opponent pieces remaining + avatar + clock. Bottom: your pieces remaining + your turn indicator.
- A "pebble bank" along the bottom in placement phase shows remaining pieces to place.

### Hit targets

- Each of the 24 points exposes a **64×64 px** invisible touch target (the visible pebble can be smaller, e.g. 40×40, for aesthetics). Mobile-games skill mandates 44×44 minimum; we go larger.
- Snap-to-point: anywhere within ~80 px of a point during a drag snaps to it.

### Interaction grammar

- **Placement phase**: Tap point → place. No confirmation needed; placement is fast.
- **Movement phase**: Tap your pebble → it lights up; legal-destination points highlight with a pulse → tap one to move. Tap the piece again to deselect.
- **Flying phase**: Same as movement, but *all* empty points highlight as legal.
- **Mill formed**: 0.6 s celebration (gold flash on the line, chime, haptic). Then the player taps any opponent piece to capture; uncapturable pieces (in mills) are visually dimmed.

### Accessibility

- Colorblind-safe piece colors with optional shape differentiator (circle vs hexagon).
- Reduced-motion toggle disables the mill flash animation.
- High-contrast skin available.
- Optional sound effects independent of music.

### Pacing tools

- "Undo last move" available **only** in solo and pass-and-play; never in online async (would let players take back moves the opponent already saw).
- Move history visible on a side drawer for analysis.

## 7. Multiplayer design

### Modes (locked per project decision)

| Mode | Use case | Build cost |
|---|---|---|
| **Solo vs AI** | Default for first-time users, practice | Lowest — pure client |
| **Pass-and-play** | Living-room, family, two-on-one-phone | Lowest — pure client |
| **Online async** | Real opponents on chess.com tempo | Medium — needs backend |

Realtime online is **deliberately out of scope** for v1 of the suite.

### Async match flow

1. Player taps "Online match" → matchmaking finds an opponent (random by ELO) or invites a friend.
2. Match created on backend. State = JSON of board, turn, history, players, clocks.
3. Each move POSTs to backend; backend pushes to opponent.
4. **24-hour move timer** (configurable per match: 1h / 24h / 3 days). Timer expires → forfeit.
5. **Push notification** on opponent's turn. Snooze settings per device.
6. Player can have **up to 10 concurrent matches** running.

### State model

```
match {
  id, players[2], board[24], turn, phase, history[],
  clocks { white_remaining_ms, black_remaining_ms, last_move_at },
  settings { time_control, ruleset_variant }
}
```

Tiny payloads (<2 KB per match). Backend cost will be dominated by push notifications, not bandwidth.

## 8. Progression and meta

The game is shallow strategically by design. Long-term retention comes from **meta**, not depth.

### Player meta

- **ELO rating** (Glicko-2 preferred — handles infrequent players better on async).
- **Daily puzzle**: "Mill in 2", "Mill in 3", "Survive with 3 pieces" — solvable in <1 minute. Streak counter. This is the daily-return hook.
- **Stats**: games played, win rate, longest streak, mills formed, average game length.
- **Achievements**: "First mill", "Untouchable" (win without losing a piece), "Houdini" (win after dropping to 3 pieces).

### Cosmetics

- **Board skins** in Indian folk-art styles: Madhubani (Bihar), Warli (Maharashtra), Pattachitra (Odisha), Tanjore (Tamil Nadu), plain wood.
- **Piece skins**: cowry shells, neem seeds, polished stones, brass tokens.
- **Move chimes**: regional instrument samples (sitar pluck, tabla tick, ghatam tap).

Two unlock paths: free unlock by playing N games, or IAP (₹49–199 per skin).

### Onboarding

- 4-screen tutorial covering placement / movement / mill / flying phase. Skippable but not by default.
- First match against "Easy" AI is hand-rigged: opponent makes a sub-optimal move that lets the player form their first mill. Confidence boost.

## 9. Art direction

- **Identity**: Indian folk-art-derived but consistent. Warm earthy palette (terracotta, indigo, mustard, ivory), not the neon-saturated look of typical mobile games.
- **Default skin**: Pattachitra-inspired (Odisha). Bold linework, warm reds, hand-drawn feel.
- **Logo / wordmark**: Devanagari + Latin lockup; "नवकंकरी / Navakankari".
- **In-game text**: Latin English by default; Hindi/Tamil/Kannada/Telugu/Bengali/Gujarati selectable.
- **No clutter**: chrome, scoreboards, and ads (if any) live outside the play area.

## 10. Audio

- **Ambient bed**: 30-second loop of low tanpura drone + occasional birdsong. Volume duckable.
- **Move sound**: tactile pebble click; varies subtly by skin (stone vs cowry vs metal).
- **Mill sound**: short major-key chime tied to a regional instrument matching the board skin.
- **Capture sound**: a soft thud, deliberately not triumphant — the satisfaction is the visual mill, not the capture.
- **Music** is optional; many mobile-game players play muted. The core game must read perfectly silent.

## 11. Production plan (Navakankari only)

| Week | Goal |
|---|---|
| 1 | Godot scene, board graph, placement phase, basic input. Two-player local hot-seat playable. |
| 2 | Movement + flying phases, mill detection, capture flow, win/loss. Solo vs AI Easy. |
| 3 | AI Medium and Hard. Polish: mill animation, sound, haptics. UI for menus. |
| 4 | Online async backend integration (assumes platform decision is locked). |
| 5 | Folk-art skin #1 (Pattachitra), settings, stats, daily puzzle. |
| 6 | QA, accessibility pass, soft launch. |

This is the **first** game; weeks 1–4 also build the platform that game #2 (Pallankuzhi) will reuse.

## 12. KPIs we'll track

- D1, D7, D30 retention.
- Average session length (target: 6–8 minutes — two games).
- Daily puzzle completion rate (target: >40% of DAU).
- Online async match completion rate (target: >70% — high abandonment is the async killer).
- Skin attach rate per player (free unlock + paid).

## 13. Anti-patterns to avoid

| Don't | Why |
|---|---|
| Force the player into online play | Many target users want a quick solo game on the bus |
| Build a daily-rewards casino loop | Disrespects the meditative tone we want |
| Long unskippable mill animations | Veteran players want fast pace |
| Ads inside a paid skin | Erodes trust; ads only on the free tier |
| "Energy" or stamina systems | Wrong genre; this is a thinking game, not a tap game |
| Realtime chat between strangers | Moderation cost is bad; pre-canned emotes only |

## 14. Open questions

1. Glicko-2 vs simple ELO for async — Glicko handles long inactivity better but the math is heavier.
2. Account model — anonymous device account first (with upgrade-to-Google/Apple) is more friendly than forcing signup.
3. Tutorial in **how many languages** at launch? English + Hindi probably.
4. Should friend invites use a **share-link** flow (deep link via WhatsApp) or in-app friend list? Share-link is much higher conversion for Indian audiences.
5. **Cross-game accounts** — assuming we ship as a single suite, when does the player *get* their account? At first launch, after first match, or only when they go online?

---

*Next: production breakdown into Godot scenes/scripts, plus the platform/backend architecture decision (Nakama/Firebase/Supabase).*

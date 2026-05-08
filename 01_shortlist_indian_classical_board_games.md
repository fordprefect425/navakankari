# Indian Classical Games — Mobile Shortlist (v1)

A curated set of six classical Indian board games to build for mobile (Godot 4), chosen for genre diversity, mobile-fit, and feasibility across solo-vs-AI, pass-and-play, and online-async multiplayer.

## Selection criteria

- **Genre diversity** — one strong representative per mechanic family (race, hunt, mancala, alignment, strategy, ladder).
- **Mobile-fit** — turn-based, low input complexity, clear board state, fits a phone screen.
- **All three MP modes feasible** — solo vs AI, pass-and-play, and online async.
- **Cultural anchoring** — each game is recognizably Indian, with regional variants and naming.

## The six games

### 1. Pachisi — Race / cross-and-circle

- **Region**: Pan-Indian; courtly version played by Akbar at Fatehpur Sikri (the original "human board" is still etched into the courtyard stone).
- **Players**: 2 or 4 (4-player is teams of 2 across the diagonal).
- **Core loop**: Roll cowries (binary dice — count of shells landing mouth-up gives 0–6), move one of four pieces along a cross-shaped track, return all four home. Capture opponents by landing on them, except on safe squares.
- **Mobile fit**: ★★★★★ — turn-based, dice-driven, familiar to anyone who has played Ludo (which is the British corruption of Pachisi).
- **AI difficulty**: Low — heuristic policy on piece selection (advance leader vs. catch laggard vs. capture) works well; no need for deep search.
- **Online async fit**: ★★★★★ — natural; one move every few hours is the original tempo.
- **Differentiator from Ludo**: cowry shells, team play (2v2), grace squares, capture bonuses, dual-piece pairing rules.
- **Godot build notes**: 2D scene tree, `Tween` for piece movement, board state ≈ small JSON for backend sync.

### 2. Aadu Puli Aatam — Hunt / asymmetric strategy

Also called Puli Meka (Telugu), Huli Gatta (Kannada), Bagh Chal (Nepali cousin). Goats vs. Tigers.

- **Region**: Tamil Nadu, Karnataka, Andhra; temple-floor versions across South India.
- **Players**: 2 — asymmetric (3 tigers vs. 15 goats).
- **Core loop**: Tigers try to "eat" goats by jumping over them onto an empty point (checkers-style). Goats try to surround tigers so they can't move. No dice, pure strategy. Goats placed in a placement phase first, then movement.
- **Mobile fit**: ★★★★ — short sessions (5–10 min), no randomness, satisfying tactical puzzle.
- **AI difficulty**: Medium–High — minimax with alpha-beta or MCTS works; branching factor smaller than chess but the asymmetry means you effectively need two AI personalities.
- **Online async fit**: ★★★★ — turn-based, small state.
- **Differentiator**: asymmetric two-sided design is rare on mobile; teaches positional thinking. Strong "two players, two phones, very different experiences" hook.
- **Godot build notes**: graph-based board (15 intersections, fixed adjacency); the legal-move generator and AI are the bulk of the work.

### 3. Pallankuzhi — Mancala / sowing

- **Region**: Tamil Nadu primary; variants across South India (Vamana Guntalu in Telugu, Ali Guli Mane in Kannada) and Sri Lanka.
- **Players**: 2 (some variants playable solo as a meditation/puzzle).
- **Core loop**: 14 pits (7 per player), seeds. Pick up all seeds from one of your pits, sow one in each subsequent pit clockwise. Capture under specific conditions (empty pit followed by full pit, etc., variant-dependent).
- **Mobile fit**: ★★★★★ — single-tap interaction, beautiful sowing animation, fast sessions (3–5 min).
- **AI difficulty**: Medium — alpha-beta to depth 8–10 is enough for "expert"; full game tree is tractable.
- **Online async fit**: ★★★★ — fits, though native pace is fast.
- **Differentiator**: rhythmic, meditative; the perfect "one game while waiting for chai" experience. Already has a competing app (Pallankuzhi on Google Play) — your edge is animation polish, regional variants, and async multiplayer.
- **Godot build notes**: 14-pit array data structure; sowing animation is the polish moment — consider stylized seed visuals (cowries, tamarind, neem).

### 4. Navakankari / Daadi — Alignment / mill

This is the Indian cousin of Nine Men's Morris. Names: Navakankari (Sanskrit, "nine pebbles"), Daadi (Telugu), Saalu Mane Ata or Char-Par (Kannada), Navkakri (Gujarati).

- **Region**: Pan-Indian, multiple regional names.
- **Players**: 2.
- **Core loop**: Three concentric squares, 24 intersection points. Phase 1: each player places 9 pieces. Phase 2: move pieces along lines to form "mills" (three in a row), capturing one of opponent's pieces per mill formed. Win when opponent has fewer than 3 pieces or no legal moves.
- **Mobile fit**: ★★★★★ — minimal board, very clean small-screen UI. The simplest UI of the six.
- **AI difficulty**: Low–Medium — game is solved theoretically (perfect play is a draw); you'd cap AI at "challenging" not "perfect" to keep it fun.
- **Online async fit**: ★★★★★.
- **Differentiator**: low complexity ceiling means you can layer cosmetics, themes, and folk-art reskins (Madhubani, Warli, Pattachitra) without breaking gameplay. Best vehicle for a visual-identity statement.
- **Godot build notes**: 24-point graph, simple state, fastest to ship of the six.

### 5. Chaturanga — Strategy / chess ancestor

- **Region**: Gupta-era India (~6th century CE); ancestor of modern chess via Persia → Arab world → Europe.
- **Players**: 2 (4-player variant: Chaturaji, with dice).
- **Core loop**: 8×8 board, piece types similar to chess. Key differences from modern chess: Gaja (elephant) moves like a modern bishop but with restricted squares in original variant; Nauka (boat) jumps two diagonally; no castling, no en passant, pawn promotion only to the piece type starting on that file.
- **Mobile fit**: ★★★ — same screen-density issue as chess; resolvable but Chaturaji (4-player) is much harder on small screens.
- **AI difficulty**: Very High — this is your hero engineering project. Reuse a chess engine architecture (alpha-beta + transposition tables + iterative deepening); piece movement differs.
- **Online async fit**: ★★★★★ — chess.com proves the model.
- **Differentiator**: marketing angle ("the game chess came from") + nationally proud framing. Educational hooks for schools.
- **Godot build notes**: ship 2P first, Chaturaji as a later expansion. Realistic timeline 4–6 months for a polished release.

### 6. Gyan Chaupar / Moksha Patam — Ladder / moral path

The original Snakes & Ladders. Jain and Hindu philosophical versions exist; the British took the secular skeleton and dropped the moralism.

- **Region**: Pan-Indian; Jain illustrated versions in Rajasthan, Hindu versions in Maharashtra and Karnataka.
- **Players**: 1 to N — really a family experience.
- **Core loop**: Roll dice (or cowries), move on a 9×10 numbered grid; ladders = virtues (faith, generosity, knowledge), snakes = vices (lust, anger, theft, pride). First to reach Moksha (square 100, or 72 in some variants) wins.
- **Mobile fit**: ★★★★ — but the gameplay itself is shallow. Value is in *content* and *visuals*.
- **AI difficulty**: Trivial (no decision-making in classic rules — pure dice).
- **Online async fit**: ★★★ — works but feels thin async.
- **Differentiator**: the cultural showcase title. Each square gets an illustration of the virtue or vice it originally represented. Educational distribution channels (schools, museums, cultural orgs) are obvious.
- **Godot build notes**: cheapest to build (1–2 weeks of code). Real cost is art and scholarship — get the original square meanings right (the Vaishnav, Jain, and Sufi versions differ).

## Comparison matrix

| Game | Genre | Players | Build complexity | AI difficulty | Cultural depth | MVP timeline |
|---|---|---|---|---|---|---|
| Pachisi | Race | 2 / 4 | Medium | Low | High | 4–6 wks |
| Aadu Puli Aatam | Hunt (asym) | 2 | Medium | High | High | 5–7 wks |
| Pallankuzhi | Mancala | 2 | Low–Medium | Medium | High | 3–5 wks |
| Navakankari | Alignment | 2 | Low | Low–Medium | Medium | 2–3 wks |
| Chaturanga | Strategy | 2 / 4 | High | Very High | Very High | 16+ wks |
| Gyan Chaupar | Ladder | 1+ | Low | Trivial | Very High | 1–2 wks dev + art |

## Suggested build order

The order is designed to validate the platform (backend, account system, async match queue, ELO/cosmetics) on a small game first, then expand toward the hero title.

1. **Navakankari** (wks 1–3) — Simplest game; serves as the platform proving ground. Ship online-async, accounts, friend invites, basic ELO.
2. **Pallankuzhi** (wks 4–8) — Reuses backend. First investment in animation polish.
3. **Gyan Chaupar** (wks 9–11) — Cheap dev, but invest 2–3 weeks of art/research on the moralistic illustrations. Free PR moment ("the original Snakes & Ladders, restored").
4. **Aadu Puli Aatam** (wks 12–18) — First real AI investment. Asymmetric design forces two distinct UX paths.
5. **Pachisi** (wks 19–24) — Toolkit is mature; this is the broadly recognizable title.
6. **Chaturanga** (wks 25–40+) — Hero title, after the platform is proven.

## Open questions to resolve before sprint 1

- **Backend** for online async — Firebase vs. Supabase vs. custom (Nakama is a nice middle ground for Godot).
- **App architecture** — single "Khel" suite app with all six games, or six separate apps? (My lean: single app — share login, ELO, cosmetics, and players.)
- **Monetization** — IAP cosmetics (folk-art skins per game), ad-supported, paid-up-front, or freemium with one game free?
- **Localization** — Hindi, Tamil, Kannada at launch, or English-only first?
- **Audio** — original instrumental tracks per game (regional instruments), or licensed?
- **Art direction** — single unified visual identity across all six, or each game in its regional folk-art style (Madhubani for one, Tanjore for another)?

## What we deliberately left out

- **Outdoor/physical games** (Kabaddi, Kho-Kho, Gilli Danda, Lagori) — these are on the Bharatiya Khel masterlist but don't translate to mobile board-game format.
- **Card games** (Ganjifa, Mendhicoot) — different category; revisit if we expand beyond board games.
- **Solitaire variants** — limited multiplayer hook.
- **Pagade/Chaupar split** — Pachisi family includes regional variants (Pagade in Karnataka, Chaupar in the north). Treat these as cosmetic/rule-variant DLC inside the Pachisi product, not separate games.
- **Chowka Bara / Ashta Chamma** — same race-family as Pachisi; merging them into Pachisi's variant set keeps the shortlist genre-diverse.

---

*Next: lock the open questions, then start a Game Design Doc for Navakankari (game #1) using the `game-design` skill.*

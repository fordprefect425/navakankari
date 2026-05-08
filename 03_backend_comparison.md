# Backend Architecture Decision — Supabase vs. Firebase vs. Nakama

*For the India Classical Games suite. Async multiplayer only — no realtime. Six games sharing one backend.*

## TL;DR

**For MVP through ~5–10K DAU: Supabase free tier.** It covers our usage with comfortable headroom, gives us Postgres (easy to debug, easy to query), and Edge Functions handle push notifications. Plan to upgrade to Pro ($25/mo) when we cross the free-tier ceilings.

Nakama is a great backend, but it solves problems we don't have (realtime matchmaking, persistent presence, lobby systems). For async board games, those features go unused.

## The math on free tiers (this is the headline)

For our specific workload — async board games, <2 KB match state, two players exchanging ~30 moves over hours/days — both Supabase and Firebase free tiers fit comfortably.

### What 1,000 DAU actually consumes

Modeling assumptions: 1,000 DAU, each player active in ~5 concurrent async matches, makes ~10 moves/day, opens the app ~3×/day to check matches.

| Resource | Daily usage | Supabase free limit | Firebase free limit |
|---|---|---|---|
| Database reads | ~30K (3 opens × 5 matches × 2 reads) | unlimited API requests | 50K/day ✓ |
| Database writes | ~10K (10 moves) | unlimited API requests | 20K/day ✓ |
| Stored game state | ~10 MB (1K × 5 × 2 KB) | 500 MB ✓ | 1 GB ✓ |
| Egress | ~500 MB/month | 10 GB/month ✓ | 10 GB/month ✓ |
| MAU | 1,000 | 50,000 ✓ | (no MAU cap) ✓ |

We're at **~2% of the Supabase free tier ceiling on every dimension**. Even at **10× our MVP scale (10K DAU)**, we'd still fit on Supabase free.

The number that breaks first on Firebase is the **20K daily writes** — at scale we'd cross it before Supabase. Supabase has unlimited API calls; you only pay for storage, bandwidth, and database compute.

## Side-by-side comparison

| | **Supabase** | **Firebase** | **Nakama** |
|---|---|---|---|
| **Free tier MVP-ready?** | Yes, comfortably | Yes, but tight on writes at scale | No — minimum cost |
| **Free tier headline** | 500 MB DB, 50K MAU, 10 GB egress, unlimited API | 1 GB Firestore, 50K reads/day, 20K writes/day, 10 GB egress | n/a (self-host = $10/mo VPS) |
| **Paid tier entry** | $25/mo Pro | Pay-as-you-go (Blaze) | $10/mo self-host or $600/mo Heroic Cloud |
| **Database** | Postgres (SQL) | Firestore (NoSQL) | Postgres or CockroachDB |
| **Auth providers** | Email, OAuth (Google/Apple/etc), magic link, anonymous | Email, OAuth, anonymous, phone | Built-in: device, email, social |
| **Realtime** | Yes (Postgres CDC) — optional | Yes (Firestore listeners) | Yes (websockets, presence) |
| **Push notifications** | Edge Function → FCM/APNs | Native FCM integration | Plugin or self-rolled |
| **Matchmaking** | Build it (SQL queries) | Build it (Cloud Functions) | Built-in primitive |
| **Leaderboards** | Build it (SQL views) | Build it (Cloud Functions) | Built-in primitive |
| **Server-side game logic** | Edge Functions (Deno/TS) | Cloud Functions (Node/Python) | Lua or Go modules |
| **Vendor lock-in** | Low (Postgres is portable) | High (Firestore data model) | Low (open source) |
| **Inactivity pause (free)** | After 7 days | None | n/a |

## What each option *actually* costs us in build time

The free-tier money question is one thing; the engineering cost is another. Here's the honest comparison of **how long we'd spend building the multiplayer plumbing** on each, sized for our six-game suite (build it once, reuse across games).

### Supabase build cost: ~2 weeks

- Auth (Supabase native — Apple/Google/anon): 1 day
- Match table + RLS policies: 1 day
- Async matchmaking by ELO: 2 days (SQL: bucket by ELO band, insert pairing)
- Glicko-2 ELO rating: 1 day
- Leaderboards: 1 day (materialized view + scheduled refresh)
- Push notifications (Edge Function → FCM): 2 days
- Friend system + share-link invites: 2 days
- Per-game move validation (Edge Function per game): 1 day per game

Total: ~2 weeks of backend, then ~1 day per game.

### Firebase build cost: ~2 weeks

Roughly equivalent to Supabase. Firestore's data model is awkward for relational queries (leaderboards, ELO buckets), so you end up writing Cloud Functions where Supabase lets you write SQL. Push notifications are easier (FCM is native) but the trade-off is roughly even.

The bigger Firebase risk is **bill shock**. Firestore charges per read; a buggy poll loop in production can cost real money fast. Supabase's "unlimited API requests" model is more forgiving.

### Nakama build cost: ~2–3 weeks

- Set up Nakama (Docker, hosting, config): 1–2 days
- Auth + device account: built-in (0 days)
- Matchmaking: built-in (0 days), ~1 day to configure
- Leaderboards: built-in (~1 day)
- Push notifications: configure FCM/APNs (1 day)
- Per-game match handlers in Lua/Go: 3–5 days per game (the move validator runs server-side as a match handler)
- Storage + friends: built-in
- Learning the framework: 3–5 days the first time

Total: similar to Supabase, but the Lua/Go match-handler model is more game-shaped if you ever go realtime.

**Conclusion**: build cost is roughly even across the three. The decision rests on **fit for our specific architecture**, not effort.

## Recommendation: Supabase

For the India Classical Games suite, Supabase is the right call. Reasoning:

1. **Free at MVP, predictable at scale.** $0 → $25/mo Pro → ~$50–100/mo at five-figure DAU. No bill-shock surface.
2. **SQL is a superpower for games like ours.** Leaderboards, ELO histograms, "who has played me before", "find me an opponent in my ELO band" — all one query. Firestore's per-read pricing makes some of these queries unaffordable in production.
3. **Postgres is portable.** If we outgrow Supabase, we can migrate to a self-hosted Postgres + custom backend without rewriting our data model. Firebase data lock-in is real.
4. **Edge Functions handle the 5% of logic that needs to run server-side** — move validation, push notification triggers, anti-cheat. They're Deno/TypeScript, easy to write, easy to debug.
5. **Auth is solved.** Anonymous accounts on first launch, upgrade path to Apple/Google sign-in. Critical for "no signup wall" UX in India.
6. **Realtime is optional but available.** If we change our mind on realtime in v2 (Pachisi could be fun realtime), we don't need to switch backends.

### When we'd switch to Nakama

- If we ship a true realtime title (Chaturanga blitz mode, e.g.) and async-style matchmaking starts feeling thin.
- If we hit 50K+ MAU and matchmaking complexity grows (ranked seasons, brackets, tournaments).
- If we add features Nakama is uniquely good at: presence, group/clan systems, in-game chat with moderation hooks.

The migration path is not that bad: Nakama and Supabase both speak Postgres at the storage layer, and our move validators would port from Edge Functions to Lua/Go.

### When we'd switch to Firebase

Honestly, for this project, only if we get a strong Google Play featuring deal that comes with Firebase incentives. Otherwise the data-lock-in and per-read pricing aren't worth it for a multi-game async suite.

## The 7-day inactivity pause caveat

Supabase pauses free-tier projects after 7 days of inactivity. This is fine during dev but **dangerous at soft launch** — if a player opens the app on Day 8 and nothing has happened, they get an error. Mitigations:

- Run a tiny health-check cron (GitHub Actions on a 6-day schedule) that hits a Supabase endpoint to keep the project warm.
- Or just upgrade to Pro ($25/mo) the moment you have any real users. $25 is cheap insurance for a public launch.

I'd plan to upgrade to Pro **at soft-launch day**, not before. Free tier is for the dev phase.

## What this means concretely

- **Now**: Spin up Supabase free tier, build Navakankari against it.
- **Soft launch (week 6+)**: Upgrade to Pro ($25/mo).
- **At ~10K DAU**: Estimate ~$50–100/mo total Supabase bill. Re-evaluate.
- **If we add a hit realtime title**: Re-evaluate Nakama.

## Open implementation questions

1. **Auth model**: anonymous account on first launch, with optional upgrade to Apple/Google? (My lean: yes — friction-free.)
2. **Single Supabase project for the whole suite, or one per game?** Single project for the suite — shared accounts, ELO portable across games.
3. **Move validation**: Edge Function per game, or one generic validator with per-game JSON rules? (My lean: per-game function for v1; generalize later if patterns emerge.)
4. **Anti-cheat**: server-validates every move, or client-authoritative with periodic spot-checks? (My lean: server-validates everything — bandwidth is cheap, trust is not.)
5. **Schema**: one `matches` table for all six games with a `game_type` discriminator, or separate tables per game? (My lean: one table with a JSONB `state` column — easier to maintain.)

---

*Next: lock the auth + schema decisions, then start the Godot client work for Navakankari.*

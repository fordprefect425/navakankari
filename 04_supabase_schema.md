# Supabase Schema — India Classical Games Suite

*One backend, six games. Async multiplayer first. Solo and pass-and-play are local-only.*

## Design principles

1. **One match table for all games.** A `game_type` discriminator + `state JSONB` lets every game share matchmaking, ELO, friends, and push without duplicating schema.
2. **Server-authoritative move validation.** Every move runs through an Edge Function that validates the move, updates state, and decides game flow. The client does not write directly to the `matches` table.
3. **Glicko-2 per (player, game).** A player's Pachisi rating is independent of their Chaturanga rating. The same player can be a beginner at one and a master at another.
4. **Anonymous-first auth.** First launch creates an anonymous Supabase Auth user. We prompt for Apple/Google upgrade only when the player goes online or wants to keep cross-device progress.
5. **Solo and pass-and-play stay client-side** for v1. We only persist async-online matches to keep RLS simple and storage minimal. Solo wins go to an aggregate `player_stats` row.
6. **JSONB state, not normalized board state.** Each game's state shape is different; JSONB is the right tool. The cost is no SQL queries against board contents — fine, we never need that.

## Entity diagram

```mermaid
erDiagram
    profiles ||--o{ match_players : "plays in"
    profiles ||--o{ ratings : "has rating per game"
    profiles ||--o{ player_stats : "has stats per game"
    profiles ||--o{ friendships : "befriends"
    profiles ||--o{ match_queue : "waits in"
    profiles ||--o{ push_tokens : "owns"
    profiles ||--o{ player_cosmetics : "owns"
    profiles ||--o{ puzzle_attempts : "attempts"
    profiles ||--o{ match_invites : "creates"

    matches ||--o{ match_players : "has"
    matches ||--o{ moves : "logs"

    game_types ||--o{ matches : "categorizes"
    game_types ||--o{ ratings : "scopes"
    game_types ||--o{ player_stats : "scopes"
    game_types ||--o{ daily_puzzles : "has"
    game_types ||--o{ match_queue : "scopes"
    game_types ||--o{ cosmetics : "may scope"

    daily_puzzles ||--o{ puzzle_attempts : "attempted by"
    cosmetics ||--o{ player_cosmetics : "owned via"
```

## Tables

### `game_types`

Lookup table — one row per game in the suite. Lets us soft-launch games one at a time.

```sql
create table public.game_types (
  id text primary key,                          -- 'navakankari', 'pallankuzhi', 'pachisi', etc.
  name text not null,                           -- "Navakankari"
  min_players int not null,
  max_players int not null,
  default_time_control_ms bigint not null default 86400000, -- 24h
  is_active boolean not null default false,     -- gate visibility per game
  released_at timestamptz,
  created_at timestamptz not null default now()
);
```

### `profiles`

Extends `auth.users`. One row per player.

```sql
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  country text,                                 -- ISO-3166 alpha-2; 'IN', 'US', etc.
  avatar_url text,
  is_anonymous boolean not null default true,   -- false after Apple/Google upgrade
  preferred_language text default 'en',         -- 'en', 'hi', 'ta', 'kn', 'te', 'gu', 'bn'
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
```

### `matches`

The central table. One row per online async match.

```sql
create type match_status as enum ('pending', 'active', 'completed', 'abandoned', 'draw');

create table public.matches (
  id uuid primary key default gen_random_uuid(),
  game_type text not null references public.game_types(id),
  status match_status not null default 'pending',
  state jsonb not null,                         -- per-game board state
  ruleset_variant jsonb not null default '{}',  -- variant flags
  turn_number int not null default 0,
  current_seat_index int not null default 0,    -- 0..max_players-1
  winner_id uuid references public.profiles(id),
  is_ranked boolean not null default true,
  time_control_ms bigint not null,
  last_move_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  completed_at timestamptz
);

create index matches_game_status_idx on public.matches (game_type, status);
create index matches_active_clock_idx on public.matches (status, last_move_at) where status = 'active';
```

### `match_players`

Two (or four) rows per match. Stores per-player state local to the match.

```sql
create type match_result as enum ('won', 'lost', 'drew', 'abandoned');

create table public.match_players (
  match_id uuid not null references public.matches(id) on delete cascade,
  player_id uuid not null references public.profiles(id),
  seat_index int not null,                      -- 0, 1, (2, 3 for Pachisi/Chaturaji)
  clock_remaining_ms bigint not null,
  rating_before numeric(6,2),                   -- Glicko-2 rating at match start
  rating_after numeric(6,2),
  result match_result,
  primary key (match_id, seat_index)
);

create index match_players_player_idx on public.match_players (player_id);
```

### `moves`

Move history per match. Used for replays, analysis, and anti-cheat audit.

```sql
create table public.moves (
  id bigserial primary key,
  match_id uuid not null references public.matches(id) on delete cascade,
  move_number int not null,
  player_id uuid not null references public.profiles(id),
  move_data jsonb not null,                     -- per-game move shape
  state_after jsonb,                            -- snapshot for fast replay seek
  created_at timestamptz not null default now()
);

create unique index moves_match_seq_idx on public.moves (match_id, move_number);
```

### `ratings` — Glicko-2

```sql
create table public.ratings (
  player_id uuid not null references public.profiles(id) on delete cascade,
  game_type text not null references public.game_types(id),
  rating numeric(6,2) not null default 1500.00,
  deviation numeric(6,2) not null default 350.00,
  volatility numeric(6,4) not null default 0.0600,
  games_played int not null default 0,
  updated_at timestamptz not null default now(),
  primary key (player_id, game_type)
);

create index ratings_leaderboard_idx on public.ratings (game_type, rating desc) where games_played >= 5;
```

### `player_stats`

Aggregate stats per (player, game). Updated for **all** play modes (solo, pass-and-play, online).

```sql
create table public.player_stats (
  player_id uuid not null references public.profiles(id) on delete cascade,
  game_type text not null references public.game_types(id),
  games_played int not null default 0,
  games_won int not null default 0,
  games_drawn int not null default 0,
  longest_win_streak int not null default 0,
  current_win_streak int not null default 0,
  total_play_seconds bigint not null default 0,
  last_played_at timestamptz,
  primary key (player_id, game_type)
);
```

### `match_queue` — async matchmaking

```sql
create table public.match_queue (
  player_id uuid primary key references public.profiles(id) on delete cascade,
  game_type text not null references public.game_types(id),
  rating numeric(6,2) not null,
  rating_band numeric(6,2) not null default 100.00,  -- widens over time
  settings jsonb not null default '{}',
  joined_at timestamptz not null default now()
);

create index match_queue_search_idx on public.match_queue (game_type, rating);
```

### `match_invites` — share-link invitations

```sql
create table public.match_invites (
  id uuid primary key default gen_random_uuid(),  -- token used in deep link
  inviter_id uuid not null references public.profiles(id),
  game_type text not null references public.game_types(id),
  settings jsonb not null default '{}',
  used_by uuid references public.profiles(id),
  match_id uuid references public.matches(id),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '7 days'),
  used_at timestamptz
);
```

### `friendships` — mutual

```sql
create type friendship_status as enum ('pending', 'accepted', 'blocked');

create table public.friendships (
  user_a_id uuid not null references public.profiles(id) on delete cascade,
  user_b_id uuid not null references public.profiles(id) on delete cascade,
  status friendship_status not null default 'pending',
  requested_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  primary key (user_a_id, user_b_id),
  check (user_a_id < user_b_id)                  -- canonical order, no dupes
);
```

### `push_tokens`

```sql
create table public.push_tokens (
  player_id uuid not null references public.profiles(id) on delete cascade,
  token text not null,
  platform text not null check (platform in ('ios', 'android')),
  last_seen timestamptz not null default now(),
  primary key (player_id, token)
);
```

### `daily_puzzles` and `puzzle_attempts`

```sql
create table public.daily_puzzles (
  id uuid primary key default gen_random_uuid(),
  game_type text not null references public.game_types(id),
  puzzle_date date not null,
  difficulty int not null check (difficulty between 1 and 5),
  setup jsonb not null,                         -- starting position + objective
  solution jsonb not null,                      -- expected move sequence
  unique (game_type, puzzle_date)
);

create table public.puzzle_attempts (
  player_id uuid not null references public.profiles(id) on delete cascade,
  puzzle_id uuid not null references public.daily_puzzles(id),
  solved boolean not null,
  moves_used int,
  time_taken_ms int,
  completed_at timestamptz not null default now(),
  primary key (player_id, puzzle_id)
);
```

### `cosmetics` and `player_cosmetics`

```sql
create type cosmetic_kind as enum ('board_skin', 'piece_skin', 'sound_pack', 'avatar_frame');

create table public.cosmetics (
  id text primary key,                          -- 'navakankari_madhubani', etc.
  game_type text references public.game_types(id), -- null = global cosmetic
  kind cosmetic_kind not null,
  name text not null,
  price_inr int,                                -- null = not for sale
  unlock_condition jsonb,                       -- {"type": "games_played", "value": 50}
  asset_url text not null,
  is_active boolean not null default true
);

create table public.player_cosmetics (
  player_id uuid not null references public.profiles(id) on delete cascade,
  cosmetic_id text not null references public.cosmetics(id),
  acquired_at timestamptz not null default now(),
  acquisition_type text not null check (acquisition_type in ('free', 'iap', 'gift', 'promo')),
  primary key (player_id, cosmetic_id)
);
```

## Row-Level Security policies

RLS is on for **every** table. Default deny.

```sql
-- profiles: read all (public), update own
alter table public.profiles enable row level security;

create policy "profiles read public" on public.profiles
  for select using (true);

create policy "profiles update own" on public.profiles
  for update using (auth.uid() = id);

-- matches: read if you're in it OR completed (for replay browsing)
alter table public.matches enable row level security;

create policy "matches read participant or completed" on public.matches
  for select using (
    status = 'completed'
    or exists (
      select 1 from public.match_players mp
      where mp.match_id = matches.id and mp.player_id = auth.uid()
    )
  );
-- No direct insert/update from clients. All writes via Edge Functions
-- using the service role key.

-- match_players: read if you're a participant OR match is completed
alter table public.match_players enable row level security;

create policy "match_players read participant or completed" on public.match_players
  for select using (
    player_id = auth.uid()
    or exists (
      select 1 from public.matches m
      where m.id = match_id and (
        m.status = 'completed'
        or exists (select 1 from public.match_players mp2
                   where mp2.match_id = m.id and mp2.player_id = auth.uid())
      )
    )
  );

-- moves: read if you can read the match
alter table public.moves enable row level security;

create policy "moves read via match" on public.moves
  for select using (
    exists (
      select 1 from public.matches m
      where m.id = moves.match_id and (
        m.status = 'completed'
        or exists (select 1 from public.match_players mp
                   where mp.match_id = m.id and mp.player_id = auth.uid())
      )
    )
  );

-- ratings: public read (leaderboards)
alter table public.ratings enable row level security;
create policy "ratings read public" on public.ratings for select using (true);

-- player_stats: public read
alter table public.player_stats enable row level security;
create policy "player_stats read public" on public.player_stats for select using (true);
-- Writes via RPC only.

-- match_queue: read all (so client can see queue depth), write own
alter table public.match_queue enable row level security;
create policy "queue read all" on public.match_queue for select using (true);
create policy "queue insert own" on public.match_queue for insert with check (player_id = auth.uid());
create policy "queue delete own" on public.match_queue for delete using (player_id = auth.uid());

-- friendships: read own, write own (with self as requester)
alter table public.friendships enable row level security;
create policy "friends read own" on public.friendships
  for select using (auth.uid() in (user_a_id, user_b_id));
create policy "friends insert own" on public.friendships
  for insert with check (auth.uid() in (user_a_id, user_b_id) and requested_by = auth.uid());
create policy "friends update own" on public.friendships
  for update using (auth.uid() in (user_a_id, user_b_id));

-- push_tokens: read/write own only
alter table public.push_tokens enable row level security;
create policy "push tokens own" on public.push_tokens for all using (player_id = auth.uid());

-- daily_puzzles: public read, but the *current solution* should be hidden
-- via a view that strips it. Simplest: clients only see today's puzzle setup.
alter table public.daily_puzzles enable row level security;
create policy "puzzles read all" on public.daily_puzzles for select using (true);
-- We'll create a view `today_puzzle` that omits the solution column.

-- puzzle_attempts: own only
alter table public.puzzle_attempts enable row level security;
create policy "attempts own" on public.puzzle_attempts for all using (player_id = auth.uid());

-- cosmetics: public read
alter table public.cosmetics enable row level security;
create policy "cosmetics read all" on public.cosmetics for select using (true);

-- player_cosmetics: public read (so we can show ownership in profiles), insert via RPC
alter table public.player_cosmetics enable row level security;
create policy "owned cosmetics read all" on public.player_cosmetics for select using (true);

-- match_invites: read by token (effectively unguessable uuid) or by inviter
alter table public.match_invites enable row level security;
create policy "invites read inviter or any" on public.match_invites for select using (true);
create policy "invites create own" on public.match_invites for insert with check (inviter_id = auth.uid());
```

## Edge Functions (Deno / TypeScript)

The client never writes to `matches`, `match_players`, `moves`, `ratings`, or `player_stats` directly. Everything goes through a function with the service role key.

| Function | When called | Responsibility |
|---|---|---|
| `make-move` | Player commits a move | Validate move legality, update `state`, append to `moves`, advance turn, detect end-game, update ratings on game end, trigger push |
| `find-match` | Player taps "Online match" | Look at `match_queue`, find an opponent within rating band, create a `match` + `match_players`, remove both from queue |
| `accept-invite` | Friend opens a share link | Look up invite, verify not expired/used, create the match |
| `report-solo-result` | Solo or pass-and-play game ends | Update `player_stats` only (no rating change) |
| `submit-puzzle` | Daily puzzle attempted | Validate solution, write `puzzle_attempts` |
| `claim-cosmetic` | Free unlock condition met or IAP confirmed | Verify unlock condition, insert `player_cosmetics` |
| `cron-expire-stale-matches` | Scheduled, every 15 min | Find matches where `last_move_at + time_control_ms < now()`, mark abandoned, award win to opponent |
| `cron-generate-daily-puzzles` | Scheduled, daily at 00:01 IST | Generate / pick puzzle of the day per game |

### `make-move` skeleton (TypeScript)

```typescript
// supabase/functions/make-move/index.ts
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'
import { validateMove } from './validators/index.ts'  // game-type dispatch

Deno.serve(async (req) => {
  const { matchId, move } = await req.json()
  const auth = req.headers.get('Authorization')

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
    { global: { headers: { Authorization: auth! } } }
  )

  // Identify the caller from the JWT.
  const { data: { user } } = await supabase.auth.getUser()
  if (!user) return new Response('Unauthorized', { status: 401 })

  // Load match + players, verify it's the caller's turn.
  const { data: match } = await supabase
    .from('matches')
    .select('*, match_players(*)')
    .eq('id', matchId).single()

  if (!match || match.status !== 'active') {
    return new Response('Match not active', { status: 400 })
  }

  const seat = match.match_players.find((p) => p.seat_index === match.current_seat_index)
  if (seat.player_id !== user.id) {
    return new Response('Not your turn', { status: 403 })
  }

  // Game-type-specific validation + state transition.
  const result = validateMove(match.game_type, match.state, move)
  if (!result.legal) return new Response(result.reason, { status: 400 })

  // Persist move + new state. Advance turn or end game.
  // ... (transaction of updates: moves insert, matches update, on end: ratings, stats, push)

  return Response.json({ ok: true, state: result.newState })
})
```

The per-game validators live in `supabase/functions/make-move/validators/{navakankari,pachisi,...}.ts` and share a common interface.

## Realtime subscriptions

Supabase exposes Postgres CDC over websockets. Clients subscribe to:

- `matches` filtered by their match IDs — receive state updates the moment the opponent moves.
- `match_players` for clock updates.

This gives us realtime-feeling async without paying for Nakama-style persistent presence.

```typescript
// Godot client (via supabase-gdscript or REST polling fallback)
supabase
  .channel(`match:${matchId}`)
  .on('postgres_changes',
      { event: 'UPDATE', schema: 'public', table: 'matches', filter: `id=eq.${matchId}` },
      (payload) => updateBoard(payload.new.state))
  .subscribe()
```

## Sample queries

### Leaderboard for a game (top 100 by Glicko rating, min 5 games)

```sql
select p.display_name, p.country, r.rating, r.games_played
from public.ratings r
join public.profiles p on p.id = r.player_id
where r.game_type = 'navakankari' and r.games_played >= 5
order by r.rating desc
limit 100;
```

### Find an async opponent within ELO band (called from `find-match`)

```sql
select player_id
from public.match_queue
where game_type = $1
  and player_id <> $2
  and abs(rating - $3) <= rating_band
order by joined_at asc
limit 1;
```

### My open matches (the home-screen list)

```sql
select m.id, m.game_type, m.status, m.last_move_at,
       (m.current_seat_index = mp.seat_index) as my_turn,
       opponent.display_name as opponent_name
from public.matches m
join public.match_players mp on mp.match_id = m.id and mp.player_id = auth.uid()
join public.match_players mpo on mpo.match_id = m.id and mpo.player_id <> auth.uid()
join public.profiles opponent on opponent.id = mpo.player_id
where m.status in ('pending', 'active')
order by m.last_move_at desc;
```

## Migration plan

A single SQL migration creates the whole schema. After running it:

1. Insert the six game types (one per game in the suite). Set `is_active = false` until each game ships.
2. Seed `cosmetics` with the launch skins (free unlocks for testing).
3. Configure Supabase Auth: enable anonymous sign-in, Apple, Google.
4. Set up FCM credentials in the Edge Function environment.
5. Wire the Edge Functions, deploy.
6. Configure scheduled triggers for `cron-expire-stale-matches` (every 15 min) and `cron-generate-daily-puzzles` (daily).

## Open questions still

1. **Move-rate limiting**: cap to e.g. 10 moves/minute per player to prevent abuse? Likely add via Edge Function logic.
2. **Match history depth**: how long do we keep completed matches in the hot DB? (Plan: 90 days hot; archive older to a `matches_archive` table.)
3. **Reconnection semantics**: if a player has a network blip mid-move, can they re-submit? (Idempotency key on `make-move` requests, dedupe on server.)
4. **Region**: ap-south-1 (Mumbai) for Supabase project — confirm latency to your beta users.

---

*Next: write the SQL migration file (runnable end-to-end) and scaffold the first Edge Function for Navakankari move validation.*

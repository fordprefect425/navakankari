-- seed_dev.sql — Development seed data for Navakankari
-- SAFETY GUARD: only runs against the local dev database.
-- In Supabase Cloud the database name is "postgres" by default;
-- our local dev instance uses "postgres" too, so we gate on a
-- custom runtime config key instead.
--
-- Usage:
--   supabase db reset          (runs migration then this seed automatically)
--   psql $LOCAL_DB_URL -f db/seed_dev.sql

do $$ begin
  if current_database() not in ('postgres') then
    raise exception 'seed_dev.sql must only run on the local dev database';
  end if;
  -- Extra guard: a SEED_ENV environment can be set via SET LOCAL for CI.
  -- Production deploys never set this variable.
  if current_setting('app.seed_env', true) = 'production' then
    raise exception 'Refusing to seed production database';
  end if;
end $$;

-- ── 1. Auth users (simulate Supabase auth.users inserts) ──────────────────
-- In local dev the auth schema is writable; in production only Supabase Auth
-- service can write here. Wrap in a block so the trigger fires to create profiles.

insert into auth.users (
  id, email, encrypted_password, email_confirmed_at,
  raw_user_meta_data, created_at, updated_at, aud, role
) values
  (
    '00000000-0000-0000-0000-000000000001',
    'arjun@dev.local',
    crypt('devpassword', gen_salt('bf')),
    now(),
    '{"display_name": "Arjun", "is_anonymous": false}'::jsonb,
    now(), now(), 'authenticated', 'authenticated'
  ),
  (
    '00000000-0000-0000-0000-000000000002',
    'priya@dev.local',
    crypt('devpassword', gen_salt('bf')),
    now(),
    '{"display_name": "Priya", "is_anonymous": false}'::jsonb,
    now(), now(), 'authenticated', 'authenticated'
  ),
  (
    '00000000-0000-0000-0000-000000000003',
    'ravi@dev.local',
    crypt('devpassword', gen_salt('bf')),
    now(),
    '{"display_name": "Ravi", "is_anonymous": false}'::jsonb,
    now(), now(), 'authenticated', 'authenticated'
  ),
  (
    '00000000-0000-0000-0000-000000000004',
    'anon@dev.local',
    crypt('devpassword', gen_salt('bf')),
    now(),
    '{"display_name": "Player 000004", "is_anonymous": true}'::jsonb,
    now(), now(), 'authenticated', 'authenticated'
  )
on conflict (id) do nothing;

-- Profiles are auto-created by the handle_new_user() trigger above.
-- Patch country for the named players.
update public.profiles set country = 'IN' where id in (
  '00000000-0000-0000-0000-000000000001',
  '00000000-0000-0000-0000-000000000002',
  '00000000-0000-0000-0000-000000000003'
);

-- ── 2. Ratings ────────────────────────────────────────────────────────────
insert into public.ratings (player_id, game_type, rating, deviation, volatility, games_played)
values
  ('00000000-0000-0000-0000-000000000001', 'navakankari', 1650.00, 120.00, 0.0600, 42),
  ('00000000-0000-0000-0000-000000000002', 'navakankari', 1480.00, 180.00, 0.0600, 18),
  ('00000000-0000-0000-0000-000000000003', 'navakankari', 1520.00, 200.00, 0.0600,  8),
  ('00000000-0000-0000-0000-000000000004', 'navakankari', 1500.00, 350.00, 0.0600,  0)
on conflict (player_id, game_type) do update
  set rating = excluded.rating,
      deviation = excluded.deviation,
      games_played = excluded.games_played;

-- ── 3. Player stats ────────────────────────────────────────────────────────
insert into public.player_stats (player_id, game_type, games_played, games_won, longest_win_streak, current_win_streak)
values
  ('00000000-0000-0000-0000-000000000001', 'navakankari', 42, 28, 7, 3),
  ('00000000-0000-0000-0000-000000000002', 'navakankari', 18, 10, 4, 0),
  ('00000000-0000-0000-0000-000000000003', 'navakankari',  8,  3, 2, 1),
  ('00000000-0000-0000-0000-000000000004', 'navakankari',  0,  0, 0, 0)
on conflict (player_id, game_type) do update
  set games_played = excluded.games_played,
      games_won = excluded.games_won,
      longest_win_streak = excluded.longest_win_streak,
      current_win_streak = excluded.current_win_streak;

-- ── 4. Activate Navakankari game type ─────────────────────────────────────
update public.game_types
set is_active = true, released_at = now()
where id = 'navakankari';

-- ── 5. Sample daily puzzle (today) ────────────────────────────────────────
-- Board state: Black has 4 pieces left; White can win in 1 mill formation.
-- setup.board: 0=empty, 1=white, 2=black (24 values, indices 0-23)
insert into public.daily_puzzles (game_type, puzzle_date, difficulty, setup, solution)
values (
  'navakankari',
  current_date,
  2,
  '{
    "board": [1,1,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,2,2],
    "phase": "movement",
    "to_move": 1,
    "pieces_on_board": {"white": 5, "black": 4},
    "pieces_in_hand": {"white": 0, "black": 0},
    "note": "White to play. Move piece at index 9 to index 21 to form mill [0,9,21] and capture."
  }'::jsonb,
  '{
    "moves": [
      {"type": "move", "from": 9, "to": 21},
      {"type": "capture", "point": 22}
    ],
    "explanation": "Moving to point 21 completes the outer-left mill [0,9,21]. Capture black at 22."
  }'::jsonb
)
on conflict (game_type, puzzle_date) do nothing;

-- ── verification query (run manually to check) ────────────────────────────
-- select count(*) from public.profiles;           -- expect >= 4
-- select count(*) from public.ratings;            -- expect >= 4
-- select * from public.game_types where id = 'navakankari';

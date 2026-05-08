-- India Classical Games — initial schema migration
-- Run on a fresh Supabase project. Idempotent guard on creation only.

-- Extensions ----------------------------------------------------------------
create extension if not exists "uuid-ossp";

-- Enums ---------------------------------------------------------------------
do $$ begin
  create type match_status as enum ('pending', 'active', 'completed', 'abandoned', 'draw');
exception when duplicate_object then null; end $$;

do $$ begin
  create type match_result as enum ('won', 'lost', 'drew', 'abandoned');
exception when duplicate_object then null; end $$;

do $$ begin
  create type friendship_status as enum ('pending', 'accepted', 'blocked');
exception when duplicate_object then null; end $$;

do $$ begin
  create type cosmetic_kind as enum ('board_skin', 'piece_skin', 'sound_pack', 'avatar_frame');
exception when duplicate_object then null; end $$;

-- Lookup: game_types --------------------------------------------------------
create table if not exists public.game_types (
  id text primary key,
  name text not null,
  min_players int not null,
  max_players int not null,
  default_time_control_ms bigint not null default 86400000,
  is_active boolean not null default false,
  released_at timestamptz,
  created_at timestamptz not null default now()
);

-- Profiles (extends auth.users) --------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  country text,
  avatar_url text,
  is_anonymous boolean not null default true,
  preferred_language text default 'en',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Trigger: auto-create profile on auth.users insert
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, display_name, is_anonymous)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'display_name', 'Player ' || substr(new.id::text, 1, 6)),
    coalesce((new.raw_user_meta_data->>'is_anonymous')::boolean, true)
  )
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Matches -------------------------------------------------------------------
create table if not exists public.matches (
  id uuid primary key default gen_random_uuid(),
  game_type text not null references public.game_types(id),
  status match_status not null default 'pending',
  state jsonb not null,
  ruleset_variant jsonb not null default '{}'::jsonb,
  turn_number int not null default 0,
  current_seat_index int not null default 0,
  winner_id uuid references public.profiles(id),
  is_ranked boolean not null default true,
  time_control_ms bigint not null,
  last_move_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  completed_at timestamptz
);

create index if not exists matches_game_status_idx on public.matches (game_type, status);
create index if not exists matches_active_clock_idx on public.matches (status, last_move_at) where status = 'active';

-- Match players -------------------------------------------------------------
create table if not exists public.match_players (
  match_id uuid not null references public.matches(id) on delete cascade,
  player_id uuid not null references public.profiles(id),
  seat_index int not null,
  clock_remaining_ms bigint not null,
  rating_before numeric(6,2),
  rating_after numeric(6,2),
  result match_result,
  primary key (match_id, seat_index)
);

create index if not exists match_players_player_idx on public.match_players (player_id);

-- Moves ---------------------------------------------------------------------
create table if not exists public.moves (
  id bigserial primary key,
  match_id uuid not null references public.matches(id) on delete cascade,
  move_number int not null,
  player_id uuid not null references public.profiles(id),
  move_data jsonb not null,
  state_after jsonb,
  created_at timestamptz not null default now()
);

create unique index if not exists moves_match_seq_idx on public.moves (match_id, move_number);

-- Ratings (Glicko-2) --------------------------------------------------------
create table if not exists public.ratings (
  player_id uuid not null references public.profiles(id) on delete cascade,
  game_type text not null references public.game_types(id),
  rating numeric(6,2) not null default 1500.00,
  deviation numeric(6,2) not null default 350.00,
  volatility numeric(6,4) not null default 0.0600,
  games_played int not null default 0,
  updated_at timestamptz not null default now(),
  primary key (player_id, game_type)
);

create index if not exists ratings_leaderboard_idx
  on public.ratings (game_type, rating desc) where games_played >= 5;

-- Player stats --------------------------------------------------------------
create table if not exists public.player_stats (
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

-- Match queue ---------------------------------------------------------------
create table if not exists public.match_queue (
  player_id uuid primary key references public.profiles(id) on delete cascade,
  game_type text not null references public.game_types(id),
  rating numeric(6,2) not null,
  rating_band numeric(6,2) not null default 100.00,
  settings jsonb not null default '{}'::jsonb,
  joined_at timestamptz not null default now()
);

create index if not exists match_queue_search_idx on public.match_queue (game_type, rating);

-- Match invites -------------------------------------------------------------
create table if not exists public.match_invites (
  id uuid primary key default gen_random_uuid(),
  inviter_id uuid not null references public.profiles(id),
  game_type text not null references public.game_types(id),
  settings jsonb not null default '{}'::jsonb,
  used_by uuid references public.profiles(id),
  match_id uuid references public.matches(id),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '7 days'),
  used_at timestamptz
);

-- Friendships ---------------------------------------------------------------
create table if not exists public.friendships (
  user_a_id uuid not null references public.profiles(id) on delete cascade,
  user_b_id uuid not null references public.profiles(id) on delete cascade,
  status friendship_status not null default 'pending',
  requested_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  primary key (user_a_id, user_b_id),
  check (user_a_id < user_b_id)
);

-- Push tokens ---------------------------------------------------------------
create table if not exists public.push_tokens (
  player_id uuid not null references public.profiles(id) on delete cascade,
  token text not null,
  platform text not null check (platform in ('ios', 'android')),
  last_seen timestamptz not null default now(),
  primary key (player_id, token)
);

-- Daily puzzles -------------------------------------------------------------
create table if not exists public.daily_puzzles (
  id uuid primary key default gen_random_uuid(),
  game_type text not null references public.game_types(id),
  puzzle_date date not null,
  difficulty int not null check (difficulty between 1 and 5),
  setup jsonb not null,
  solution jsonb not null,
  unique (game_type, puzzle_date)
);

create table if not exists public.puzzle_attempts (
  player_id uuid not null references public.profiles(id) on delete cascade,
  puzzle_id uuid not null references public.daily_puzzles(id),
  solved boolean not null,
  moves_used int,
  time_taken_ms int,
  completed_at timestamptz not null default now(),
  primary key (player_id, puzzle_id)
);

-- Cosmetics -----------------------------------------------------------------
create table if not exists public.cosmetics (
  id text primary key,
  game_type text references public.game_types(id),
  kind cosmetic_kind not null,
  name text not null,
  price_inr int,
  unlock_condition jsonb,
  asset_url text not null,
  is_active boolean not null default true
);

create table if not exists public.player_cosmetics (
  player_id uuid not null references public.profiles(id) on delete cascade,
  cosmetic_id text not null references public.cosmetics(id),
  acquired_at timestamptz not null default now(),
  acquisition_type text not null check (acquisition_type in ('free', 'iap', 'gift', 'promo')),
  primary key (player_id, cosmetic_id)
);

-- Public view: today's puzzle without leaking the solution ------------------
create or replace view public.today_puzzle as
  select id, game_type, puzzle_date, difficulty, setup
  from public.daily_puzzles
  where puzzle_date = current_date;

-- RLS ----------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.matches enable row level security;
alter table public.match_players enable row level security;
alter table public.moves enable row level security;
alter table public.ratings enable row level security;
alter table public.player_stats enable row level security;
alter table public.match_queue enable row level security;
alter table public.match_invites enable row level security;
alter table public.friendships enable row level security;
alter table public.push_tokens enable row level security;
alter table public.daily_puzzles enable row level security;
alter table public.puzzle_attempts enable row level security;
alter table public.cosmetics enable row level security;
alter table public.player_cosmetics enable row level security;

-- profiles
drop policy if exists "profiles read public" on public.profiles;
create policy "profiles read public" on public.profiles for select using (true);
drop policy if exists "profiles update own" on public.profiles;
create policy "profiles update own" on public.profiles for update using (auth.uid() = id);

-- matches
drop policy if exists "matches read participant or completed" on public.matches;
create policy "matches read participant or completed" on public.matches
  for select using (
    status = 'completed'
    or exists (select 1 from public.match_players mp
               where mp.match_id = matches.id and mp.player_id = auth.uid())
  );

-- match_players
drop policy if exists "match_players read participant or completed" on public.match_players;
create policy "match_players read participant or completed" on public.match_players
  for select using (
    player_id = auth.uid()
    or exists (select 1 from public.matches m
               where m.id = match_players.match_id and m.status = 'completed')
    or exists (select 1 from public.match_players mp2
               where mp2.match_id = match_players.match_id and mp2.player_id = auth.uid())
  );

-- moves
drop policy if exists "moves read via match" on public.moves;
create policy "moves read via match" on public.moves
  for select using (
    exists (
      select 1 from public.matches m
      where m.id = moves.match_id
        and (m.status = 'completed'
             or exists (select 1 from public.match_players mp
                        where mp.match_id = m.id and mp.player_id = auth.uid()))
    )
  );

-- ratings, player_stats: public read
drop policy if exists "ratings read public" on public.ratings;
create policy "ratings read public" on public.ratings for select using (true);

drop policy if exists "player_stats read public" on public.player_stats;
create policy "player_stats read public" on public.player_stats for select using (true);

-- match_queue
drop policy if exists "queue read all" on public.match_queue;
create policy "queue read all" on public.match_queue for select using (true);
drop policy if exists "queue insert own" on public.match_queue;
create policy "queue insert own" on public.match_queue for insert with check (player_id = auth.uid());
drop policy if exists "queue delete own" on public.match_queue;
create policy "queue delete own" on public.match_queue for delete using (player_id = auth.uid());

-- match_invites
drop policy if exists "invites read all" on public.match_invites;
create policy "invites read all" on public.match_invites for select using (true);
drop policy if exists "invites create own" on public.match_invites;
create policy "invites create own" on public.match_invites for insert with check (inviter_id = auth.uid());

-- friendships
drop policy if exists "friends read own" on public.friendships;
create policy "friends read own" on public.friendships for select using (auth.uid() in (user_a_id, user_b_id));
drop policy if exists "friends insert own" on public.friendships;
create policy "friends insert own" on public.friendships for insert
  with check (auth.uid() in (user_a_id, user_b_id) and requested_by = auth.uid());
drop policy if exists "friends update own" on public.friendships;
create policy "friends update own" on public.friendships for update using (auth.uid() in (user_a_id, user_b_id));

-- push_tokens
drop policy if exists "push tokens own" on public.push_tokens;
create policy "push tokens own" on public.push_tokens for all using (player_id = auth.uid());

-- daily_puzzles
drop policy if exists "puzzles read all" on public.daily_puzzles;
create policy "puzzles read all" on public.daily_puzzles for select using (false);
-- Block direct reads of solution; clients use the today_puzzle view.

-- puzzle_attempts
drop policy if exists "attempts own" on public.puzzle_attempts;
create policy "attempts own" on public.puzzle_attempts for all using (player_id = auth.uid());

-- cosmetics, player_cosmetics
drop policy if exists "cosmetics read all" on public.cosmetics;
create policy "cosmetics read all" on public.cosmetics for select using (true);

drop policy if exists "owned cosmetics read all" on public.player_cosmetics;
create policy "owned cosmetics read all" on public.player_cosmetics for select using (true);

-- Seed: game types ----------------------------------------------------------
insert into public.game_types (id, name, min_players, max_players, is_active) values
  ('navakankari',  'Navakankari',           2, 2, false),
  ('pallankuzhi',  'Pallankuzhi',           2, 2, false),
  ('gyan_chaupar', 'Gyan Chaupar',          1, 4, false),
  ('aadu_puli',    'Aadu Puli Aatam',       2, 2, false),
  ('pachisi',      'Pachisi',               2, 4, false),
  ('chaturanga',   'Chaturanga',            2, 4, false)
on conflict (id) do nothing;

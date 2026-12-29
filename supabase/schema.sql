-- Sideways Drifter leaderboard. Run this once in Supabase: SQL Editor > New query > paste > Run.
-- Also turn on Authentication > Sign In / Providers > "Allow anonymous sign-ins".

create table if not exists public.scores (
  day        date        not null,
  player_id  uuid        not null references auth.users (id) on delete cascade,
  nickname   text        not null check (nickname ~ '^[A-Za-z0-9 _.-]{3,16}$'),
  score      integer     not null check (score between 0 and 3000000),
  judges     integer     check (judges between 0 and 100),
  medal      integer     check (medal between -1 and 3),
  color      text        check (color ~ '^#[0-9a-fA-F]{6}$'),
  level      integer     check (level between 0 and 999),
  updated_at timestamptz not null default now(),
  primary key (day, player_id)
);
create index if not exists scores_day_score on public.scores (day, score desc);

create table if not exists public.ghosts (
  day       date      not null,
  player_id uuid      not null references auth.users (id) on delete cascade,
  score     integer   not null,
  frames    integer[] not null check (coalesce(array_length(frames, 1), 0) <= 9000),
  primary key (day, player_id)
);

-- One row per ranked attempt; players never read or write it directly.
create table if not exists public.runs (
  id         uuid        primary key default gen_random_uuid(),
  player_id  uuid        not null references auth.users (id) on delete cascade,
  day        date        not null,
  started_at timestamptz not null default now(),
  used       boolean     not null default false
);
create index if not exists runs_player_day on public.runs (player_id, day);

alter table public.scores enable row level security;
alter table public.ghosts enable row level security;
alter table public.runs   enable row level security;

drop policy if exists "scores are public" on public.scores;
create policy "scores are public" on public.scores for select using (true);
drop policy if exists "ghosts are public" on public.ghosts;
create policy "ghosts are public" on public.ghosts for select using (true);
-- No insert/update/delete policies: all writes go through the two functions below.

-- Called when a ranked run starts. The server, not the browser, counts the 3 ranked tries.
create or replace function public.start_run(p_day date)
returns json language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  n  int;
  rid uuid;
begin
  if me is null then raise exception 'not signed in'; end if;
  if p_day <> (now() at time zone 'utc')::date then raise exception 'that course is not live'; end if;
  select count(*) into n from runs where player_id = me and day = p_day;
  if n >= 3 then return json_build_object('ranked', false, 'tries', n); end if;
  insert into runs (player_id, day) values (me, p_day) returning id into rid;
  return json_build_object('ranked', true, 'run_id', rid, 'tries', n + 1);
end $$;

-- Called once at the end of a ranked run. Checks the run is real, recent and plausible.
create or replace function public.submit_score(
  p_run uuid, p_score int, p_judges int, p_medal int, p_color text, p_level int, p_nick text, p_ghost int[]
) returns json language plpgsql security definer set search_path = public as $$
declare
  me   uuid := auth.uid();
  r    runs;
  secs double precision;
  prev int;
begin
  if me is null then raise exception 'not signed in'; end if;
  select * into r from runs where id = p_run and player_id = me for update;
  if not found then raise exception 'unknown run'; end if;
  if r.used then raise exception 'run already submitted'; end if;
  update runs set used = true where id = p_run;
  secs := extract(epoch from now() - r.started_at);
  if secs < 20 then raise exception 'run too short'; end if;
  if secs > 300 then raise exception 'run expired'; end if;
  if p_score is null or p_score < 0 or p_score > least(3000000, (secs * 40000)::int) then raise exception 'score rejected'; end if;
  if p_nick is null or p_nick !~ '^[A-Za-z0-9 _.-]{3,16}$' then raise exception 'name rejected'; end if;
  if p_color is null or p_color !~ '^#[0-9a-fA-F]{6}$' then p_color := '#888888'; end if;
  if p_ghost is not null and coalesce(array_length(p_ghost, 1), 0) > 9000 then p_ghost := null; end if;

  select score into prev from scores where day = r.day and player_id = me;
  if prev is not null and p_score <= prev then
    update scores set nickname = p_nick where day = r.day and player_id = me;
    return json_build_object('improved', false, 'best', prev);
  end if;

  insert into scores (day, player_id, nickname, score, judges, medal, color, level, updated_at)
  values (r.day, me, p_nick, p_score, least(greatest(coalesce(p_judges, 0), 0), 100), least(greatest(coalesce(p_medal, -1), -1), 3), p_color, least(greatest(coalesce(p_level, 0), 0), 999), now())
  on conflict (day, player_id) do update set
    nickname = excluded.nickname, score = excluded.score, judges = excluded.judges, medal = excluded.medal,
    color = excluded.color, level = excluded.level, updated_at = now();
  if p_ghost is not null and coalesce(array_length(p_ghost, 1), 0) >= 3 then
    insert into ghosts (day, player_id, score, frames) values (r.day, me, p_score, p_ghost)
    on conflict (day, player_id) do update set score = excluded.score, frames = excluded.frames;
  end if;
  return json_build_object('improved', true, 'best', p_score);
end $$;

revoke all on function public.start_run(date) from public, anon;
revoke all on function public.submit_score(uuid, int, int, int, text, int, text, int[]) from public, anon;
grant execute on function public.start_run(date) to authenticated;
grant execute on function public.submit_score(uuid, int, int, int, text, int, text, int[]) to authenticated;
grant select on public.scores, public.ghosts to anon, authenticated;

-- Housekeeping you can run now and then: drop attempts and ghosts older than a week.
-- delete from public.runs where day < current_date - 7;
-- delete from public.ghosts where day < current_date - 7;

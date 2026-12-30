-- Sideways Drifter visitor counts. Run once in Supabase: SQL Editor > New query > paste > Run.
-- Stores one row per browser, per page, per day: a random ID made by the browser (not the login ID),
-- the page, where the visitor came from (a host name such as tiktok.com), phone or not, and whether they started a run.
-- No IP address, name or cookie. Rows older than 90 days are deleted automatically.

create table if not exists public.visits (
  id      bigint generated always as identity primary key,
  at      timestamptz not null default now(),
  day     date        not null default (now() at time zone 'utc')::date,
  visitor uuid        not null,
  page    text        not null check (page ~ '^[a-z]{1,16}$'),
  ref     text        check (ref is null or length(ref) <= 64),
  mobile  boolean,
  played  boolean     not null default false
);
create index if not exists visits_day on public.visits (day);
create unique index if not exists visits_one_per_day on public.visits (day, visitor, page);
alter table public.visits enable row level security; -- no policies: nobody reads or writes the table directly

create or replace function public.log_visit(p_visitor uuid, p_page text, p_ref text default null, p_mobile boolean default null, p_played boolean default false)
returns void language plpgsql security definer set search_path = public as $$
declare d date := (now() at time zone 'utc')::date;
begin
  if p_visitor is null or p_page !~ '^[a-z]{1,16}$' then return; end if;
  if (select count(*) from visits where day = d) > 100000 then return; end if; -- flood guard
  if random() < 0.002 then delete from visits where day < d - 90; end if; -- keeps only the last 90 days
  insert into visits (day, visitor, page, ref, mobile, played)
  values (d, p_visitor, p_page, nullif(left(lower(regexp_replace(coalesce(p_ref, ''), '[^a-zA-Z0-9.-]', '', 'g')), 64), ''), p_mobile, coalesce(p_played, false))
  on conflict (day, visitor, page) do update set played = visits.played or excluded.played;
end $$;

-- Totals only (no individual rows), so the numbers can be read with the public key.
create or replace function public.visit_stats(p_days int default 14)
returns json language sql security definer set search_path = public stable as $$
  select json_build_object(
    'days', coalesce((select json_agg(x order by x.day desc) from (
      select day, count(distinct visitor) as visitors,
             count(distinct visitor) filter (where played) as players,
             count(distinct visitor) filter (where mobile) as mobile,
             count(distinct visitor) filter (where page = 'board') as board_views
      from visits where day > (now() at time zone 'utc')::date - least(greatest(p_days, 1), 90)
      group by day) x), '[]'::json),
    'sources', coalesce((select json_agg(y order by y.visitors desc) from (
      select coalesce(ref, 'direct / app') as source, count(distinct visitor) as visitors
      from visits where day > (now() at time zone 'utc')::date - least(greatest(p_days, 1), 90)
      group by 1 order by 2 desc limit 15) y), '[]'::json)
  );
$$;

revoke all on function public.log_visit(uuid, text, text, boolean, boolean) from public;
revoke all on function public.visit_stats(int) from public;
grant execute on function public.log_visit(uuid, text, text, boolean, boolean) to anon, authenticated;
grant execute on function public.visit_stats(int) to anon, authenticated;

-- Housekeeping: delete from public.visits where day < current_date - 90;

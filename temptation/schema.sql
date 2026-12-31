-- TippTation: tables live in a schema the API does not expose; phones only reach the tl_* functions below.
create schema if not exists tt;
revoke all on schema tt from public;

create table if not exists tt.leagues (
  code text primary key,
  data jsonb not null,
  version integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists tt.league_players (
  code text not null references tt.leagues(code) on delete cascade,
  player text not null,
  secret_hash text not null,
  admin boolean not null default false,
  primary key (code, player)
);
create table if not exists tt.league_entries (
  code text not null,
  player text not null,
  key text not null,
  data jsonb not null,
  at timestamptz not null default clock_timestamp(),
  primary key (code, player, key),
  foreign key (code, player) references tt.league_players(code, player) on delete cascade
);
alter table tt.leagues enable row level security;
alter table tt.league_players enable row level security;
alter table tt.league_entries enable row level security;

-- helpers ---------------------------------------------------------------
create or replace function tt.new_secret() returns text language plpgsql volatile set search_path = '' as $$
declare a constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; b bytea := uuid_send(gen_random_uuid()); s text := ''; i int;
begin
  foreach i in array array[0,1,2,3,4,5,10,11] loop s := s || substr(a, get_byte(b, i) % 32 + 1, 1); end loop;
  return substr(s,1,4) || '-' || substr(s,5,4);
end $$;

create or replace function tt.hash(p_code text, p_secret text) returns text language sql immutable set search_path = '' as $$
  select encode(sha256(convert_to(p_code || ':' || regexp_replace(upper(coalesce(p_secret,'')), '[^A-Z0-9]', '', 'g'), 'UTF8')), 'hex')
$$;

create or replace function tt.okn(v jsonb) returns boolean language sql immutable set search_path = '' as $$
  select jsonb_typeof(v) = 'number' and (v #>> '{}') ~ '^\d{1,3}$'
$$;

-- sum of a stake object ({option: n} or {question: {option: n}}); -1 = not valid
create or replace function tt.total(m jsonb) returns integer language plpgsql immutable set search_path = '' as $$
declare t int := 0; v jsonb; w jsonb;
begin
  if m is null or jsonb_typeof(m) = 'null' then return 0; end if;
  if jsonb_typeof(m) <> 'object' then return -1; end if;
  for v in select e.value from jsonb_each(m) e loop
    if jsonb_typeof(v) = 'object' then
      for w in select e.value from jsonb_each(v) e loop
        if not tt.okn(w) then return -1; end if; t := t + (w #>> '{}')::int;
      end loop;
    elsif tt.okn(v) then t := t + (v #>> '{}')::int;
    else return -1; end if;
  end loop;
  return t;
end $$;

create or replace function tt.is_bet(k text) returns boolean language sql immutable set search_path = '' as $$
  select k = 'season' or k ~ '^(bet:\d+|live:\d+:\d+|blitz:\d+)$'
$$;
create or replace function tt.stake_part(k text, d jsonb) returns jsonb language sql immutable set search_path = '' as $$
  select case when k ~ '^(live|blitz):' then d -> 'stake' else d -> 'stakes' end
$$;
create or replace function tt.stake_of(k text, d jsonb) returns integer language sql immutable set search_path = '' as $$
  select greatest(0, tt.total(tt.stake_part(k, d)))
$$;
create or replace function tt.num(v jsonb, def numeric) returns numeric language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(v) = 'number' then (v #>> '{}')::numeric else def end
$$;
create or replace function tt.bud(d jsonb, k text, def integer) returns integer language sql immutable set search_path = '' as $$
  select case when tt.num(d -> 'v', 0) >= 3 then trunc(tt.num(d #> array['rules','bets',k], def))::int else def end
$$;
create or replace function tt.arr(v jsonb) returns jsonb language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(v) = 'array' then v else '[]'::jsonb end
$$;
create or replace function tt.live_open(d jsonb, f text, id text) returns boolean language sql immutable set search_path = '' as $$
  select exists (select 1 from jsonb_array_elements(tt.arr(d #> array['episodes', f, 'live'])) l where l ->> 'id' = id and l ->> 'state' = 'open')
$$;
create or replace function tt.blitz_open(d jsonb, id text, grace integer) returns boolean language sql stable set search_path = '' as $$
  select exists (select 1 from jsonb_array_elements(tt.arr(d -> 'blitz')) b where b ->> 'id' = id and b ->> 'state' = 'open'
    and (jsonb_typeof(b -> 'until') is distinct from 'number' or extract(epoch from clock_timestamp()) * 1000 <= (b ->> 'until')::numeric + grace))
$$;
create or replace function tt.is_removed(d jsonb, p text) returns boolean language sql immutable set search_path = '' as $$
  select tt.arr(d -> 'removed') ? p
$$;
create or replace function tt.auth(p_code text, p_player text, p_secret text) returns boolean language sql stable set search_path = '' as $$
  select exists (select 1 from tt.league_players x where x.code = p_code and x.player = p_player and x.secret_hash = tt.hash(p_code, p_secret))
$$;
create or replace function tt.seats(p_code text, d jsonb) returns integer language sql stable set search_path = '' as $$
  select count(*)::int from tt.league_players x where x.code = p_code and not tt.is_removed(d, x.player)
$$;
create or replace function tt.clean_name(p_name text) returns text language plpgsql immutable set search_path = '' as $$
declare n text := btrim(regexp_replace(coalesce(p_name,''), '\s+', ' ', 'g'));
begin if n = '' or char_length(n) > 16 then raise exception 'invalid name'; end if; return n; end $$;

-- what the phones may call ----------------------------------------------
create or replace function public.tl_create(p_code text, p_data jsonb, p_player text, p_name text) returns text
language plpgsql security definer set search_path = '' as $$
declare s text := tt.new_secret(); n text := tt.clean_name(p_name);
begin
  if p_code is null or p_code !~ '^[A-Za-z0-9]{16,40}$' or p_player is null or p_player !~ '^p[A-Za-z0-9]{8,40}$' then raise exception 'invalid code'; end if;
  if p_data is null or jsonb_typeof(p_data) <> 'object' or octet_length(p_data::text) > 700000 then raise exception 'invalid data'; end if;
  if (select count(*) from tt.leagues l where l.created_at > now() - interval '1 day') >= 100 then raise exception 'too many leagues today'; end if;
  if exists (select 1 from tt.leagues l where l.code = p_code) then raise exception 'exists'; end if;
  insert into tt.leagues(code, data) values (p_code, p_data);
  insert into tt.league_players(code, player, secret_hash, admin) values (p_code, p_player, tt.hash(p_code, s), true);
  insert into tt.league_entries(code, player, key, data) values (p_code, p_player, 'profile', jsonb_build_object('name', n, 'joined', floor(extract(epoch from clock_timestamp()) * 1000)::bigint));
  return s;
end $$;

create or replace function public.tl_info(p_code text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('phase', l.data ->> 'phase', 'players', tt.seats(l.code, l.data)) from tt.leagues l where l.code = p_code
$$;

create or replace function public.tl_join(p_code text, p_player text, p_name text) returns text
language plpgsql security definer set search_path = '' as $$
declare d jsonb; s text := tt.new_secret(); n text := tt.clean_name(p_name);
begin
  if p_player is null or p_player !~ '^p[A-Za-z0-9]{8,40}$' then raise exception 'invalid code'; end if;
  select l.data into d from tt.leagues l where l.code = p_code for update;
  if d is null then raise exception 'unknown league'; end if;
  if d ->> 'phase' is distinct from 'join' then raise exception 'closed'; end if;
  if tt.seats(p_code, d) >= 6 then raise exception 'full'; end if;
  if (select count(*) from tt.league_players x where x.code = p_code) >= 40 then raise exception 'full'; end if;
  if exists (select 1 from tt.league_entries e where e.code = p_code and e.key = 'profile' and lower(e.data ->> 'name') = lower(n) and not tt.is_removed(d, e.player)) then raise exception 'name taken'; end if;
  if exists (select 1 from tt.league_players x where x.code = p_code and x.player = p_player) then raise exception 'exists'; end if;
  insert into tt.league_players(code, player, secret_hash) values (p_code, p_player, tt.hash(p_code, s));
  insert into tt.league_entries(code, player, key, data) values (p_code, p_player, 'profile', jsonb_build_object('name', n, 'joined', floor(extract(epoch from clock_timestamp()) * 1000)::bigint));
  return s;
end $$;

create or replace function public.tl_login(p_code text, p_secret text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('player', x.player, 'admin', x.admin) from tt.league_players x where x.code = p_code and x.secret_hash = tt.hash(p_code, p_secret) limit 1
$$;

create or replace function public.tl_reset_code(p_code text, p_player text, p_secret text, p_target text) returns text
language plpgsql security definer set search_path = '' as $$
declare s text := tt.new_secret();
begin
  if not tt.auth(p_code, p_player, p_secret) or not exists (select 1 from tt.league_players x where x.code = p_code and x.player = p_player and x.admin) then raise exception 'auth'; end if;
  update tt.league_players x set secret_hash = tt.hash(p_code, s) where x.code = p_code and x.player = p_target;
  if not found then raise exception 'auth'; end if;
  return s;
end $$;

-- everybody may change their own name, at any time; two people never share one
create or replace function public.tl_rename(p_code text, p_player text, p_secret text, p_name text) returns text
language plpgsql security definer set search_path = '' as $$
declare d jsonb; n text := tt.clean_name(p_name);
begin
  if not tt.auth(p_code, p_player, p_secret) then raise exception 'auth'; end if;
  select l.data into d from tt.leagues l where l.code = p_code for update;
  if d is null or tt.is_removed(d, p_player) then raise exception 'auth'; end if;
  if exists (select 1 from tt.league_entries e where e.code = p_code and e.key = 'profile' and e.player <> p_player and lower(e.data ->> 'name') = lower(n) and not tt.is_removed(d, e.player)) then raise exception 'name taken'; end if;
  update tt.league_entries e set data = jsonb_set(e.data, '{name}', to_jsonb(n)) where e.code = p_code and e.player = p_player and e.key = 'profile';
  if not found then raise exception 'auth'; end if;
  return n;
end $$;

create or replace function public.tl_save_league(p_code text, p_player text, p_secret text, p_data jsonb) returns integer
language plpgsql security definer set search_path = '' as $$
declare v int;
begin
  if not tt.auth(p_code, p_player, p_secret) then raise exception 'auth'; end if;
  if not exists (select 1 from tt.league_players x where x.code = p_code and x.player = p_player and x.admin) then raise exception 'not admin'; end if;
  if p_data is null or jsonb_typeof(p_data) <> 'object' or jsonb_typeof(p_data -> 'persons') is distinct from 'array' or octet_length(p_data::text) > 700000 then raise exception 'invalid data'; end if;
  update tt.leagues l set data = p_data, version = l.version + 1, updated_at = now() where l.code = p_code returning l.version into v;
  return v;
end $$;

-- scratch cards: the admin's phone lists who gets one (data.lots), the server draws the prize; nobody knows it before
create or replace function tt.draw_lot() returns integer language sql volatile set search_path = '' as $$
  select case when r < 35 then 0 when r < 60 then 2 when r < 82 then 5 when r < 95 then 10 else 25 end from (select floor(random() * 100) as r) x
$$;
create or replace function tt.lot_sum(p_code text, p_player text) returns integer language sql stable set search_path = '' as $$
  select coalesce(sum(case when e.data -> 'done' = 'true'::jsonb then trunc(tt.num(e.data -> 'win', 0))::int else 0 end), 0)::int
  from tt.league_entries e where e.code = p_code and e.player = p_player and e.key like 'lot:%'
$$;
-- first call: draw; with p_done: scratched open, from now on the money counts
create or replace function public.tl_scratch(p_code text, p_player text, p_secret text, p_id text, p_done boolean default false) returns integer
language plpgsql security definer set search_path = '' as $$
declare d jsonb; x jsonb; w int;
begin
  if p_id is null or p_id !~ '^\d{1,4}$' then raise exception 'invalid key'; end if;
  if not tt.auth(p_code, p_player, p_secret) then raise exception 'auth'; end if;
  perform 1 from tt.league_players y where y.code = p_code and y.player = p_player for update;
  select l.data into d from tt.leagues l where l.code = p_code;
  if tt.is_removed(d, p_player) then raise exception 'auth'; end if;
  select e.data into x from tt.league_entries e where e.code = p_code and e.player = p_player and e.key = 'lot:' || p_id;
  if x -> 'done' = 'true'::jsonb then return trunc(tt.num(x -> 'win', 0))::int; end if;
  if d ->> 'phase' = 'done' or not exists (select 1 from jsonb_array_elements(tt.arr(d -> 'lots')) l where l ->> 'id' = p_id and tt.arr(l -> 'to') ? p_player) then raise exception 'gone'; end if;
  w := case when x is null then tt.draw_lot() else trunc(tt.num(x -> 'win', 0))::int end;
  insert into tt.league_entries(code, player, key, data, at) values (p_code, p_player, 'lot:' || p_id, jsonb_build_object('win', w, 'done', coalesce(p_done, false)), clock_timestamp())
    on conflict (code, player, key) do update set data = excluded.data, at = excluded.at;
  return w;
end $$;

-- the slip for the whole season: open before the start, or (slip = ep1) from the end of the first episode until the next one begins
create or replace function tt.slip_open(d jsonb) returns boolean language sql immutable set search_path = '' as $$
  select case when d ->> 'slip' = 'ep1' then
    coalesce(d ->> 'ph', d ->> 'phase') = 'season' and coalesce(d #>> array['episodes', d ->> 'start', 'status'], '') = 'done'
    and not exists (select 1 from jsonb_each(case when jsonb_typeof(d -> 'episodes') = 'object' then d -> 'episodes' else '{}'::jsonb end) e
      where case when e.key ~ '^\d{1,2}$' then e.key::int <= 40 and e.key::int > tt.num(d -> 'start', 0) and e.value ->> 'status' in ('live', 'review', 'done') else false end)
  else coalesce(d ->> 'ph', d ->> 'phase', '') = 'join' end
$$;

-- one entry of one person: true = saved, false = not allowed any more (closed, over the limit, not enough money)
create or replace function public.tl_save_entry(p_code text, p_player text, p_secret text, p_key text, p_data jsonb, p_as text default null) returns boolean
language plpgsql security definer set search_path = '' as $$
declare d jsonb; f text; i text; t int; kind text; used int; cash int;
begin
  if p_data is null or jsonb_typeof(p_data) <> 'object' or octet_length(p_data::text) > 40000 then raise exception 'invalid data'; end if;
  if p_key is null or p_key !~ '^(season|bet:\d{1,2}|live:\d{1,2}:\d{1,2}|blitz:\d{1,4})$' then raise exception 'invalid key'; end if;
  if not tt.auth(p_code, p_player, p_secret) then raise exception 'auth'; end if;
  if p_as is not null and p_as <> p_player then return false; end if;
  perform 1 from tt.league_players x where x.code = p_code and x.player = p_player for update; -- one after the other, so nobody spends the same money twice
  select l.data into d from tt.leagues l where l.code = p_code;
  if tt.is_removed(d, p_player) then return false; end if;
  kind := split_part(p_key, ':', 1); f := split_part(p_key, ':', 2); i := split_part(p_key, ':', 3);
  t := tt.total(tt.stake_part(p_key, p_data));
  if t < 0 then return false; end if;
  if kind = 'bet' then if d #>> array['episodes', f, 'status'] is distinct from 'open' then return false; end if;
  elsif kind = 'live' then if not tt.live_open(d, f, i) then return false; end if;
  elsif kind = 'season' then if not coalesce(tt.slip_open(d), false) or t > tt.bud(d, 'season', 30) then return false; end if;
  else if not tt.blitz_open(d, f, 3000) or t > tt.bud(d, 'blitz', 10) then return false; end if;
  end if;
  if t > 0 then
    if kind in ('bet', 'live') then
      select coalesce(sum(tt.stake_of(e.key, e.data)), 0) into used from tt.league_entries e where e.code = p_code and e.player = p_player and e.key <> p_key and (e.key = 'bet:' || f or e.key like 'live:' || f || ':%');
      if t + used > tt.bud(d, 'ep', 25) then return false; end if;
    end if;
    select coalesce(sum(tt.stake_of(e.key, e.data)), 0) into used from tt.league_entries e where e.code = p_code and e.player = p_player and e.key <> p_key and tt.is_bet(e.key);
    cash := tt.bud(d, 'start', 100) + trunc(tt.num(d #> array['payout', p_player], 0))::int + tt.lot_sum(p_code, p_player) - used;
    if t > cash then return false; end if;
  end if;
  insert into tt.league_entries(code, player, key, data, at) values (p_code, p_player, p_key, p_data, clock_timestamp())
    on conflict (code, player, key) do update set data = excluded.data, at = excluded.at;
  return true;
end $$;

-- what one person may see: other people's bets stay hidden until they are closed
create or replace function tt.view(p_code text, p_player text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare lg record; reveal boolean; ents jsonb; stk jsonb; pots jsonb; odds jsonb;
begin
  select l.data, l.version into lg from tt.leagues l where l.code = p_code;
  if not found then return null; end if;
  reveal := lg.data ->> 'phase' = 'done'
    or exists (select 1 from jsonb_array_elements(tt.arr(lg.data -> 'couples')) c where coalesce(c ->> 'final', '') <> '')
    or exists (select 1 from jsonb_each(case when jsonb_typeof(lg.data -> 'episodes') = 'object' then lg.data -> 'episodes' else '{}'::jsonb end) e where e.value -> 'finale' = 'true'::jsonb and e.value ->> 'status' in ('review', 'done'));
  with r as (
    select e.player, e.key, e.data, e.at, split_part(e.key, ':', 1) as kind, split_part(e.key, ':', 2) as f, split_part(e.key, ':', 3) as i
    from tt.league_entries e where e.code = p_code
  )
  select coalesce(jsonb_agg(jsonb_build_object('player', r.player, 'key', r.key, 'at', to_char(r.at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
      'data', case when r.player <> p_player and case r.kind
          when 'bet' then coalesce(lg.data #>> array['episodes', r.f, 'status'], 'open') = 'open'
          when 'live' then tt.live_open(lg.data, r.f, r.i)
          when 'blitz' then tt.blitz_open(lg.data, r.f, 3000)
          when 'season' then not coalesce(reveal, false)
          else false end then '{"hidden":true}'::jsonb else r.data end) order by r.at, r.player, r.key), '[]'::jsonb),
    coalesce(jsonb_object_agg(r.player || '|' || r.key, tt.stake_of(r.key, r.data)) filter (where tt.is_bet(r.key)), '{}'::jsonb)
  into ents, stk from r;
  -- one line per person, question and answer
  with r as (
    select e.player, split_part(e.key, ':', 1) as kind, e.key, split_part(e.key, ':', 2) as f, split_part(e.key, ':', 3) as i, tt.stake_part(e.key, e.data) as st
    from tt.league_entries e where e.code = p_code and tt.is_bet(e.key)
  ), s as (
    select r.kind, case when r.kind = 'season' then q.key else r.f || ':' || q.key end as k, r.player, o.key as o, o.value as v
      from r cross join lateral jsonb_each(case when jsonb_typeof(r.st) = 'object' then r.st else '{}'::jsonb end) q
      cross join lateral jsonb_each(case when jsonb_typeof(q.value) = 'object' then q.value else '{}'::jsonb end) o where r.kind in ('bet', 'season')
    union all
    select r.kind, case when r.kind = 'live' then r.f || ':' || r.i else r.f end, r.player, o.key, o.value
      from r cross join lateral jsonb_each(case when jsonb_typeof(r.st) = 'object' then r.st else '{}'::jsonb end) o where r.kind in ('live', 'blitz')
  ), n as (
    select s.kind, s.k, s.player, s.o, (s.v #>> '{}')::int as v from s where tt.okn(s.v)
  ), p as (
    select n.kind, n.k, sum(n.v) as t, count(distinct n.player) filter (where n.v > 0) as who from n group by n.kind, n.k
  ), oo as (
    select n.kind, n.k, n.o, sum(n.v) as t from n where n.v > 0 group by n.kind, n.k, n.o
  ), ok as (
    select oo.kind, oo.k, jsonb_object_agg(oo.o, oo.t) as j from oo join p on p.kind = oo.kind and p.k = oo.k where p.who >= 3 group by oo.kind, oo.k
  )
  select '{"bet":{},"live":{},"blitz":{},"season":{}}'::jsonb || coalesce((select jsonb_object_agg(x.kind, x.j) from (select p.kind, jsonb_object_agg(p.k, p.t) as j from p group by p.kind) x), '{}'::jsonb),
         '{"bet":{},"live":{},"blitz":{},"season":{}}'::jsonb || coalesce((select jsonb_object_agg(x.kind, x.j) from (select ok.kind, jsonb_object_agg(ok.k, ok.j) as j from ok group by ok.kind) x), '{}'::jsonb)
  into pots, odds;
  return jsonb_build_object('data', lg.data, 'version', lg.version, 'entries', ents, 'pots', pots, 'stk', stk, 'odds', odds,
    'now', floor(extract(epoch from clock_timestamp()) * 1000)::bigint);
end $$;

create or replace function public.tl_get(p_code text, p_player text, p_secret text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare adm boolean;
begin
  if not exists (select 1 from tt.leagues l where l.code = p_code) then return null; end if;
  select x.admin into adm from tt.league_players x where x.code = p_code and x.player = p_player and x.secret_hash = tt.hash(p_code, p_secret);
  if adm is null then return jsonb_build_object('auth', false); end if;
  return tt.view(p_code, p_player) || jsonb_build_object('me', jsonb_build_object('player', p_player, 'admin', adm));
end $$;

-- the iPad next to the TV: looks on with the link alone, so every open bet stays hidden from it
create or replace function public.tl_watch(p_code text) returns jsonb
language sql stable security definer set search_path = '' as $$ select tt.view(p_code, '') $$;

-- nobody but the owner touches tables and helpers; phones may call exactly these eleven functions
revoke all on all tables in schema tt from public;
revoke execute on all functions in schema tt from public;
revoke execute on function public.tl_create(text, jsonb, text, text), public.tl_info(text), public.tl_join(text, text, text), public.tl_login(text, text),
  public.tl_reset_code(text, text, text, text), public.tl_save_league(text, text, text, jsonb), public.tl_save_entry(text, text, text, text, jsonb, text), public.tl_get(text, text, text), public.tl_watch(text), public.tl_rename(text, text, text, text), public.tl_scratch(text, text, text, text, boolean) from public;
grant execute on function public.tl_create(text, jsonb, text, text), public.tl_info(text), public.tl_join(text, text, text), public.tl_login(text, text),
  public.tl_reset_code(text, text, text, text), public.tl_save_league(text, text, text, jsonb), public.tl_save_entry(text, text, text, text, jsonb, text), public.tl_get(text, text, text), public.tl_watch(text), public.tl_rename(text, text, text, text), public.tl_scratch(text, text, text, text, boolean) to anon, authenticated;

-- People of Jamnagar — database setup
-- Paste this whole file into Supabase → SQL Editor → New query → Run.
-- Safe to run once on a new project.

-- ========== Profiles ==========
create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  role text check (char_length(role) <= 60),
  tribe text not null default 'friend' check (tribe in ('founder','creator','friend')),
  area text,
  color text check (color ~ '^#[0-9a-fA-F]{6}$'),
  tags text[] default '{}' check (cardinality(tags) <= 6),
  looking text check (char_length(looking) <= 60),
  link text check (link is null or link ~ '^https://'),
  x real, z real,
  avatar_url text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);
alter table public.profiles enable row level security;
create policy "members see profiles" on public.profiles for select to authenticated using (true);
create policy "own profile insert" on public.profiles for insert to authenticated with check (id = auth.uid());
create policy "own profile update" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
create policy "own profile delete" on public.profiles for delete to authenticated using (id = auth.uid());

-- ========== Moderators ==========
create table public.moderators (user_id uuid primary key references auth.users on delete cascade);
alter table public.moderators enable row level security;
create policy "members see moderators" on public.moderators for select to authenticated using (true);
create or replace function public.is_mod() returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.moderators where user_id = auth.uid()) $$;

-- ========== Blocks ==========
create table public.blocks (
  blocker uuid not null default auth.uid() references auth.users on delete cascade,
  blocked uuid not null references auth.users on delete cascade,
  created_at timestamptz default now(),
  primary key (blocker, blocked)
);
alter table public.blocks enable row level security;
create policy "own blocks" on public.blocks for all to authenticated using (blocker = auth.uid()) with check (blocker = auth.uid());
create or replace function public.is_blocked(a uuid, b uuid) returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.blocks where (blocker = a and blocked = b) or (blocker = b and blocked = a)) $$;

-- ========== Events ==========
create table public.events (
  id uuid primary key default gen_random_uuid(),
  host uuid not null default auth.uid() references public.profiles on delete cascade,
  title text not null check (char_length(title) between 3 and 70),
  kind text not null,
  place text not null,
  starts_at timestamptz not null,
  description text check (char_length(description) <= 600),
  cap int check (cap is null or cap between 2 and 1000),
  hidden boolean not null default false,
  created_at timestamptz default now()
);
alter table public.events enable row level security;
create policy "anyone sees events" on public.events for select using (not hidden or host = auth.uid() or public.is_mod());
create policy "host creates" on public.events for insert to authenticated with check (host = auth.uid());
create policy "host or mod edits" on public.events for update to authenticated using (host = auth.uid() or public.is_mod());
create policy "host or mod deletes" on public.events for delete to authenticated using (host = auth.uid() or public.is_mod());
-- up to 3 new events per user per day
create or replace function public.limit_events() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from public.events where host = new.host and created_at > now() - interval '1 day') >= 3 then
    raise exception 'You can post up to 3 events a day';
  end if;
  return new;
end $$;
create trigger events_limit before insert on public.events for each row execute function public.limit_events();

-- ========== Registrations ==========
create table public.registrations (
  event_id uuid not null references public.events on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  created_at timestamptz default now(),
  primary key (event_id, user_id)
);
alter table public.registrations enable row level security;
create policy "members see registrations" on public.registrations for select to authenticated using (true);
create policy "register self" on public.registrations for insert to authenticated with check (user_id = auth.uid());
create policy "unregister self" on public.registrations for delete to authenticated using (user_id = auth.uid() or exists (select 1 from public.events e where e.id = event_id and e.host = auth.uid()));
create or replace function public.check_cap() returns trigger language plpgsql security definer set search_path = public as $$
declare c int;
begin
  select cap into c from public.events where id = new.event_id;
  if c is not null and (select count(*) from public.registrations where event_id = new.event_id) >= c then
    raise exception 'This event is full';
  end if;
  return new;
end $$;
create trigger registrations_cap before insert on public.registrations for each row execute function public.check_cap();
-- public count for logged-out visitors
create or replace view public.event_counts with (security_invoker = false) as
  select event_id, count(*)::int as going from public.registrations group by event_id;
grant select on public.event_counts to anon, authenticated;

-- ========== Waves (a wave both ways = chat unlocked) ==========
create table public.waves (
  from_id uuid not null default auth.uid() references public.profiles on delete cascade,
  to_id uuid not null references public.profiles on delete cascade,
  created_at timestamptz default now(),
  primary key (from_id, to_id),
  check (from_id <> to_id)
);
alter table public.waves enable row level security;
create policy "see own waves" on public.waves for select to authenticated using (from_id = auth.uid() or to_id = auth.uid());
create policy "send wave" on public.waves for insert to authenticated with check (from_id = auth.uid() and not public.is_blocked(from_id, to_id));
create policy "undo wave" on public.waves for delete to authenticated using (from_id = auth.uid());
create or replace function public.connected(a uuid, b uuid) returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.waves where from_id = a and to_id = b)
         and exists (select 1 from public.waves where from_id = b and to_id = a)
         and not public.is_blocked(a, b) $$;

-- ========== Chat rooms ==========
create table public.rooms (
  id text primary key,
  name text not null,
  kind text not null check (kind in ('tribe','area','event','city'))
);
alter table public.rooms enable row level security;
create policy "members see rooms" on public.rooms for select to authenticated using (true);
insert into public.rooms (id, name, kind) values
  ('city','All of Jamnagar','city'),
  ('founders','Founders','tribe'),('creators','Creators','tribe'),('friends','Friends','tribe');

create table public.messages (
  id bigint generated always as identity primary key,
  room_id text not null references public.rooms on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  body text not null check (char_length(body) between 1 and 1000),
  hidden boolean not null default false,
  created_at timestamptz default now()
);
create index on public.messages (room_id, created_at desc);
alter table public.messages enable row level security;
create policy "members read rooms" on public.messages for select to authenticated
  using ((not hidden or public.is_mod()) and not public.is_blocked(auth.uid(), user_id));
create policy "members post" on public.messages for insert to authenticated with check (user_id = auth.uid());
create policy "author deletes" on public.messages for delete to authenticated using (user_id = auth.uid() or public.is_mod());
create policy "mods hide" on public.messages for update to authenticated using (public.is_mod());

-- ========== Direct messages (only after both waved) ==========
create table public.dms (
  id bigint generated always as identity primary key,
  from_id uuid not null default auth.uid() references public.profiles on delete cascade,
  to_id uuid not null references public.profiles on delete cascade,
  body text not null check (char_length(body) between 1 and 1000),
  created_at timestamptz default now()
);
create index on public.dms (from_id, to_id, created_at desc);
alter table public.dms enable row level security;
create policy "see own dms" on public.dms for select to authenticated
  using ((from_id = auth.uid() or to_id = auth.uid()) and not public.is_blocked(from_id, to_id));
create policy "send dm when connected" on public.dms for insert to authenticated
  with check (from_id = auth.uid() and public.connected(from_id, to_id));

-- slow down spam: max 8 messages a minute per person (rooms + DMs)
create or replace function public.rate_limit() returns trigger language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); n int;
begin
  select (select count(*) from public.messages where user_id = uid and created_at > now() - interval '1 minute')
       + (select count(*) from public.dms where from_id = uid and created_at > now() - interval '1 minute') into n;
  if n >= 8 then raise exception 'Slow down a little — try again in a minute'; end if;
  return new;
end $$;
create trigger messages_rate before insert on public.messages for each row execute function public.rate_limit();
create trigger dms_rate before insert on public.dms for each row execute function public.rate_limit();

-- ========== Reports (3 reports hide a message until reviewed) ==========
create table public.reports (
  id bigint generated always as identity primary key,
  reporter uuid not null default auth.uid() references auth.users on delete cascade,
  target_type text not null check (target_type in ('message','dm','profile','event')),
  target_id text not null,
  reason text check (char_length(reason) <= 300),
  resolved boolean not null default false,
  created_at timestamptz default now(),
  unique (reporter, target_type, target_id)
);
alter table public.reports enable row level security;
create policy "file report" on public.reports for insert to authenticated with check (reporter = auth.uid());
create policy "mods see reports" on public.reports for select to authenticated using (public.is_mod() or reporter = auth.uid());
create policy "mods resolve" on public.reports for update to authenticated using (public.is_mod());
create or replace function public.auto_hide() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.target_type = 'message' and (select count(*) from public.reports where target_type = 'message' and target_id = new.target_id) >= 3 then
    update public.messages set hidden = true where id = new.target_id::bigint;
  elsif new.target_type = 'event' and (select count(*) from public.reports where target_type = 'event' and target_id = new.target_id) >= 3 then
    update public.events set hidden = true where id = new.target_id::uuid;
  end if;
  return new;
end $$;
create trigger reports_hide after insert on public.reports for each row execute function public.auto_hide();

-- ========== Live updates ==========
alter publication supabase_realtime add table public.messages, public.dms, public.waves, public.registrations, public.events, public.profiles;

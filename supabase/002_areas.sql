-- Run once after schema.sql and grants.sql.
-- 1) Zone chat rooms
insert into public.rooms (id, name, kind) values
  ('z-oldcity','Old City','area'),
  ('z-lakhota','Lakhota & Park Colony','area'),
  ('z-north','Patel Colony & North','area'),
  ('z-west','West · Indira Marg & Khodiyar','area'),
  ('z-south','South · Ranjit Sagar Road','area'),
  ('z-east','East · Gulab Nagar','area')
on conflict (id) do nothing;

-- 2) Exact area positions, set by moderators by dragging pins on the map
create table if not exists public.area_positions (
  k text primary key,
  lat double precision not null check (lat between 22.3 and 22.6),
  lon double precision not null check (lon between 69.9 and 70.2),
  updated_by uuid default auth.uid() references auth.users on delete set null,
  updated_at timestamptz default now()
);
alter table public.area_positions enable row level security;
drop policy if exists "anyone reads positions" on public.area_positions;
create policy "anyone reads positions" on public.area_positions for select using (true);
drop policy if exists "mods place areas" on public.area_positions;
create policy "mods place areas" on public.area_positions for insert to authenticated with check (public.is_mod());
drop policy if exists "mods move areas" on public.area_positions;
create policy "mods move areas" on public.area_positions for update to authenticated using (public.is_mod()) with check (public.is_mod());
grant select on public.area_positions to anon, authenticated;
grant insert, update on public.area_positions to authenticated;

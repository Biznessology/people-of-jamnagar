-- Run after schema.sql: lets the website (anon / signed-in roles) reach the tables.
-- Row-level security policies still decide which rows each person can see or change.
grant usage on schema public to anon, authenticated;
grant select on public.events, public.event_counts to anon;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant execute on all functions in schema public to anon, authenticated;

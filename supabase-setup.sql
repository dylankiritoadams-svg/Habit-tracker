-- Habit tracker: sync setup for Supabase.
-- Paste this whole file into your project's SQL Editor and press Run. It is safe to run more than once.

-- 1. One table holds everything the app syncs. Each row is one item (a habit, a review, a day's time, ...).
create table if not exists public.records (
  user_id    uuid not null default auth.uid() references auth.users (id) on delete cascade,
  kind       text not null,
  id         text not null,
  data       jsonb,
  deleted    boolean not null default false,
  updated_at timestamptz not null default clock_timestamp(),
  primary key (user_id, kind, id)
);
create index if not exists records_user_updated on public.records (user_id, updated_at);

-- Every change gets a fresh timestamp, so each device can ask for "everything since I last looked".
create or replace function public.records_touch() returns trigger
language plpgsql as $$
begin
  new.updated_at := clock_timestamp();
  return new;
end $$;
drop trigger if exists records_touch on public.records;
create trigger records_touch before insert or update on public.records
  for each row execute function public.records_touch();

-- 2. Row-level security: you can only ever read or change your own rows.
alter table public.records enable row level security;
drop policy if exists "Own records only" on public.records;
create policy "Own records only" on public.records
  for all to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
grant select, insert, update, delete on public.records to authenticated;

-- 3. A private bucket for the small photo previews. Each account can only use its own folder.
insert into storage.buckets (id, name, public)
values ('photos', 'photos', false)
on conflict (id) do nothing;

drop policy if exists "Own photo previews: read" on storage.objects;
drop policy if exists "Own photo previews: add" on storage.objects;
drop policy if exists "Own photo previews: replace" on storage.objects;
drop policy if exists "Own photo previews: delete" on storage.objects;
create policy "Own photo previews: read" on storage.objects for select to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "Own photo previews: add" on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "Own photo previews: replace" on storage.objects for update to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "Own photo previews: delete" on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);

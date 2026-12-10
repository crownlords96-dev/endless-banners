-- Crown 96: chat + profiles schema for Supabase.
-- Run once in the Supabase dashboard: SQL Editor > New query > paste > Run.
-- Also enable: Authentication > Sign In / Providers > "Allow anonymous sign-ins".

-- ---------------------------------------------------------------- profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 2 and 16),
  cls text not null default 'knight',
  lvl int not null default 1,
  best int not null default 0,
  icon text not null default 'knight',
  frame text not null default 'wood',
  bio text not null default '' check (char_length(bio) <= 120),
  updated_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
drop policy if exists "profiles readable" on public.profiles;
create policy "profiles readable" on public.profiles for select to authenticated using (true);
drop policy if exists "own profile insert" on public.profiles;
create policy "own profile insert" on public.profiles for insert to authenticated with check (id = auth.uid());
drop policy if exists "own profile update" on public.profiles;
create policy "own profile update" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- ---------------------------------------------------------------- bans (moderators add rows here)
create table if not exists public.banned (
  user_id uuid primary key,
  reason text,
  until timestamptz,             -- null = permanent
  created_at timestamptz not null default now()
);
alter table public.banned enable row level security;   -- no policies: only the dashboard can read/write

create or replace function public.is_banned(uid uuid) returns boolean
language sql security definer set search_path = public stable as $$
  select exists(select 1 from public.banned b where b.user_id = uid and (b.until is null or b.until > now()));
$$;

-- ---------------------------------------------------------------- messages
-- channel = 'global' or 'dm:<uuid-a>:<uuid-b>' (ids sorted)
create table if not exists public.messages (
  id bigint generated always as identity primary key,
  channel text not null check (channel = 'global' or channel like 'dm:%'),
  sender uuid not null default auth.uid() references auth.users(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 200),
  name text not null default 'Player',
  cls text not null default 'knight',
  icon text not null default 'knight',
  frame text not null default 'wood',
  lvl int not null default 1,
  created_at timestamptz not null default now()
);
create index if not exists messages_channel_id on public.messages (channel, id);
alter table public.messages enable row level security;

drop policy if exists "read global and own dms" on public.messages;
create policy "read global and own dms" on public.messages for select to authenticated
  using (channel = 'global' or (channel like 'dm:%' and position(auth.uid()::text in channel) > 0));

drop policy if exists "send as self" on public.messages;
create policy "send as self" on public.messages for insert to authenticated
  with check (
    sender = auth.uid()
    and not public.is_banned(auth.uid())
    and (channel = 'global' or (channel like 'dm:%' and position(auth.uid()::text in channel) > 0))
  );

-- server-side spam limit: 1 message per 1.5 s, 8 per minute
create or replace function public.messages_rate_limit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from public.messages where sender = new.sender and created_at > now() - interval '1.5 seconds') then
    raise exception 'slow down';
  end if;
  if (select count(*) from public.messages where sender = new.sender and created_at > now() - interval '1 minute') >= 8 then
    raise exception 'too many messages';
  end if;
  return new;
end $$;
drop trigger if exists messages_rate_limit on public.messages;
create trigger messages_rate_limit before insert on public.messages for each row execute function public.messages_rate_limit();

-- ---------------------------------------------------------------- reports
create table if not exists public.reports (
  id bigint generated always as identity primary key,
  reporter uuid not null default auth.uid(),
  target uuid not null,
  message_id bigint,
  body text,
  reason text not null check (reason in ('Offensive', 'Spam', 'Cheating', 'Other')),
  created_at timestamptz not null default now()
);
alter table public.reports enable row level security;
drop policy if exists "file reports" on public.reports;
create policy "file reports" on public.reports for insert to authenticated with check (reporter = auth.uid());

-- ---------------------------------------------------------------- housekeeping (optional)
-- Keeps the free 500 MB database small: deletes world-chat messages older than 7 days.
-- Enable "pg_cron" in Database > Extensions first, then run:
-- select cron.schedule('chat-cleanup', '0 3 * * *', $$delete from public.messages where channel = 'global' and created_at < now() - interval '7 days'$$);

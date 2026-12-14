-- =============================================================================
-- SASIS INVITATION · Supabase PostgreSQL
-- RSVP and public guestbook storage
-- =============================================================================

create table if not exists public.sasis_rsvp_greetings (
  id uuid primary key default gen_random_uuid(),
  invitation_slug varchar(100) not null,
  guest_name varchar(150) not null,
  attendance varchar(20) not null
    check (attendance in ('hadir', 'tidak_hadir', 'ragu')),
  total_guests integer not null default 0
    check (total_guests between 0 and 5),
  message text not null default '(tanpa ucapan)'
    check (char_length(message) <= 400),
  created_at timestamptz not null default now(),
  is_hidden boolean not null default false,
  constraint sasis_rsvp_slug_length
    check (char_length(trim(invitation_slug)) between 1 and 100),
  constraint sasis_rsvp_guest_name_length
    check (char_length(trim(guest_name)) between 2 and 150)
);

-- Safe upgrades for an earlier version of the RSVP table.
alter table public.sasis_rsvp_greetings
  add column if not exists total_guests integer not null default 0;
alter table public.sasis_rsvp_greetings
  add column if not exists message text not null default '(tanpa ucapan)';
alter table public.sasis_rsvp_greetings
  add column if not exists is_hidden boolean not null default false;

create index if not exists idx_sasis_rsvp_slug_created
  on public.sasis_rsvp_greetings (invitation_slug, created_at desc);

-- Invitation metadata is optional and not currently used for private editor data.
create table if not exists public.sasis_invitation_meta (
  slug varchar(100) primary key,
  title varchar(200) not null,
  category varchar(50) not null default 'wedding',
  groom_name varchar(100),
  bride_name varchar(100),
  event_date timestamptz,
  theme_id varchar(50) not null default 'minimalis',
  music_url text,
  created_at timestamptz not null default now()
);

alter table public.sasis_rsvp_greetings enable row level security;
alter table public.sasis_invitation_meta enable row level security;

-- Recreate only the public policies managed by this schema.
drop policy if exists "Public can view active rsvp greetings"
  on public.sasis_rsvp_greetings;
drop policy if exists "Public can insert rsvp greeting"
  on public.sasis_rsvp_greetings;
drop policy if exists "Sasis public guestbook read"
  on public.sasis_rsvp_greetings;
drop policy if exists "Sasis public RSVP insert"
  on public.sasis_rsvp_greetings;
drop policy if exists "Public can read invitation meta"
  on public.sasis_invitation_meta;
drop policy if exists "Sasis public invitation metadata read"
  on public.sasis_invitation_meta;

create policy "Sasis public guestbook read"
  on public.sasis_rsvp_greetings
  for select to anon, authenticated
  using (
    is_hidden = false
    and message <> ''
    and message <> '(tanpa ucapan)'
  );

create policy "Sasis public RSVP insert"
  on public.sasis_rsvp_greetings
  for insert to anon, authenticated
  with check (
    char_length(trim(invitation_slug)) between 1 and 100
    and char_length(trim(guest_name)) between 2 and 150
    and attendance in ('hadir', 'tidak_hadir', 'ragu')
    and total_guests between 0 and 5
    and char_length(message) <= 400
  );

create policy "Sasis public invitation metadata read"
  on public.sasis_invitation_meta
  for select to anon, authenticated
  using (true);

-- Least-privilege grants: public clients can submit RSVP and read only
-- the columns rendered in the public guestbook. They cannot update/delete
-- rows or read moderation flags and guest counts.
grant usage on schema public to anon, authenticated;
revoke all privileges on table public.sasis_rsvp_greetings
  from public, anon, authenticated;
grant select (
  invitation_slug, guest_name, attendance, message, created_at
) on public.sasis_rsvp_greetings to anon, authenticated;
grant insert (
  invitation_slug, guest_name, attendance, total_guests, message
) on public.sasis_rsvp_greetings to anon, authenticated;

revoke all privileges on table public.sasis_invitation_meta
  from public, anon, authenticated;
grant select (
  slug, title, category, groom_name, bride_name,
  event_date, theme_id, music_url, created_at
) on public.sasis_invitation_meta to anon, authenticated;

-- Optional Realtime publication registration (guestbook also loads via REST).
do $$
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) and not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'sasis_rsvp_greetings'
  ) then
    alter publication supabase_realtime
      add table public.sasis_rsvp_greetings;
  end if;
end
$$;

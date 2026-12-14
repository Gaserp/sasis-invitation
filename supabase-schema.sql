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

-- Optional public invitation metadata. The editor's private data is not stored here.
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

-- Replace policies managed by this project.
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

-- Public clients cannot query RSVP rows directly. They can only call the
-- slug-scoped RPC below, which returns public guestbook fields and at most 60 rows.
create or replace function public.sasis_get_guestbook(p_invitation_slug text)
returns table (
  guest_name varchar(150),
  attendance varchar(20),
  message text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $function$
  select r.guest_name, r.attendance, r.message, r.created_at
  from public.sasis_rsvp_greetings as r
  where r.invitation_slug = p_invitation_slug
    and p_invitation_slug ~ '^[a-z0-9-]{1,100}$'
    and r.is_hidden = false
    and r.message <> ''
    and r.message <> '(tanpa ucapan)'
  order by r.created_at desc
  limit 60;
$function$;

grant usage on schema public to anon, authenticated;
revoke all privileges on table public.sasis_rsvp_greetings
  from public, anon, authenticated;
grant insert (
  invitation_slug, guest_name, attendance, total_guests, message
) on public.sasis_rsvp_greetings to anon, authenticated;
revoke all on function public.sasis_get_guestbook(text)
  from public, anon, authenticated;
grant execute on function public.sasis_get_guestbook(text)
  to anon, authenticated;

revoke all privileges on table public.sasis_invitation_meta
  from public, anon, authenticated;
grant select (
  slug, title, category, groom_name, bride_name,
  event_date, theme_id, music_url, created_at
) on public.sasis_invitation_meta to anon, authenticated;

-- Optional Realtime publication registration (guestbook also loads via RPC).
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

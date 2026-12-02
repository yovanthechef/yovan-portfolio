-- Run this once in Supabase: SQL Editor > New query > paste > Run.

create table if not exists admins (user_id uuid primary key references auth.users on delete cascade);

create or replace function public.is_admin() returns boolean
language sql security definer stable set search_path = public
as $$ select exists (select 1 from admins where user_id = auth.uid()) $$;

create table if not exists albums (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  year text,
  description text,
  cover_photo uuid,
  sort_order int not null default 0,
  published boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists photos (
  id uuid primary key default gen_random_uuid(),
  album_id uuid not null references albums(id) on delete cascade,
  path text not null,
  caption text,
  alt text,
  taken_on date,
  width int,
  height int,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);
alter table albums drop constraint if exists albums_cover_fk;
alter table albums add constraint albums_cover_fk foreign key (cover_photo) references photos(id) on delete set null;

alter table admins enable row level security;
alter table albums enable row level security;
alter table photos enable row level security;

create policy "admin reads own row" on admins for select to authenticated using (user_id = auth.uid());
create policy "public reads published albums" on albums for select using (published or public.is_admin());
create policy "admin writes albums" on albums for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "public reads published photos" on photos for select
  using (exists (select 1 from albums a where a.id = album_id and a.published) or public.is_admin());
create policy "admin writes photos" on photos for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Image storage: public-readable files, admin-only writes, images only, 10 MB max
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('gallery', 'gallery', true, 10485760, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;
create policy "admin manages gallery files" on storage.objects for all to authenticated
  using (bucket_id = 'gallery' and public.is_admin()) with check (bucket_id = 'gallery' and public.is_admin());

-- AFTER you create your own login (Authentication > Users > Add user), make it the admin:
-- insert into admins (user_id) select id from auth.users where email = 'YOUR_EMAIL_HERE';

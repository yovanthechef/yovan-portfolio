-- OPTIONAL. Run once in Supabase: SQL Editor > New query > paste > Run.
-- Safe to run more than once: it only creates what is missing and never changes existing data.
--
-- Why this file exists: the original schema.sql does not create the "entries" and "settings" tables,
-- although the website and admin use them. If your project already has them, nothing here will change them.
-- It also adds an "enquiries" table so the website's contact form can save messages to the admin Inbox.

-- Text sections (story, learning, challenges, milestones, experience)
create table if not exists entries (
  id uuid primary key default gen_random_uuid(),
  section text not null,
  data jsonb not null default '{}'::jsonb,
  sort_order int not null default 0,
  published boolean not null default true,
  created_at timestamptz not null default now()
);

-- Profile, about, headings and theme settings
create table if not exists settings (
  key text primary key,
  data jsonb not null default '{}'::jsonb
);

-- Contact-form messages
create table if not exists enquiries (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 200),
  email text not null check (char_length(email) between 3 and 320),
  message text not null check (char_length(message) between 1 and 5000),
  read boolean not null default false,
  created_at timestamptz not null default now()
);

alter table entries enable row level security;
alter table settings enable row level security;
alter table enquiries enable row level security;

do $$ begin
  if not exists (select 1 from pg_policies where tablename='entries' and policyname='public reads published entries') then
    create policy "public reads published entries" on entries for select using (published or public.is_admin());
  end if;
  if not exists (select 1 from pg_policies where tablename='entries' and policyname='admin writes entries') then
    create policy "admin writes entries" on entries for all to authenticated using (public.is_admin()) with check (public.is_admin());
  end if;
  if not exists (select 1 from pg_policies where tablename='settings' and policyname='public reads settings') then
    create policy "public reads settings" on settings for select using (true);
  end if;
  if not exists (select 1 from pg_policies where tablename='settings' and policyname='admin writes settings') then
    create policy "admin writes settings" on settings for all to authenticated using (public.is_admin()) with check (public.is_admin());
  end if;
  -- Anyone may send an enquiry; only the admin can read, update or delete them.
  if not exists (select 1 from pg_policies where tablename='enquiries' and policyname='anyone sends enquiry') then
    create policy "anyone sends enquiry" on enquiries for insert to anon, authenticated with check (true);
  end if;
  if not exists (select 1 from pg_policies where tablename='enquiries' and policyname='admin manages enquiries') then
    create policy "admin manages enquiries" on enquiries for all to authenticated using (public.is_admin()) with check (public.is_admin());
  end if;
end $$;

-- Resume upload: the admin uploads the resume as a PDF into the "gallery" bucket, but schema.sql only
-- allows images there. If resume upload fails with a file-type error, run this line too:
-- update storage.buckets set allowed_mime_types = array['image/jpeg','image/png','image/webp','application/pdf'] where id = 'gallery';

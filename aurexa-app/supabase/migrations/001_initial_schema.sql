-- Aurexa Learning App: initial Supabase schema
-- Apply in a NEW Supabase project only after reviewing the setup guide.
-- School codes and student registration requests are handled by trusted Edge Functions;
-- never expose the service-role key in browser code.

create extension if not exists pgcrypto;

create table if not exists public.schools (
  id uuid primary key default gen_random_uuid(),
  school_name text not null,
  school_code_hash text not null unique,
  status text not null default 'pending' check (status in ('pending','active','suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Safe directory: school names may be shown in a registration search,
-- but school codes and internal status are not exposed here.
create table if not exists public.school_directory (
  school_id uuid primary key references public.schools(id) on delete cascade,
  school_name text not null,
  is_listed boolean not null default true
);

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.school_memberships (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  school_id uuid not null references public.schools(id) on delete cascade,
  role text not null check (role in ('school_admin','teacher','student')),
  membership_status text not null default 'pending' check (membership_status in ('pending','active','rejected','suspended')),
  class_level smallint check (class_level between 1 and 8),
  section text,
  roll_number text,
  created_at timestamptz not null default now(),
  approved_at timestamptz,
  approved_by uuid references auth.users(id),
  constraint student_class_required check (role <> 'student' or class_level is not null),
  constraint student_section_required check (role <> 'student' or nullif(trim(section),'') is not null),
  constraint student_roll_required check (role <> 'student' or nullif(trim(roll_number),'') is not null)
);

create unique index if not exists one_student_roll_per_class
on public.school_memberships(school_id, class_level, lower(section), roll_number)
where role = 'student' and membership_status in ('pending','active');

create index if not exists memberships_user_idx on public.school_memberships(user_id);
create index if not exists memberships_school_idx on public.school_memberships(school_id, membership_status);

create table if not exists public.student_registration_requests (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete cascade,
  student_name text not null,
  class_level smallint not null check (class_level between 1 and 8),
  section text not null,
  roll_number text not null,
  request_status text not null default 'pending' check (request_status in ('pending','approved','rejected')),
  school_verified_by uuid references auth.users(id),
  school_verified_at timestamptz,
  created_at timestamptz not null default now(),
  constraint registration_section_not_blank check (length(trim(section)) > 0),
  constraint registration_roll_not_blank check (length(trim(roll_number)) > 0)
);

create index if not exists student_requests_school_status_idx
on public.student_registration_requests(school_id, request_status, created_at desc);

create table if not exists public.learning_resources (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  subject text not null,
  resource_type text not null check (resource_type in ('book','chapter','worksheet','quiz','answer_key','video','other')),
  class_level smallint check (class_level between 1 and 8),
  school_id uuid references public.schools(id) on delete cascade,
  storage_path text,
  external_url text,
  publication_status text not null default 'draft' check (publication_status in ('draft','published','archived')),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint resource_location_required check (storage_path is not null or external_url is not null)
);

create index if not exists resources_class_status_idx
on public.learning_resources(class_level, publication_status);
create index if not exists resources_school_idx on public.learning_resources(school_id);

-- Security-definer helpers avoid recursive membership-table RLS checks.
create or replace function public.has_active_school_role(target_school uuid, allowed_roles text[] default null)
returns boolean
language sql stable security definer
set search_path = public, auth
as $$
  select exists (
    select 1 from public.school_memberships m
    join public.schools s on s.id = m.school_id
    where m.user_id = auth.uid()
      and m.school_id = target_school
      and m.membership_status = 'active'
      and s.status = 'active'
      and (allowed_roles is null or m.role = any(allowed_roles))
  );
$$;

create or replace function public.has_active_school_class(target_school uuid, target_class smallint)
returns boolean
language sql stable security definer
set search_path = public, auth
as $
  select exists (
    select 1 from public.school_memberships m
    join public.schools sc on sc.id = m.school_id
    where m.user_id = auth.uid()
      and m.school_id = target_school
      and m.role = 'teacher'
      and m.membership_status = 'active'
      and sc.status = 'active'
      and m.class_level = target_class
  );
$;

create or replace function public.is_aurexa_admin()
returns boolean
language sql stable security definer
set search_path = auth
as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'aurexa_admin', false);
$$;

revoke all on function public.has_active_school_role(uuid,text[]) from public;
revoke all on function public.has_active_school_class(uuid,smallint) from public;
revoke all on function public.is_aurexa_admin() from public;
grant execute on function public.has_active_school_role(uuid,text[]) to authenticated;
grant execute on function public.has_active_school_class(uuid,smallint) to authenticated;
grant execute on function public.is_aurexa_admin() to authenticated;

alter table public.schools enable row level security;
alter table public.school_directory enable row level security;
alter table public.profiles enable row level security;
alter table public.school_memberships enable row level security;
alter table public.student_registration_requests enable row level security;
alter table public.learning_resources enable row level security;

-- No direct browser reads of schools: this table contains private code hashes.
create policy "Aurexa admins manage schools" on public.schools
for all to authenticated
using (public.is_aurexa_admin())
with check (public.is_aurexa_admin());

create policy "Listed partner school names are discoverable" on public.school_directory
for select to anon, authenticated
using (is_listed = true);

create policy "Users read own profile" on public.profiles
for select to authenticated
using (user_id = auth.uid());

create policy "Users update own profile" on public.profiles
for update to authenticated
using (user_id = auth.uid())
with check (user_id = auth.uid());

create policy "Aurexa admins manage profiles" on public.profiles
for all to authenticated
using (public.is_aurexa_admin())
with check (public.is_aurexa_admin());

create policy "Users read own memberships" on public.school_memberships
for select to authenticated
using (user_id = auth.uid());

create policy "School admins read their school memberships" on public.school_memberships
for select to authenticated
using (public.has_active_school_role(school_id, array['school_admin']));

create policy "Teachers read assigned class memberships" on public.school_memberships
for select to authenticated
using (public.has_active_school_class(school_id, class_level));

create policy "Aurexa admins manage memberships" on public.school_memberships
for all to authenticated
using (public.is_aurexa_admin())
with check (public.is_aurexa_admin());

create policy "School admins review student requests" on public.student_registration_requests
for select to authenticated
using (public.has_active_school_role(school_id, array['school_admin']));

create policy "Aurexa admins review all student requests" on public.student_registration_requests
for all to authenticated
using (public.is_aurexa_admin())
with check (public.is_aurexa_admin());

create policy "Members read published class resources" on public.learning_resources
for select to authenticated
using (
  publication_status = 'published'
  and (
    public.is_aurexa_admin()
    or (
      school_id is not null
      and public.has_active_school_role(school_id)
      and (
        class_level is null
        or exists (
          select 1 from public.school_memberships m
          where m.user_id = auth.uid()
            and m.school_id = learning_resources.school_id
            and m.membership_status = 'active'
            and (m.role = 'school_admin' or learning_resources.class_level is null or m.class_level = learning_resources.class_level)
        )
      )
    )
    or (
      school_id is null
      and exists (
        select 1 from public.school_memberships m
        join public.schools s on s.id = m.school_id
        where m.user_id = auth.uid()
          and m.membership_status = 'active'
          and s.status = 'active'
          and (m.role = 'school_admin' or learning_resources.class_level is null or m.class_level = learning_resources.class_level)
      )
    )
  )
);

create policy "Aurexa admins manage resources" on public.learning_resources
for all to authenticated
using (public.is_aurexa_admin())
with check (public.is_aurexa_admin());

grant select on public.school_directory to anon, authenticated;
grant select, update on public.profiles to authenticated;
grant select on public.school_memberships to authenticated;
grant select on public.student_registration_requests to authenticated;
grant select on public.learning_resources to authenticated;

-- IMPORTANT:
-- Do not grant anon/authenticated direct INSERT on registration requests or memberships.
-- A trusted Edge Function must validate the school code, create a pending request,
-- and later provision a student's auth account after school approval.
-- Never store student PINs/passwords in these tables or in browser local storage.

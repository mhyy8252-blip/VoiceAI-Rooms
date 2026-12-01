-- VoiceAI Rooms — مخطط Supabase متوافق مع جداول UUID الموجودة بالمشروع.
-- آمن لإعادة التشغيل: CREATE IF NOT EXISTS و ADD COLUMN IF NOT EXISTS.
-- استخدم Publishable/anon key في الواجهة فقط، ولا تضع Service Role Key في index.html.

create extension if not exists pgcrypto;

-- الملفات الشخصية
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  name text not null default 'عضو',
  avatar int not null default 0 check (avatar between 0 and 23),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.profiles add column if not exists email text;
alter table public.profiles add column if not exists name text not null default 'عضو';
alter table public.profiles add column if not exists avatar int not null default 0;
alter table public.profiles enable row level security;
drop policy if exists profiles_select_own on public.profiles;
drop policy if exists profiles_insert_own on public.profiles;
drop policy if exists profiles_update_own on public.profiles;
create policy profiles_select_own on public.profiles for select to authenticated using (auth.uid() = id);
create policy profiles_insert_own on public.profiles for insert to authenticated with check (auth.uid() = id);
create policy profiles_update_own on public.profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- الغرف: id من نوع UUID كما في قاعدة بيانات المشروع الحالية.
create table if not exists public.rooms (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 60),
  description text not null default '',
  category text not null default 'chat' check (category in ('chat','games','music','study')),
  owner_id uuid references auth.users(id) on delete set null,
  owner_name text,
  cover text not null default '🎙️',
  bg text not null default '',
  is_private boolean not null default false,
  code text,
  created_at timestamptz not null default now()
);
alter table public.rooms add column if not exists description text not null default '';
alter table public.rooms add column if not exists category text not null default 'chat';
alter table public.rooms add column if not exists owner_id uuid references auth.users(id) on delete set null;
alter table public.rooms add column if not exists owner_name text;
alter table public.rooms add column if not exists cover text not null default '🎙️';
alter table public.rooms add column if not exists bg text not null default '';
alter table public.rooms add column if not exists is_private boolean not null default false;
alter table public.rooms add column if not exists code text;
alter table public.rooms add column if not exists created_at timestamptz not null default now();
create index if not exists rooms_created_at_idx on public.rooms(created_at desc);
alter table public.rooms enable row level security;

-- أدوار الإدارة
create table if not exists public.app_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  created_at timestamptz not null default now()
);
alter table public.app_admins enable row level security;
drop policy if exists admins_read_self on public.app_admins;
create policy admins_read_self on public.app_admins for select to authenticated using (auth.uid() = user_id);
create or replace function public.is_app_admin()
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.app_admins a where a.user_id = auth.uid()); $$;
revoke all on function public.is_app_admin() from public;
grant execute on function public.is_app_admin() to authenticated;

drop policy if exists rooms_read_authenticated on public.rooms;
drop policy if exists rooms_insert_owner on public.rooms;
drop policy if exists rooms_update_owner on public.rooms;
drop policy if exists rooms_delete_owner on public.rooms;
create policy rooms_read_authenticated on public.rooms for select to authenticated using (true);
create policy rooms_insert_owner on public.rooms for insert to authenticated with check (auth.uid() = owner_id or public.is_app_admin());
create policy rooms_update_owner on public.rooms for update to authenticated using (auth.uid() = owner_id or public.is_app_admin()) with check (auth.uid() = owner_id or public.is_app_admin());
create policy rooms_delete_owner on public.rooms for delete to authenticated using (auth.uid() = owner_id or public.is_app_admin());

-- رسائل الغرف: room_id و id من نوع UUID لتطابق المخطط الحالي.
create table if not exists public.room_messages (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  user_name text not null default 'عضو',
  avatar int not null default 0 check (avatar between 0 and 23),
  body text not null check (char_length(body) between 1 and 1000),
  created_at timestamptz not null default now()
);
alter table public.room_messages add column if not exists room_id uuid references public.rooms(id) on delete cascade;
alter table public.room_messages add column if not exists user_id uuid references auth.users(id) on delete cascade;
alter table public.room_messages add column if not exists user_name text not null default 'عضو';
alter table public.room_messages add column if not exists avatar int not null default 0;
alter table public.room_messages add column if not exists body text not null default '';
alter table public.room_messages add column if not exists created_at timestamptz not null default now();
create index if not exists room_messages_room_created_idx on public.room_messages(room_id, created_at desc);
alter table public.room_messages enable row level security;
drop policy if exists messages_read_authenticated on public.room_messages;
drop policy if exists messages_insert_self on public.room_messages;
drop policy if exists messages_delete_self on public.room_messages;
create policy messages_read_authenticated on public.room_messages for select to authenticated using (true);
create policy messages_insert_self on public.room_messages for insert to authenticated with check (auth.uid() = user_id);
create policy messages_delete_self on public.room_messages for delete to authenticated using (auth.uid() = user_id or public.is_app_admin());

-- أحداث الغرف (هدايا/تفاعلات رمزية وليست مشتريات أو أرصدة مالية).
create table if not exists public.room_events (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  user_name text not null,
  event_type text not null check (event_type in ('gift','reaction','game','challenge')),
  message text not null check (char_length(message) between 1 and 240),
  created_at timestamptz not null default now()
);
alter table public.room_events enable row level security;
drop policy if exists events_read_authenticated on public.room_events;
drop policy if exists events_insert_self on public.room_events;
create policy events_read_authenticated on public.room_events for select to authenticated using (true);
create policy events_insert_self on public.room_events for insert to authenticated with check (auth.uid() = user_id);

-- تعيين المدير المحدد في نسخة المشروع تلقائياً عند إنشاء الحساب أو تحديث بريده.
create or replace function public.assign_primary_admin()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  if lower(coalesce(new.email, '')) = 'nrmbhluufa@voewo.com' then
    insert into public.app_admins (user_id, email)
    values (new.id, lower(new.email))
    on conflict (user_id) do update set email = excluded.email;
  end if;
  return new;
end;
$$;
drop trigger if exists on_auth_user_assign_primary_admin on auth.users;
create trigger on_auth_user_assign_primary_admin
after insert or update of email on auth.users
for each row execute procedure public.assign_primary_admin();
insert into public.app_admins (user_id, email)
select id, lower(email) from auth.users
where lower(email) = 'nrmbhluufa@voewo.com'
on conflict (user_id) do update set email = excluded.email;

-- Supabase Realtime Presence/Broadcast مستخدم للغرف؛ لا يلزم إدراج الجداول في postgres_changes لهذا المسار.

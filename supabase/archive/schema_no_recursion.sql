-- NO RECURSION SCHEMA - Completely eliminates recursive RLS policies
-- Run this in Supabase SQL editor

-- First, completely disable RLS temporarily to clean up
ALTER TABLE public.profiles DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.groups DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.group_members DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.read_receipts DISABLE ROW LEVEL SECURITY;

-- Drop ALL existing policies
DROP POLICY IF EXISTS "Profiles are viewable by authenticated users" ON public.profiles;
DROP POLICY IF EXISTS "Users can insert their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Groups can be created by authenticated users" ON public.groups;
DROP POLICY IF EXISTS "Groups are viewable by members" ON public.groups;
DROP POLICY IF EXISTS "Group creators can update their groups" ON public.groups;
DROP POLICY IF EXISTS "Group members are viewable by members" ON public.group_members;
DROP POLICY IF EXISTS "Anyone can add group members" ON public.group_members;
DROP POLICY IF EXISTS "Messages are viewable by group members" ON public.messages;
DROP POLICY IF EXISTS "Group members can send messages" ON public.messages;
DROP POLICY IF EXISTS "Message authors can edit their messages" ON public.messages;
DROP POLICY IF EXISTS "Message authors can delete their messages" ON public.messages;
DROP POLICY IF EXISTS "Read receipts are viewable by group members" ON public.read_receipts;
DROP POLICY IF EXISTS "Users can manage their own read receipts" ON public.read_receipts;
DROP POLICY IF EXISTS "Users can update their own read receipts" ON public.read_receipts;

-- Drop all functions and triggers
DROP FUNCTION IF EXISTS public.is_group_member(uuid);
DROP FUNCTION IF EXISTS public.add_member_by_email(uuid, text, text);
DROP FUNCTION IF EXISTS public.set_group_creator();
DROP TRIGGER IF EXISTS set_group_creator_before ON public.groups;

-- Create tables if they don't exist
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  avatar_url text,
  created_at timestamptz not null default now()
);

create table if not exists public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.group_members (
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member',
  added_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

create table if not exists public.messages (
  id bigint generated always as identity primary key,
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  content text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.read_receipts (
  message_id bigint not null references public.messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key (message_id, user_id)
);

-- Grant basic permissions
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.profiles to authenticated;
grant select, insert, update, delete on public.groups to authenticated;
grant select, insert, update, delete on public.group_members to authenticated;
grant select, insert, update, delete on public.messages to authenticated;
grant select, insert, update, delete on public.read_receipts to authenticated;

-- SIMPLE, NON-RECURSIVE RLS POLICIES

-- Enable RLS
alter table public.profiles enable row level security;
alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.messages enable row level security;
alter table public.read_receipts enable row level security;

-- Profiles: simple policies
create policy "Profiles are viewable by authenticated users"
  on public.profiles for select
  to authenticated
  using (true);

create policy "Users can insert their own profile"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

create policy "Users can update their own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id);

-- Groups: very simple policies
create policy "Groups can be created by authenticated users"
  on public.groups for insert
  to authenticated
  with check (true);

create policy "Groups are viewable by authenticated users"
  on public.groups for select
  to authenticated
  using (true);

create policy "Group creators can update their groups"
  on public.groups for update
  to authenticated
  using (created_by = auth.uid());

-- Group members: very simple policies
create policy "Group members are viewable by authenticated users"
  on public.group_members for select
  to authenticated
  using (true);

create policy "Anyone can add group members"
  on public.group_members for insert
  to authenticated
  with check (true);

-- Messages: simple policies
create policy "Messages are viewable by authenticated users"
  on public.messages for select
  to authenticated
  using (true);

create policy "Authenticated users can send messages"
  on public.messages for insert
  to authenticated
  with check (user_id = auth.uid());

create policy "Message authors can edit their messages"
  on public.messages for update
  to authenticated
  using (user_id = auth.uid());

create policy "Message authors can delete their messages"
  on public.messages for delete
  to authenticated
  using (user_id = auth.uid());

-- Read receipts: simple policies
create policy "Read receipts are viewable by authenticated users"
  on public.read_receipts for select
  to authenticated
  using (true);

create policy "Users can manage their own read receipts"
  on public.read_receipts for insert
  to authenticated
  with check (user_id = auth.uid());

create policy "Users can update their own read receipts"
  on public.read_receipts for update
  to authenticated
  using (user_id = auth.uid());

-- Create helpful indexes
create index if not exists idx_messages_group_created_at on public.messages(group_id, created_at);
create index if not exists idx_receipts_user on public.read_receipts(user_id, message_id);
create index if not exists idx_group_members_user on public.group_members(user_id);
create index if not exists idx_group_members_group on public.group_members(group_id);

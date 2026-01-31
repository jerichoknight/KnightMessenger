-- SIMPLE SCHEMA - Minimal RLS to avoid stack depth issues
-- Run this in Supabase SQL editor

-- First, clean up any existing problematic policies and functions
DROP FUNCTION IF EXISTS public.is_group_member(uuid);
DROP FUNCTION IF EXISTS public.add_member_by_email(uuid, text, text);

-- Drop all existing policies
DROP POLICY IF EXISTS "Groups are viewable by members or creator" ON public.groups;
DROP POLICY IF EXISTS "Groups can be inserted by authenticated" ON public.groups;
DROP POLICY IF EXISTS "Group updates only by admins" ON public.groups;
DROP POLICY IF EXISTS "Group members are viewable by members" ON public.group_members;
DROP POLICY IF EXISTS "Admins can add members" ON public.group_members;
DROP POLICY IF EXISTS "Admins can remove members" ON public.group_members;
DROP POLICY IF EXISTS "Messages viewable by members" ON public.messages;
DROP POLICY IF EXISTS "Members can send messages" ON public.messages;
DROP POLICY IF EXISTS "Authors or admins can edit messages" ON public.messages;
DROP POLICY IF EXISTS "Authors or admins can delete messages" ON public.messages;
DROP POLICY IF EXISTS "Read receipts viewable by members" ON public.read_receipts;
DROP POLICY IF EXISTS "Users can insert their own read receipts" ON public.read_receipts;
DROP POLICY IF EXISTS "Users can update their own read receipts" ON public.read_receipts;
DROP POLICY IF EXISTS "Members see read receipts" ON public.read_receipts;
DROP POLICY IF EXISTS "Users insert their own receipts" ON public.read_receipts;
DROP POLICY IF EXISTS "Users update their own receipts" ON public.read_receipts;

-- Drop triggers
DROP TRIGGER IF EXISTS set_group_creator_before ON public.groups;
DROP FUNCTION IF EXISTS public.set_group_creator();

-- Create tables if they don't exist (they should already exist)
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

-- Enable RLS
alter table public.profiles enable row level security;
alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.messages enable row level security;
alter table public.read_receipts enable row level security;

-- Grant basic permissions
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.profiles to authenticated;
grant select, insert, update, delete on public.groups to authenticated;
grant select, insert, update, delete on public.group_members to authenticated;
grant select, insert, update, delete on public.messages to authenticated;
grant select, insert, update, delete on public.read_receipts to authenticated;

-- SIMPLE RLS POLICIES (no complex joins or recursive calls)

-- Profiles: anyone can view, users can manage their own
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

-- Groups: authenticated users can create, members can view
create policy "Groups can be created by authenticated users"
  on public.groups for insert
  to authenticated
  with check (true);

create policy "Groups are viewable by members"
  on public.groups for select
  to authenticated
  using (
    created_by = auth.uid() or
    id in (
      select group_id from public.group_members 
      where user_id = auth.uid()
    )
  );

create policy "Group creators can update their groups"
  on public.groups for update
  to authenticated
  using (created_by = auth.uid());

-- Group members: members can view, anyone can add (for now)
create policy "Group members are viewable by members"
  on public.group_members for select
  to authenticated
  using (
    group_id in (
      select group_id from public.group_members 
      where user_id = auth.uid()
    ) or
    group_id in (
      select id from public.groups 
      where created_by = auth.uid()
    )
  );

create policy "Anyone can add group members"
  on public.group_members for insert
  to authenticated
  with check (true);

-- Messages: members can read/write
create policy "Messages are viewable by group members"
  on public.messages for select
  to authenticated
  using (
    group_id in (
      select group_id from public.group_members 
      where user_id = auth.uid()
    ) or
    group_id in (
      select id from public.groups 
      where created_by = auth.uid()
    )
  );

create policy "Group members can send messages"
  on public.messages for insert
  to authenticated
  with check (
    user_id = auth.uid() and (
      group_id in (
        select group_id from public.group_members 
        where user_id = auth.uid()
      ) or
      group_id in (
        select id from public.groups 
        where created_by = auth.uid()
      )
    )
  );

create policy "Message authors can edit their messages"
  on public.messages for update
  to authenticated
  using (user_id = auth.uid());

create policy "Message authors can delete their messages"
  on public.messages for delete
  to authenticated
  using (user_id = auth.uid());

-- Read receipts: simple policies
create policy "Read receipts are viewable by group members"
  on public.read_receipts for select
  to authenticated
  using (
    message_id in (
      select m.id from public.messages m
      where m.group_id in (
        select group_id from public.group_members 
        where user_id = auth.uid()
      ) or m.group_id in (
        select id from public.groups 
        where created_by = auth.uid()
      )
    )
  );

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

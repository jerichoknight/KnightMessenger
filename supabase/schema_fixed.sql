-- Sipher Connect schema: users, groups, memberships, messages
-- Run this in Supabase SQL editor. Enables RLS with safe defaults.
-- FIXED VERSION - Simplified RLS policies to avoid stack depth issues

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  avatar_url text,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

-- Ensure roles have base privileges (RLS still enforced)
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.profiles to authenticated;

drop policy if exists "Profiles are viewable by authenticated users" on public.profiles;
create policy "Profiles are viewable by authenticated users"
  on public.profiles for select
  to authenticated
  using (true);

drop policy if exists "Users can insert their own profile" on public.profiles;
create policy "Users can insert their own profile"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id);

-- Groups (aka channels)
create table if not exists public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.groups enable row level security;
grant select, insert, update, delete on public.groups to authenticated;

-- Memberships
create table if not exists public.group_members (
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member', -- 'member' | 'admin'
  added_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

alter table public.group_members enable row level security;
grant select, insert, update, delete on public.group_members to authenticated;

-- Messages
create table if not exists public.messages (
  id bigint generated always as identity primary key,
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  content text not null,
  created_at timestamptz not null default now()
);

alter table public.messages enable row level security;
grant select, insert, update, delete on public.messages to authenticated;

-- SIMPLIFIED RLS Policies (no recursive functions)
-- Groups: members can view, authenticated users can create
drop policy if exists "Groups are viewable by members or creator" on public.groups;
create policy "Groups are viewable by members or creator"
  on public.groups for select
  to authenticated
  using (
    exists (
      select 1 from public.group_members gm 
      where gm.group_id = groups.id and gm.user_id = auth.uid()
    ) or created_by = auth.uid()
  );

drop policy if exists "Groups can be inserted by authenticated" on public.groups;
create policy "Groups can be inserted by authenticated"
  on public.groups for insert
  to authenticated
  with check (true);

-- Force created_by to current user
create or replace function public.set_group_creator()
returns trigger language plpgsql as $$
begin
  if new.created_by is null or new.created_by <> auth.uid() then
    new.created_by := auth.uid();
  end if;
  return new;
end; $$;

drop trigger if exists set_group_creator_before on public.groups;
create trigger set_group_creator_before
before insert on public.groups
for each row execute function public.set_group_creator();

drop policy if exists "Group updates only by admins" on public.groups;
create policy "Group updates only by admins"
  on public.groups for update
  to authenticated
  using (
    exists (
      select 1 from public.group_members gm
      where gm.group_id = groups.id and gm.user_id = auth.uid() and gm.role = 'admin'
    )
  );

-- Group members: members can view, admins can add/remove
drop policy if exists "Group members are viewable by members" on public.group_members;
create policy "Group members are viewable by members"
  on public.group_members for select
  to authenticated
  using (
    exists (
      select 1 from public.group_members gm
      where gm.group_id = group_members.group_id and gm.user_id = auth.uid()
    )
  );

drop policy if exists "Admins can add members" on public.group_members;
create policy "Admins can add members"
  on public.group_members for insert
  to authenticated
  with check (
    exists (
      select 1 from public.group_members gm
      where gm.group_id = group_members.group_id and gm.user_id = auth.uid() and gm.role = 'admin'
    )
  );

drop policy if exists "Admins can remove members" on public.group_members;
create policy "Admins can remove members"
  on public.group_members for delete
  to authenticated
  using (
    exists (
      select 1 from public.group_members gm
      where gm.group_id = group_members.group_id and gm.user_id = auth.uid() and gm.role = 'admin'
    )
  );

-- SIMPLIFIED Messages policies (no recursive functions)
drop policy if exists "Messages viewable by members" on public.messages;
create policy "Messages viewable by members"
  on public.messages for select
  to authenticated
  using (
    exists (
      select 1 from public.group_members gm
      where gm.group_id = messages.group_id and gm.user_id = auth.uid()
    )
  );

drop policy if exists "Members can send messages" on public.messages;
create policy "Members can send messages"
  on public.messages for insert
  to authenticated
  with check (
    exists (
      select 1 from public.group_members gm
      where gm.group_id = messages.group_id and gm.user_id = auth.uid()
    ) and user_id = auth.uid()
  );

-- Allow authors or group admins to edit or delete their messages
drop policy if exists "Authors or admins can edit messages" on public.messages;
create policy "Authors or admins can edit messages"
  on public.messages for update
  to authenticated
  using (
    user_id = auth.uid() or exists (
      select 1 from public.group_members gm
      where gm.group_id = messages.group_id and gm.user_id = auth.uid() and gm.role = 'admin'
    )
  );

drop policy if exists "Authors or admins can delete messages" on public.messages;
create policy "Authors or admins can delete messages"
  on public.messages for delete
  to authenticated
  using (
    user_id = auth.uid() or exists (
      select 1 from public.group_members gm
      where gm.group_id = messages.group_id and gm.user_id = auth.uid() and gm.role = 'admin'
    )
  );

-- Read receipts
create table if not exists public.read_receipts (
  message_id bigint not null references public.messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key (message_id, user_id)
);

alter table public.read_receipts enable row level security;
grant select, insert, update, delete on public.read_receipts to authenticated;

drop policy if exists "Read receipts viewable by members" on public.read_receipts;
create policy "Read receipts viewable by members"
  on public.read_receipts for select
  to authenticated
  using (
    exists (
      select 1 from public.group_members gm
      join public.messages m on m.id = read_receipts.message_id
      where gm.group_id = m.group_id and gm.user_id = auth.uid()
    )
  );

drop policy if exists "Users can insert their own read receipts" on public.read_receipts;
create policy "Users can insert their own read receipts"
  on public.read_receipts for insert
  to authenticated
  with check (user_id = auth.uid());

drop policy if exists "Users can update their own read receipts" on public.read_receipts;
create policy "Users can update their own read receipts"
  on public.read_receipts for update
  to authenticated
  using (user_id = auth.uid());

-- Helpful indexes for performance
create index if not exists idx_messages_group_created_at on public.messages(group_id, created_at);
create index if not exists idx_receipts_user on public.read_receipts(user_id, message_id);
create index if not exists idx_group_members_user on public.group_members(user_id);
create index if not exists idx_group_members_group on public.group_members(group_id);

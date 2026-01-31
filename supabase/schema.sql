-- Sipher Connect schema: users, groups, memberships, messages
-- Run this in Supabase SQL editor. Enables RLS with safe defaults.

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

-- Utility function: is member of group
create or replace function public.is_group_member(target_group uuid)
returns boolean language sql stable as $$
  select exists(
    select 1 from public.group_members m
    where m.group_id = target_group and m.user_id = auth.uid()
  );
$$;

-- RLS Policies
-- groups: creator is admin; members can view
drop policy if exists "Groups are viewable by members or creator" on public.groups;
create policy "Groups are viewable by members or creator"
  on public.groups for select
  to authenticated
  using (public.is_group_member(id) or created_by = auth.uid());

drop policy if exists "Groups can be inserted by authenticated" on public.groups;
create policy "Groups can be inserted by authenticated"
  on public.groups for insert
  to authenticated
  with check (true);

-- Force created_by to current user to satisfy ownership invariant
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
  using (exists (
    select 1 from public.group_members gm
    where gm.group_id = id and gm.user_id = auth.uid() and gm.role = 'admin'
  ));

drop policy if exists "Group deletes only by admins" on public.groups;
create policy "Group deletes only by admins"
  on public.groups for delete
  to authenticated
  using (exists (
    select 1 from public.group_members gm
    where gm.group_id = id and gm.user_id = auth.uid() and gm.role = 'admin'
  ));

-- group_members: only admins of the group can add/remove; members can view
drop policy if exists "Memberships viewable by user" on public.group_members;
create policy "Memberships viewable by user"
  on public.group_members for select
  to authenticated
  using (user_id = auth.uid());

drop policy if exists "Admins can add members" on public.group_members;
create policy "Admins can add members"
  on public.group_members for insert
  to authenticated
  with check (
    exists (
      select 1 from public.group_members gm
      where gm.group_id = group_id and gm.user_id = auth.uid() and gm.role = 'admin'
    ) or
    -- Allow group creator to add members immediately after group creation
    exists (
      select 1 from public.groups g
      where g.id = group_id and g.created_by = auth.uid()
    )
  );

-- Allow the creator of a group to be inserted as admin by the creation trigger
drop policy if exists "Creator becomes admin on group create" on public.group_members;
create policy "Creator becomes admin on group create"
  on public.group_members for insert
  to authenticated
  with check ((
    select g.created_by from public.groups g where g.id = group_id
  ) = auth.uid());

drop policy if exists "Admins can remove members" on public.group_members;
create policy "Admins can remove members"
  on public.group_members for delete
  to authenticated
  using (exists (
    select 1 from public.group_members gm
    where gm.group_id = group_id and gm.user_id = auth.uid() and gm.role = 'admin'
  ));

-- messages: members can read/write within their groups
drop policy if exists "Messages viewable by members" on public.messages;
create policy "Messages viewable by members"
  on public.messages for select
  to authenticated
  using (public.is_group_member(group_id));

drop policy if exists "Members can send messages" on public.messages;
create policy "Members can send messages"
  on public.messages for insert
  to authenticated
  with check (public.is_group_member(group_id) and user_id = auth.uid());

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

drop policy if exists "Members see read receipts" on public.read_receipts;
create policy "Members see read receipts"
  on public.read_receipts for select
  to authenticated
  using (exists (
    select 1 from public.messages ms
    join public.group_members gm on gm.group_id = ms.group_id and gm.user_id = auth.uid()
    where ms.id = read_receipts.message_id
  ));

drop policy if exists "Users insert their own receipts" on public.read_receipts;
create policy "Users insert their own receipts"
  on public.read_receipts for insert
  to authenticated
  with check (
    user_id = auth.uid() and
    exists (
      select 1 from public.messages ms
      join public.group_members gm on gm.group_id = ms.group_id and gm.user_id = auth.uid()
      where ms.id = read_receipts.message_id
    )
  );

drop policy if exists "Users update their own receipts" on public.read_receipts;
create policy "Users update their own receipts"
  on public.read_receipts for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Helpful indexes
create index if not exists idx_messages_group_created_at on public.messages(group_id, created_at);
create index if not exists idx_receipts_user on public.read_receipts(user_id, message_id);

-- Secure function to add a member to a group by their email address
-- Only a group admin may call this. Uses SECURITY DEFINER to look up auth.users by email.
create or replace function public.add_member_by_email(target_group uuid, member_email text, desired_role text default 'member')
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  caller_is_admin boolean;
  target_user_id uuid;
begin
  -- Ensure caller is admin of the group
  select exists (
    select 1 from public.group_members gm
    where gm.group_id = target_group and gm.user_id = auth.uid() and gm.role = 'admin'
  ) into caller_is_admin;

  if not caller_is_admin then
    raise exception 'Only admins can add members';
  end if;

  -- Resolve email to auth.users.id
  select id into target_user_id from auth.users where lower(email) = lower(member_email) limit 1;
  if target_user_id is null then
    raise exception 'No user found with that email';
  end if;

  -- Upsert membership
  insert into public.group_members(group_id, user_id, role)
  values (target_group, target_user_id, coalesce(nullif(desired_role, ''), 'member'))
  on conflict (group_id, user_id) do update set role = excluded.role;
end;
$$;

-- Seed membership for creator on new group
create or replace function public.handle_new_group()
returns trigger language plpgsql as $$
begin
  insert into public.group_members(group_id, user_id, role)
  values (new.id, new.created_by, 'admin');
  return new;
end;
$$;

drop trigger if exists on_group_created on public.groups;
create trigger on_group_created
after insert on public.groups
for each row execute function public.handle_new_group();


-- Friend requests and friendships
create table if not exists public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references auth.users(id) on delete cascade,
  receiver_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending', -- 'pending' | 'approved' | 'declined' | 'cancelled'
  created_at timestamptz not null default now(),
  unique(sender_id, receiver_id)
);

alter table public.friend_requests enable row level security;
grant select, insert, update, delete on public.friend_requests to authenticated;

drop policy if exists "Request visible to participants" on public.friend_requests;
create policy "Request visible to participants"
  on public.friend_requests for select
  to authenticated
  using (sender_id = auth.uid() or receiver_id = auth.uid());

drop policy if exists "Sender can create request" on public.friend_requests;
create policy "Sender can create request"
  on public.friend_requests for insert
  to authenticated
  with check (sender_id = auth.uid());

drop policy if exists "Participants update request" on public.friend_requests;
create policy "Participants update request"
  on public.friend_requests for update
  to authenticated
  using (sender_id = auth.uid() or receiver_id = auth.uid());

-- Friendship edges (symmetric entries)
create table if not exists public.friend_edges (
  user_id uuid not null references auth.users(id) on delete cascade,
  friend_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id, friend_id)
);

alter table public.friend_edges enable row level security;
grant select, insert, update, delete on public.friend_edges to authenticated;

drop policy if exists "Users can see their friends" on public.friend_edges;
create policy "Users can see their friends"
  on public.friend_edges for select
  to authenticated
  using (user_id = auth.uid());

-- RPC to send a friend request by receiver email
create or replace function public.send_friend_request(receiver_email text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  target_id uuid;
  existing boolean;
  req_id uuid;
begin
  select id into target_id from auth.users where lower(email) = lower(receiver_email) limit 1;
  if target_id is null then
    raise exception 'No user with that email';
  end if;
  if target_id = auth.uid() then
    raise exception 'Cannot friend yourself';
  end if;
  -- Already friends?
  select exists(
    select 1 from public.friend_edges fe
    where fe.user_id = auth.uid() and fe.friend_id = target_id
  ) into existing;
  if existing then
    raise exception 'Already friends';
  end if;
  -- Existing pending in either direction
  select exists(
    select 1 from public.friend_requests r
    where ((r.sender_id = auth.uid() and r.receiver_id = target_id)
        or (r.sender_id = target_id and r.receiver_id = auth.uid()))
      and r.status = 'pending'
  ) into existing;
  if existing then
    raise exception 'There is already a pending request';
  end if;
  insert into public.friend_requests(sender_id, receiver_id)
  values (auth.uid(), target_id)
  returning id into req_id;
  return req_id;
end;
$$;

-- RPC to respond to a friend request
create or replace function public.respond_friend_request(request_id uuid, approve boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  s uuid; r uuid; st text;
begin
  select sender_id, receiver_id, status into s, r, st from public.friend_requests where id = request_id;
  if st is null then
    raise exception 'Request not found';
  end if;
  if r <> auth.uid() then
    raise exception 'Only receiver can respond';
  end if;
  if st <> 'pending' then
    return;
  end if;
  if approve then
    -- create symmetric friendship
    insert into public.friend_edges(user_id, friend_id) values (s, r) on conflict do nothing;
    insert into public.friend_edges(user_id, friend_id) values (r, s) on conflict do nothing;
    update public.friend_requests set status = 'approved' where id = request_id;
  else
    update public.friend_requests set status = 'declined' where id = request_id;
  end if;
end;
$$;

-- Helper RPCs to list current user's friends and incoming requests
create or replace function public.list_friends()
returns table(friend_id uuid, full_name text, email text)
language sql
security definer
set search_path = public
as $$
  select fe.friend_id,
         p.full_name,
         coalesce(u.email, '') as email
  from public.friend_edges fe
  left join public.profiles p on p.id = fe.friend_id
  left join auth.users u on u.id = fe.friend_id
  where fe.user_id = auth.uid()
  order by p.full_name nulls last, email;
$$;

create or replace function public.list_incoming_requests()
returns table(request_id uuid, sender_id uuid, full_name text, email text)
language sql
security definer
set search_path = public
as $$
  select r.id as request_id,
         r.sender_id,
         p.full_name,
         coalesce(u.email, '') as email
  from public.friend_requests r
  left join public.profiles p on p.id = r.sender_id
  left join auth.users u on u.id = r.sender_id
  where r.receiver_id = auth.uid() and r.status = 'pending'
  order by r.created_at desc;
$$;

-- Search users by name or email
create or replace function public.search_users(query text)
returns table(user_id uuid, full_name text, email text)
language sql
security definer
set search_path = public
as $$
  select p.id as user_id,
         p.full_name,
         coalesce(u.email, '') as email
  from public.profiles p
  left join auth.users u on u.id = p.id
  where lower(p.full_name) ilike '%' || lower(query) || '%'
     or lower(u.email) ilike '%' || lower(query) || '%'
  limit 10;
$$;

-- Create profile when user signs up
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)))
  on conflict (id) do update set
    full_name = coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1));
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();


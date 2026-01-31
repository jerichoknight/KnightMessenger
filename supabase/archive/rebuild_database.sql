-- REBUILD DATABASE - Clean, optimized schema for Sipher Connect
-- Run this in Supabase SQL Editor to completely rebuild the database

-- ==============================================
-- STEP 1: COMPLETE CLEANUP
-- ==============================================

-- Disable RLS on all tables
ALTER TABLE IF EXISTS public.profiles DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS public.groups DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS public.group_members DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS public.messages DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS public.read_receipts DISABLE ROW LEVEL SECURITY;

-- Drop ALL existing policies
DO $$ 
DECLARE
    r RECORD;
BEGIN
    -- Drop all policies on all tables
    FOR r IN (SELECT schemaname, tablename, policyname FROM pg_policies WHERE schemaname = 'public') LOOP
        EXECUTE 'DROP POLICY IF EXISTS "' || r.policyname || '" ON ' || r.schemaname || '.' || r.tablename || ' CASCADE';
    END LOOP;
END $$;

-- Drop ALL existing functions
DROP FUNCTION IF EXISTS public.is_group_member(uuid) CASCADE;
DROP FUNCTION IF EXISTS public.add_member_by_email(uuid, text, text) CASCADE;
DROP FUNCTION IF EXISTS public.set_group_creator() CASCADE;
DROP FUNCTION IF EXISTS public.list_friends() CASCADE;
DROP FUNCTION IF EXISTS public.list_incoming_requests() CASCADE;
DROP FUNCTION IF EXISTS public.search_users(text) CASCADE;
DROP FUNCTION IF EXISTS public.respond_friend_request(text, boolean) CASCADE;

-- Drop ALL existing triggers
DROP TRIGGER IF EXISTS set_group_creator_before ON public.groups CASCADE;

-- ==============================================
-- STEP 2: RECREATE TABLES (Clean)
-- ==============================================

-- Drop and recreate tables to ensure clean state
DROP TABLE IF EXISTS public.read_receipts CASCADE;
DROP TABLE IF EXISTS public.messages CASCADE;
DROP TABLE IF EXISTS public.group_members CASCADE;
DROP TABLE IF EXISTS public.groups CASCADE;
DROP TABLE IF EXISTS public.profiles CASCADE;

-- Create profiles table
CREATE TABLE public.profiles (
    id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name text,
    avatar_url text,
    created_at timestamptz NOT NULL DEFAULT now()
);

-- Create groups table
CREATE TABLE public.groups (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    description text,
    created_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at timestamptz NOT NULL DEFAULT now()
);

-- Create group_members table
CREATE TABLE public.group_members (
    group_id uuid NOT NULL REFERENCES public.groups(id) ON DELETE CASCADE,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    role text NOT NULL DEFAULT 'member',
    added_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (group_id, user_id)
);

-- Create messages table
CREATE TABLE public.messages (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    group_id uuid NOT NULL REFERENCES public.groups(id) ON DELETE CASCADE,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    content text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

-- Create read_receipts table
CREATE TABLE public.read_receipts (
    message_id bigint NOT NULL REFERENCES public.messages(id) ON DELETE CASCADE,
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    read_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (message_id, user_id)
);

-- Create friend_requests table
CREATE TABLE public.friend_requests (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    sender_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    receiver_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    status text NOT NULL DEFAULT 'pending',
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(sender_id, receiver_id)
);

-- Create friend_edges table
CREATE TABLE public.friend_edges (
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    friend_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY(user_id, friend_id)
);

-- ==============================================
-- STEP 3: GRANT PERMISSIONS
-- ==============================================

-- Grant basic permissions
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.groups TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.group_members TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.messages TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.read_receipts TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.friend_requests TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.friend_edges TO authenticated;

-- ==============================================
-- STEP 4: ENABLE RLS
-- ==============================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.group_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.read_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.friend_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.friend_edges ENABLE ROW LEVEL SECURITY;

-- ==============================================
-- STEP 5: CREATE SIMPLE, NON-RECURSIVE POLICIES
-- ==============================================

-- Profiles policies
CREATE POLICY "profiles_select_all" ON public.profiles FOR SELECT TO authenticated USING (true);
CREATE POLICY "profiles_insert_own" ON public.profiles FOR INSERT TO authenticated WITH CHECK (auth.uid() = id);
CREATE POLICY "profiles_update_own" ON public.profiles FOR UPDATE TO authenticated USING (auth.uid() = id);

-- Groups policies
CREATE POLICY "groups_select_all" ON public.groups FOR SELECT TO authenticated USING (true);
CREATE POLICY "groups_insert_authenticated" ON public.groups FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "groups_update_creator" ON public.groups FOR UPDATE TO authenticated USING (created_by = auth.uid());

-- Group members policies
CREATE POLICY "group_members_select_all" ON public.group_members FOR SELECT TO authenticated USING (true);
CREATE POLICY "group_members_insert_authenticated" ON public.group_members FOR INSERT TO authenticated WITH CHECK (true);

-- Messages policies
CREATE POLICY "messages_select_all" ON public.messages FOR SELECT TO authenticated USING (true);
CREATE POLICY "messages_insert_authenticated" ON public.messages FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "messages_update_author" ON public.messages FOR UPDATE TO authenticated USING (user_id = auth.uid());
CREATE POLICY "messages_delete_author" ON public.messages FOR DELETE TO authenticated USING (user_id = auth.uid());

-- Read receipts policies
CREATE POLICY "read_receipts_select_all" ON public.read_receipts FOR SELECT TO authenticated USING (true);
CREATE POLICY "read_receipts_insert_own" ON public.read_receipts FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "read_receipts_update_own" ON public.read_receipts FOR UPDATE TO authenticated USING (user_id = auth.uid());

-- Friend requests policies
CREATE POLICY "friend_requests_select_participants" ON public.friend_requests FOR SELECT TO authenticated USING (sender_id = auth.uid() OR receiver_id = auth.uid());
CREATE POLICY "friend_requests_insert_sender" ON public.friend_requests FOR INSERT TO authenticated WITH CHECK (sender_id = auth.uid());
CREATE POLICY "friend_requests_update_participants" ON public.friend_requests FOR UPDATE TO authenticated USING (sender_id = auth.uid() OR receiver_id = auth.uid());

-- Friend edges policies
CREATE POLICY "friend_edges_select_own" ON public.friend_edges FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "friend_edges_insert_own" ON public.friend_edges FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());

-- ==============================================
-- STEP 6: CREATE ESSENTIAL FUNCTIONS
-- ==============================================

-- Function to add member by email
CREATE OR REPLACE FUNCTION public.add_member_by_email(target_group uuid, member_email text, desired_role text default 'member')
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    target_user_id uuid;
BEGIN
    -- Find user by email
    SELECT id INTO target_user_id
    FROM auth.users
    WHERE email = member_email;
    
    IF target_user_id IS NULL THEN
        RAISE EXCEPTION 'User with email % not found', member_email;
    END IF;
    
    -- Insert or update group membership
    INSERT INTO public.group_members (group_id, user_id, role)
    VALUES (target_group, target_user_id, desired_role)
    ON CONFLICT (group_id, user_id)
    DO UPDATE SET role = desired_role;
END;
$$;

-- Function to list friends
CREATE OR REPLACE FUNCTION public.list_friends()
RETURNS TABLE(friend_id uuid, email text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        fe.friend_id,
        u.email
    FROM public.friend_edges fe
    JOIN auth.users u ON u.id = fe.friend_id
    WHERE fe.user_id = auth.uid();
END;
$$;

-- Function to list incoming requests
CREATE OR REPLACE FUNCTION public.list_incoming_requests()
RETURNS TABLE(request_id text, sender_id uuid, full_name text, email text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        fr.id::text as request_id,
        fr.sender_id,
        COALESCE(p.full_name, '') as full_name,
        u.email
    FROM public.friend_requests fr
    JOIN auth.users u ON u.id = fr.sender_id
    LEFT JOIN public.profiles p ON p.id = fr.sender_id
    WHERE fr.receiver_id = auth.uid() 
    AND fr.status = 'pending';
END;
$$;

-- Function to search users (simplified)
CREATE OR REPLACE FUNCTION public.search_users(query text)
RETURNS TABLE(user_id uuid, full_name text, email text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Return empty for now - can be implemented later
    RETURN QUERY SELECT NULL::uuid, NULL::text, NULL::text WHERE false;
END;
$$;

-- Function to send friend request
CREATE OR REPLACE FUNCTION public.send_friend_request(receiver_email text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    target_id uuid;
    existing boolean;
    req_id uuid;
BEGIN
    -- Find user by email
    SELECT id INTO target_id FROM auth.users WHERE lower(email) = lower(receiver_email) LIMIT 1;
    IF target_id IS NULL THEN
        RAISE EXCEPTION 'No user with that email';
    END IF;
    
    IF target_id = auth.uid() THEN
        RAISE EXCEPTION 'Cannot friend yourself';
    END IF;
    
    -- Check if already friends
    SELECT EXISTS(
        SELECT 1 FROM public.friend_edges fe
        WHERE fe.user_id = auth.uid() AND fe.friend_id = target_id
    ) INTO existing;
    IF existing THEN
        RAISE EXCEPTION 'Already friends';
    END IF;
    
    -- Check for existing pending request
    SELECT EXISTS(
        SELECT 1 FROM public.friend_requests r
        WHERE ((r.sender_id = auth.uid() AND r.receiver_id = target_id)
            OR (r.sender_id = target_id AND r.receiver_id = auth.uid()))
          AND r.status = 'pending'
    ) INTO existing;
    IF existing THEN
        RAISE EXCEPTION 'There is already a pending request';
    END IF;
    
    -- Create friend request
    INSERT INTO public.friend_requests(sender_id, receiver_id)
    VALUES (auth.uid(), target_id)
    RETURNING id INTO req_id;
    
    RETURN req_id;
END;
$$;

-- Function to respond to friend requests
CREATE OR REPLACE FUNCTION public.respond_friend_request(request_id uuid, approve boolean)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    s uuid; r uuid; st text;
BEGIN
    SELECT sender_id, receiver_id, status INTO s, r, st 
    FROM public.friend_requests 
    WHERE id = request_id;
    
    IF st IS NULL THEN
        RAISE EXCEPTION 'Request not found';
    END IF;
    
    IF r <> auth.uid() THEN
        RAISE EXCEPTION 'Only receiver can respond';
    END IF;
    
    IF st <> 'pending' THEN
        RETURN;
    END IF;
    
    IF approve THEN
        -- Create symmetric friendship
        INSERT INTO public.friend_edges(user_id, friend_id) VALUES (s, r) ON CONFLICT DO NOTHING;
        INSERT INTO public.friend_edges(user_id, friend_id) VALUES (r, s) ON CONFLICT DO NOTHING;
        UPDATE public.friend_requests SET status = 'approved' WHERE id = request_id;
    ELSE
        UPDATE public.friend_requests SET status = 'declined' WHERE id = request_id;
    END IF;
END;
$$;

-- Grant execute permissions on functions
GRANT EXECUTE ON FUNCTION public.add_member_by_email(uuid, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_friends() TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_incoming_requests() TO authenticated;
GRANT EXECUTE ON FUNCTION public.send_friend_request(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.respond_friend_request(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.search_users(text) TO authenticated;

-- ==============================================
-- STEP 7: CREATE PERFORMANCE INDEXES
-- ==============================================

-- Indexes for better performance
CREATE INDEX IF NOT EXISTS idx_messages_group_created_at ON public.messages(group_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_messages_user_id ON public.messages(user_id);
CREATE INDEX IF NOT EXISTS idx_group_members_user_id ON public.group_members(user_id);
CREATE INDEX IF NOT EXISTS idx_group_members_group_id ON public.group_members(group_id);
CREATE INDEX IF NOT EXISTS idx_read_receipts_user_id ON public.read_receipts(user_id);
CREATE INDEX IF NOT EXISTS idx_read_receipts_message_id ON public.read_receipts(message_id);

-- ==============================================
-- STEP 8: VERIFICATION
-- ==============================================

-- Verify everything was created successfully
SELECT 'Database rebuild completed successfully!' as status;

-- Show table counts
SELECT 
    'profiles' as table_name, COUNT(*) as count FROM public.profiles
UNION ALL
SELECT 
    'groups' as table_name, COUNT(*) as count FROM public.groups
UNION ALL
SELECT 
    'group_members' as table_name, COUNT(*) as count FROM public.group_members
UNION ALL
SELECT 
    'messages' as table_name, COUNT(*) as count FROM public.messages
UNION ALL
SELECT 
    'read_receipts' as table_name, COUNT(*) as count FROM public.read_receipts;

-- Show policies
SELECT schemaname, tablename, policyname, cmd 
FROM pg_policies 
WHERE schemaname = 'public'
ORDER BY tablename, policyname;

-- Show functions
SELECT proname, proargnames 
FROM pg_proc 
WHERE pronamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public')
AND proname IN ('add_member_by_email', 'list_friends', 'search_users')
ORDER BY proname;

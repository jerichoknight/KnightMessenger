-- NEW CHANNEL SYSTEM - Clean & Simple
-- Run this in Supabase SQL editor

-- ==============================================
-- STEP 1: CLEAN SLATE - DROP EVERYTHING
-- ==============================================

-- Drop all existing tables and functions
DROP TABLE IF EXISTS public.messages CASCADE;
DROP TABLE IF EXISTS public.group_members CASCADE;
DROP TABLE IF EXISTS public.groups CASCADE;
DROP TABLE IF EXISTS public.read_receipts CASCADE;
DROP TABLE IF EXISTS public.friend_requests CASCADE;
DROP TABLE IF EXISTS public.friend_edges CASCADE;

-- Drop all functions
DROP FUNCTION IF EXISTS public.create_group(text, text, text) CASCADE;
DROP FUNCTION IF EXISTS public.get_user_groups(text) CASCADE;
DROP FUNCTION IF EXISTS public.add_group_member(uuid, text, text) CASCADE;
DROP FUNCTION IF EXISTS public.get_group_messages(uuid) CASCADE;
DROP FUNCTION IF EXISTS public.send_message(uuid, text, text) CASCADE;
DROP FUNCTION IF EXISTS public.send_friend_request(text) CASCADE;
DROP FUNCTION IF EXISTS public.respond_friend_request(uuid, boolean) CASCADE;
DROP FUNCTION IF EXISTS public.list_friends() CASCADE;
DROP FUNCTION IF EXISTS public.list_incoming_requests() CASCADE;

-- ==============================================
-- STEP 2: CREATE SIMPLE TABLES
-- ==============================================

-- Channels table (renamed from groups for clarity)
CREATE TABLE public.channels (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    description text,
    created_by text NOT NULL, -- user email
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

-- Channel members table
CREATE TABLE public.channel_members (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    channel_id uuid NOT NULL REFERENCES public.channels(id) ON DELETE CASCADE,
    user_email text NOT NULL,
    role text NOT NULL DEFAULT 'member', -- 'admin' or 'member'
    joined_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(channel_id, user_email)
);

-- Messages table
CREATE TABLE public.messages (
    id bigserial PRIMARY KEY,
    channel_id uuid NOT NULL REFERENCES public.channels(id) ON DELETE CASCADE,
    user_email text NOT NULL,
    content text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

-- ==============================================
-- STEP 3: GRANT PERMISSIONS
-- ==============================================

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.channels TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.channel_members TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.messages TO authenticated;

-- ==============================================
-- STEP 4: ENABLE RLS (MINIMAL)
-- ==============================================

ALTER TABLE public.channels ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.channel_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- ==============================================
-- STEP 5: SIMPLE RLS POLICIES
-- ==============================================

-- Allow all authenticated users to read and write
CREATE POLICY "channels_all_access" ON public.channels FOR ALL TO authenticated USING (true) WITH CHECK (true);
CREATE POLICY "channel_members_all_access" ON public.channel_members FOR ALL TO authenticated USING (true) WITH CHECK (true);
CREATE POLICY "messages_all_access" ON public.messages FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- ==============================================
-- STEP 6: CREATE INDEXES
-- ==============================================

CREATE INDEX idx_channels_created_by ON public.channels(created_by);
CREATE INDEX idx_channel_members_user_email ON public.channel_members(user_email);
CREATE INDEX idx_channel_members_channel_id ON public.channel_members(channel_id);
CREATE INDEX idx_messages_channel_id ON public.messages(channel_id);
CREATE INDEX idx_messages_created_at ON public.messages(created_at);

-- ==============================================
-- STEP 7: CREATE SIMPLE FUNCTIONS
-- ==============================================

-- Create a new channel
CREATE OR REPLACE FUNCTION public.create_channel(
    channel_name text,
    channel_description text DEFAULT NULL,
    creator_email text DEFAULT 'anonymous@example.com'
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    new_channel_id uuid;
BEGIN
    -- Create the channel
    INSERT INTO public.channels (name, description, created_by)
    VALUES (channel_name, channel_description, creator_email)
    RETURNING id INTO new_channel_id;
    
    -- Add creator as admin
    INSERT INTO public.channel_members (channel_id, user_email, role)
    VALUES (new_channel_id, creator_email, 'admin');
    
    RETURN new_channel_id;
END;
$$;

-- Get user's channels
CREATE OR REPLACE FUNCTION public.get_user_channels(user_email_param text DEFAULT 'anonymous@example.com')
RETURNS TABLE(
    channel_id uuid,
    channel_name text,
    channel_description text,
    user_role text,
    member_count bigint,
    last_message_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        c.id as channel_id,
        c.name as channel_name,
        c.description as channel_description,
        cm.role as user_role,
        COUNT(cm2.id) as member_count,
        MAX(m.created_at) as last_message_at
    FROM public.channels c
    JOIN public.channel_members cm ON cm.channel_id = c.id
    LEFT JOIN public.channel_members cm2 ON cm2.channel_id = c.id
    LEFT JOIN public.messages m ON m.channel_id = c.id
    WHERE cm.user_email = user_email_param
    GROUP BY c.id, c.name, c.description, cm.role, c.created_at
    ORDER BY COALESCE(MAX(m.created_at), c.created_at) DESC;
END;
$$;

-- Get channel messages
CREATE OR REPLACE FUNCTION public.get_channel_messages(target_channel_id uuid)
RETURNS TABLE(
    message_id bigint,
    user_email text,
    content text,
    created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        m.id as message_id,
        m.user_email,
        m.content,
        m.created_at
    FROM public.messages m
    WHERE m.channel_id = target_channel_id
    ORDER BY m.created_at ASC;
END;
$$;

-- Send a message
CREATE OR REPLACE FUNCTION public.send_channel_message(
    target_channel_id uuid,
    message_content text,
    sender_email text DEFAULT 'anonymous@example.com'
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    new_message_id bigint;
BEGIN
    INSERT INTO public.messages (channel_id, user_email, content)
    VALUES (target_channel_id, sender_email, message_content)
    RETURNING id INTO new_message_id;
    
    RETURN new_message_id;
END;
$$;

-- Add member to channel
CREATE OR REPLACE FUNCTION public.add_channel_member(
    target_channel_id uuid,
    member_email text,
    member_role text DEFAULT 'member'
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    INSERT INTO public.channel_members (channel_id, user_email, role)
    VALUES (target_channel_id, member_email, member_role)
    ON CONFLICT (channel_id, user_email) 
    DO UPDATE SET role = member_role;
    
    RETURN true;
END;
$$;

-- ==============================================
-- STEP 8: GRANT EXECUTE PERMISSIONS
-- ==============================================

GRANT EXECUTE ON FUNCTION public.create_channel(text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_channels(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_channel_messages(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.send_channel_message(uuid, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.add_channel_member(uuid, text, text) TO authenticated;

-- ==============================================
-- STEP 9: TEST THE SYSTEM
-- ==============================================

-- Test creating a channel
SELECT 'Testing create_channel function' as test;
SELECT public.create_channel('General', 'General discussion channel', 'test@example.com') as new_channel_id;

-- Test getting user channels
SELECT 'Testing get_user_channels function' as test;
SELECT * FROM public.get_user_channels('test@example.com');

-- Test sending a message
SELECT 'Testing send_channel_message function' as test;
SELECT public.send_channel_message(
    (SELECT id FROM public.channels WHERE name = 'General' LIMIT 1),
    'Hello from the new channel system!',
    'test@example.com'
) as new_message_id;

-- Test getting messages
SELECT 'Testing get_channel_messages function' as test;
SELECT * FROM public.get_channel_messages(
    (SELECT id FROM public.channels WHERE name = 'General' LIMIT 1)
);

SELECT 'New channel system setup complete!' as status;

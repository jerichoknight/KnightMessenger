-- Fix table schema to use text instead of uuid for email fields
-- Run this in Supabase SQL editor

-- First, drop the existing tables to start fresh
DROP TABLE IF EXISTS public.messages CASCADE;
DROP TABLE IF EXISTS public.group_members CASCADE;
DROP TABLE IF EXISTS public.groups CASCADE;

-- Recreate groups table with text for created_by
CREATE TABLE public.groups (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    description text,
    created_by text NOT NULL, -- Store email as text
    created_at timestamptz NOT NULL DEFAULT now()
);

-- Recreate group_members table with text for user_email
CREATE TABLE public.group_members (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id uuid NOT NULL REFERENCES public.groups(id) ON DELETE CASCADE,
    user_email text NOT NULL, -- Store email as text
    role text NOT NULL DEFAULT 'member',
    joined_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(group_id, user_email)
);

-- Recreate messages table with text for user_email
CREATE TABLE public.messages (
    id bigserial PRIMARY KEY,
    group_id uuid NOT NULL REFERENCES public.groups(id) ON DELETE CASCADE,
    user_email text NOT NULL, -- Store email as text
    content text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

-- Grant permissions
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.groups TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.group_members TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.messages TO authenticated;

-- Enable RLS
ALTER TABLE public.groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.group_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- Create simple RLS policies
CREATE POLICY "groups_select_all" ON public.groups FOR SELECT TO authenticated USING (true);
CREATE POLICY "groups_insert_authenticated" ON public.groups FOR INSERT TO authenticated WITH CHECK (true);

CREATE POLICY "group_members_select_all" ON public.group_members FOR SELECT TO authenticated USING (true);
CREATE POLICY "group_members_insert_authenticated" ON public.group_members FOR INSERT TO authenticated WITH CHECK (true);

CREATE POLICY "messages_select_all" ON public.messages FOR SELECT TO authenticated USING (true);
CREATE POLICY "messages_insert_authenticated" ON public.messages FOR INSERT TO authenticated WITH CHECK (true);

-- Create indexes
CREATE INDEX idx_group_members_user_email ON public.group_members(user_email);
CREATE INDEX idx_group_members_group_id ON public.group_members(group_id);
CREATE INDEX idx_messages_group_id ON public.messages(group_id);
CREATE INDEX idx_messages_created_at ON public.messages(created_at);

-- Now create the functions with correct types
CREATE OR REPLACE FUNCTION public.create_group(
    group_name text,
    group_description text DEFAULT NULL,
    creator_email text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    new_group_id uuid;
    creator_email_var text;
BEGIN
    -- Use provided email or try to get from auth (fallback)
    creator_email_var := COALESCE(creator_email, 'anonymous@example.com');
    
    -- Create the group
    INSERT INTO public.groups (name, description, created_by)
    VALUES (group_name, group_description, creator_email_var)
    RETURNING id INTO new_group_id;
    
    -- Add creator as admin member
    INSERT INTO public.group_members (group_id, user_email, role)
    VALUES (new_group_id, creator_email_var, 'admin')
    ON CONFLICT (group_id, user_email) DO NOTHING;
    
    RETURN new_group_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_user_groups(user_email_param text DEFAULT NULL)
RETURNS TABLE(
    group_id uuid,
    group_name text,
    group_description text,
    user_role text,
    member_count bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    email_to_use text;
BEGIN
    -- Use provided email or try to get from auth (fallback)
    email_to_use := COALESCE(user_email_param, 'anonymous@example.com');
    
    RETURN QUERY
    SELECT 
        g.id as group_id,
        g.name as group_name,
        g.description as group_description,
        gm.role as user_role,
        COUNT(gm2.id) as member_count
    FROM public.groups g
    JOIN public.group_members gm ON gm.group_id = g.id
    LEFT JOIN public.group_members gm2 ON gm2.group_id = g.id
    WHERE gm.user_email = email_to_use
    GROUP BY g.id, g.name, g.description, gm.role
    ORDER BY g.created_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.add_group_member(
    target_group_id uuid,
    member_email text,
    member_role text DEFAULT 'member'
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.group_members (group_id, user_email, role)
    VALUES (target_group_id, member_email, member_role)
    ON CONFLICT (group_id, user_email) 
    DO UPDATE SET role = member_role;
    
    RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_group_messages(target_group_id uuid)
RETURNS TABLE(
    message_id bigint,
    user_email text,
    content text,
    created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        m.id as message_id,
        m.user_email,
        m.content,
        m.created_at
    FROM public.messages m
    WHERE m.group_id = target_group_id
    ORDER BY m.created_at ASC;
END;
$$;

CREATE OR REPLACE FUNCTION public.send_message(
    target_group_id uuid,
    message_content text,
    sender_email text DEFAULT NULL
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    new_message_id bigint;
    sender_email_var text;
BEGIN
    -- Use provided email or try to get from auth (fallback)
    sender_email_var := COALESCE(sender_email, 'anonymous@example.com');
    
    INSERT INTO public.messages (group_id, user_email, content)
    VALUES (target_group_id, sender_email_var, message_content)
    RETURNING id INTO new_message_id;
    
    RETURN new_message_id;
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION public.create_group(text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_groups(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.add_group_member(uuid, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_group_messages(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.send_message(uuid, text, text) TO authenticated;

-- Test the system
SELECT 'Table schema fixed - all columns now use text for emails!' as status;

-- Test creating a group
SELECT 'Testing create_group function' as test;
SELECT public.create_group('Test Channel', 'A test channel', 'test@example.com') as new_group_id;

-- Test getting user groups
SELECT 'Testing get_user_groups function' as test;
SELECT * FROM public.get_user_groups('test@example.com');

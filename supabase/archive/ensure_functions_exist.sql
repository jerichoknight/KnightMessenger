-- Ensure all functions exist with correct signatures
-- Run this in Supabase SQL editor

-- Drop and recreate get_user_groups function to ensure it exists
DROP FUNCTION IF EXISTS public.get_user_groups(text) CASCADE;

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

-- Ensure create_group function exists
DROP FUNCTION IF EXISTS public.create_group(text, text, text) CASCADE;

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

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION public.get_user_groups(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_group(text, text, text) TO authenticated;

-- Test the functions
SELECT 'Functions ensured to exist!' as status;

-- Test get_user_groups
SELECT 'Testing get_user_groups:' as test;
SELECT * FROM public.get_user_groups('test@example.com');

-- Test create_group
SELECT 'Testing create_group:' as test;
SELECT public.create_group('Test Channel', 'A test channel', 'test@example.com') as new_group_id;


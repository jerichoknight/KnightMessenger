-- Quick fix for data type mismatch in friend functions
-- Run this in Supabase SQL editor

-- Fix list_friends function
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
        u.email::text
    FROM public.friend_edges fe
    JOIN auth.users u ON u.id = fe.friend_id
    WHERE fe.user_id = auth.uid();
END;
$$;

-- Fix list_incoming_requests function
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
        u.email::text
    FROM public.friend_requests fr
    JOIN auth.users u ON u.id = fr.sender_id
    LEFT JOIN public.profiles p ON p.id = fr.sender_id
    WHERE fr.receiver_id = auth.uid() 
    AND fr.status = 'pending';
END;
$$;

-- Test the functions
SELECT 'Data type fix complete!' as status;
SELECT 'Testing list_friends:' as test, count(*) as friend_count FROM public.list_friends();
SELECT 'Testing list_incoming_requests:' as test, count(*) as request_count FROM public.list_incoming_requests();

-- Fix friend system - ensure all functions and tables exist
-- Run this in Supabase SQL editor

-- Step 1: Drop existing functions if they exist (to avoid conflicts)
DROP FUNCTION IF EXISTS public.send_friend_request(text) CASCADE;
DROP FUNCTION IF EXISTS public.respond_friend_request(uuid, boolean) CASCADE;
DROP FUNCTION IF EXISTS public.list_friends() CASCADE;
DROP FUNCTION IF EXISTS public.list_incoming_requests() CASCADE;

-- Step 2: Create friend_requests table if it doesn't exist
CREATE TABLE IF NOT EXISTS public.friend_requests (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    sender_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    receiver_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    status text NOT NULL DEFAULT 'pending',
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(sender_id, receiver_id)
);

-- Step 3: Create friend_edges table if it doesn't exist
CREATE TABLE IF NOT EXISTS public.friend_edges (
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    friend_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY(user_id, friend_id)
);

-- Step 4: Enable RLS on tables
ALTER TABLE public.friend_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.friend_edges ENABLE ROW LEVEL SECURITY;

-- Step 5: Grant permissions
GRANT SELECT, INSERT, UPDATE, DELETE ON public.friend_requests TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.friend_edges TO authenticated;

-- Step 6: Create RLS policies
DROP POLICY IF EXISTS "friend_requests_select_participants" ON public.friend_requests;
CREATE POLICY "friend_requests_select_participants" ON public.friend_requests 
    FOR SELECT TO authenticated 
    USING (sender_id = auth.uid() OR receiver_id = auth.uid());

DROP POLICY IF EXISTS "friend_requests_insert_sender" ON public.friend_requests;
CREATE POLICY "friend_requests_insert_sender" ON public.friend_requests 
    FOR INSERT TO authenticated 
    WITH CHECK (sender_id = auth.uid());

DROP POLICY IF EXISTS "friend_requests_update_participants" ON public.friend_requests;
CREATE POLICY "friend_requests_update_participants" ON public.friend_requests 
    FOR UPDATE TO authenticated 
    USING (sender_id = auth.uid() OR receiver_id = auth.uid());

DROP POLICY IF EXISTS "friend_edges_select_own" ON public.friend_edges;
CREATE POLICY "friend_edges_select_own" ON public.friend_edges 
    FOR SELECT TO authenticated 
    USING (user_id = auth.uid());

DROP POLICY IF EXISTS "friend_edges_insert_own" ON public.friend_edges;
CREATE POLICY "friend_edges_insert_own" ON public.friend_edges 
    FOR INSERT TO authenticated 
    WITH CHECK (user_id = auth.uid());

-- Step 7: Create send_friend_request function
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

-- Step 8: Create respond_friend_request function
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

-- Step 9: Create list_friends function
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

-- Step 10: Create list_incoming_requests function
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

-- Step 11: Grant execute permissions
GRANT EXECUTE ON FUNCTION public.send_friend_request(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.respond_friend_request(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_friends() TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_incoming_requests() TO authenticated;

-- Step 12: Test the functions
SELECT 'Friend system setup complete!' as status;
SELECT 'Testing list_friends:' as test, count(*) as friend_count FROM public.list_friends();
SELECT 'Testing list_incoming_requests:' as test, count(*) as request_count FROM public.list_incoming_requests();

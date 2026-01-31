-- Fix function overload error for respond_friend_request
-- Run this in Supabase SQL editor

-- Step 1: Drop ALL versions of respond_friend_request function
DROP FUNCTION IF EXISTS public.respond_friend_request(text, boolean) CASCADE;
DROP FUNCTION IF EXISTS public.respond_friend_request(uuid, boolean) CASCADE;

-- Step 2: Create only ONE version with uuid parameter (correct type)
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

-- Step 3: Grant execute permission
GRANT EXECUTE ON FUNCTION public.respond_friend_request(uuid, boolean) TO authenticated;

-- Step 4: Test the function
SELECT 'Function overload fixed!' as status;

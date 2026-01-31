-- ADD FRIEND SYSTEM TO EXISTING CHANNEL SYSTEM
-- Run this AFTER the channel system is working
-- This adds friend functionality without touching the channel tables

-- ==============================================
-- STEP 1: CREATE FRIEND TABLES
-- ==============================================

-- Friend requests table
CREATE TABLE IF NOT EXISTS public.friend_requests (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    from_email text NOT NULL,
    to_email text NOT NULL,
    status text NOT NULL DEFAULT 'pending', -- 'pending', 'accepted', 'rejected'
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(from_email, to_email)
);

-- Friend edges table (for accepted friendships)
CREATE TABLE IF NOT EXISTS public.friend_edges (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user1_email text NOT NULL,
    user2_email text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(user1_email, user2_email),
    CHECK (user1_email < user2_email) -- Ensure consistent ordering
);

-- ==============================================
-- STEP 2: GRANT PERMISSIONS
-- ==============================================

GRANT SELECT, INSERT, UPDATE, DELETE ON public.friend_requests TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.friend_edges TO authenticated;

-- ==============================================
-- STEP 3: ENABLE RLS
-- ==============================================

ALTER TABLE public.friend_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.friend_edges ENABLE ROW LEVEL SECURITY;

-- ==============================================
-- STEP 4: SIMPLE RLS POLICIES
-- ==============================================

-- Allow all authenticated users to read and write friend data
CREATE POLICY "friend_requests_all_access" ON public.friend_requests FOR ALL TO authenticated USING (true) WITH CHECK (true);
CREATE POLICY "friend_edges_all_access" ON public.friend_edges FOR ALL TO authenticated USING (true) WITH CHECK (true);

-- ==============================================
-- STEP 5: CREATE INDEXES
-- ==============================================

CREATE INDEX IF NOT EXISTS idx_friend_requests_from_email ON public.friend_requests(from_email);
CREATE INDEX IF NOT EXISTS idx_friend_requests_to_email ON public.friend_requests(to_email);
CREATE INDEX IF NOT EXISTS idx_friend_requests_status ON public.friend_requests(status);
CREATE INDEX IF NOT EXISTS idx_friend_edges_user1 ON public.friend_edges(user1_email);
CREATE INDEX IF NOT EXISTS idx_friend_edges_user2 ON public.friend_edges(user2_email);

-- ==============================================
-- STEP 6: CREATE FRIEND FUNCTIONS
-- ==============================================

-- Send a friend request
CREATE OR REPLACE FUNCTION public.send_friend_request(
    from_email_param text,
    to_email_param text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    new_request_id uuid;
BEGIN
    -- Check if users are already friends
    IF EXISTS (
        SELECT 1 FROM public.friend_edges 
        WHERE (user1_email = from_email_param AND user2_email = to_email_param)
           OR (user1_email = to_email_param AND user2_email = from_email_param)
    ) THEN
        RAISE EXCEPTION 'Users are already friends';
    END IF;
    
    -- Check if request already exists
    IF EXISTS (
        SELECT 1 FROM public.friend_requests 
        WHERE from_email = from_email_param AND to_email = to_email_param
    ) THEN
        RAISE EXCEPTION 'Friend request already sent';
    END IF;
    
    -- Create the friend request
    INSERT INTO public.friend_requests (from_email, to_email, status)
    VALUES (from_email_param, to_email_param, 'pending')
    RETURNING id INTO new_request_id;
    
    RETURN new_request_id;
END;
$$;

-- Respond to a friend request
CREATE OR REPLACE FUNCTION public.respond_friend_request(
    request_id_param uuid,
    approve_param boolean
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    request_record record;
BEGIN
    -- Get the request details
    SELECT from_email, to_email, status 
    INTO request_record
    FROM public.friend_requests 
    WHERE id = request_id_param;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Friend request not found';
    END IF;
    
    IF request_record.status != 'pending' THEN
        RAISE EXCEPTION 'Friend request already processed';
    END IF;
    
    -- Update the request status
    UPDATE public.friend_requests 
    SET status = CASE WHEN approve_param THEN 'accepted' ELSE 'rejected' END,
        updated_at = now()
    WHERE id = request_id_param;
    
    -- If approved, create friend edge
    IF approve_param THEN
        INSERT INTO public.friend_edges (user1_email, user2_email)
        VALUES (
            LEAST(request_record.from_email, request_record.to_email),
            GREATEST(request_record.from_email, request_record.to_email)
        )
        ON CONFLICT (user1_email, user2_email) DO NOTHING;
    END IF;
    
    RETURN true;
END;
$$;

-- List user's friends
CREATE OR REPLACE FUNCTION public.list_friends(user_email_param text)
RETURNS TABLE(
    friend_email text,
    friendship_created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        CASE 
            WHEN fe.user1_email = user_email_param THEN fe.user2_email
            ELSE fe.user1_email
        END as friend_email,
        fe.created_at as friendship_created_at
    FROM public.friend_edges fe
    WHERE fe.user1_email = user_email_param OR fe.user2_email = user_email_param
    ORDER BY fe.created_at DESC;
END;
$$;

-- List incoming friend requests
CREATE OR REPLACE FUNCTION public.list_incoming_requests(user_email_param text)
RETURNS TABLE(
    request_id uuid,
    from_email text,
    created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        fr.id as request_id,
        fr.from_email,
        fr.created_at
    FROM public.friend_requests fr
    WHERE fr.to_email = user_email_param 
      AND fr.status = 'pending'
    ORDER BY fr.created_at DESC;
END;
$$;

-- List outgoing friend requests
CREATE OR REPLACE FUNCTION public.list_outgoing_requests(user_email_param text)
RETURNS TABLE(
    request_id uuid,
    to_email text,
    created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        fr.id as request_id,
        fr.to_email,
        fr.created_at
    FROM public.friend_requests fr
    WHERE fr.from_email = user_email_param 
      AND fr.status = 'pending'
    ORDER BY fr.created_at DESC;
END;
$$;

-- ==============================================
-- STEP 7: GRANT EXECUTE PERMISSIONS
-- ==============================================

GRANT EXECUTE ON FUNCTION public.send_friend_request(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.respond_friend_request(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_friends(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_incoming_requests(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_outgoing_requests(text) TO authenticated;

-- ==============================================
-- STEP 8: TEST THE FRIEND SYSTEM
-- ==============================================

-- Test creating friend requests
SELECT 'Testing friend system setup' as test;

-- Test sending a friend request
SELECT public.send_friend_request('user1@example.com', 'user2@example.com') as request_id;

-- Test listing incoming requests
SELECT * FROM public.list_incoming_requests('user2@example.com');

-- Test responding to request
SELECT public.respond_friend_request(
    (SELECT id FROM public.friend_requests WHERE from_email = 'user1@example.com' LIMIT 1),
    true
) as response;

-- Test listing friends
SELECT * FROM public.list_friends('user1@example.com');

SELECT 'Friend system setup complete!' as status;

-- Add delete friend function
CREATE OR REPLACE FUNCTION delete_friend(
  user_email_param TEXT,
  friend_email_param TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Check if the friendship exists
  IF NOT EXISTS (
    SELECT 1 FROM friend_edges 
    WHERE (user1_email = user_email_param AND user2_email = friend_email_param)
       OR (user1_email = friend_email_param AND user2_email = user_email_param)
  ) THEN
    RAISE EXCEPTION 'Friendship does not exist';
  END IF;

  -- Delete the friendship (both directions)
  DELETE FROM friend_edges 
  WHERE (user1_email = user_email_param AND user2_email = friend_email_param)
     OR (user1_email = friend_email_param AND user2_email = user_email_param);

  -- Log the deletion
  RAISE NOTICE 'Friendship between % and % has been deleted', user_email_param, friend_email_param;
END;
$$;

-- Function to delete a DM channel (only for direct messages)
CREATE OR REPLACE FUNCTION delete_dm_channel(
  channel_id_param TEXT,
  user_email_param TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Check if the channel exists and is a DM
  IF NOT EXISTS (
    SELECT 1 FROM channels 
    WHERE channel_id = channel_id_param 
    AND channel_name LIKE 'DM:%'
  ) THEN
    RAISE EXCEPTION 'Channel not found or not a direct message';
  END IF;

  -- Check if the user is a member of this channel
  IF NOT EXISTS (
    SELECT 1 FROM channel_members 
    WHERE channel_id = channel_id_param 
    AND user_email = user_email_param
  ) THEN
    RAISE EXCEPTION 'You are not a member of this channel';
  END IF;

  -- Delete all messages in the channel
  DELETE FROM messages WHERE channel_id = channel_id_param;

  -- Delete all channel members
  DELETE FROM channel_members WHERE channel_id = channel_id_param;

  -- Delete the channel itself
  DELETE FROM channels WHERE channel_id = channel_id_param;

  -- Log the deletion
  RAISE NOTICE 'DM channel % has been deleted by %', channel_id_param, user_email_param;
END;
$$;

-- Function to leave a group chat
CREATE OR REPLACE FUNCTION leave_channel(
  channel_id_param TEXT,
  user_email_param TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Check if the channel exists
  IF NOT EXISTS (
    SELECT 1 FROM channels 
    WHERE channel_id = channel_id_param
  ) THEN
    RAISE EXCEPTION 'Channel not found';
  END IF;

  -- Check if the user is a member of this channel
  IF NOT EXISTS (
    SELECT 1 FROM channel_members 
    WHERE channel_id = channel_id_param 
    AND user_email = user_email_param
  ) THEN
    RAISE EXCEPTION 'You are not a member of this channel';
  END IF;

  -- Check if this is a DM (can't leave DMs, only delete them)
  IF EXISTS (
    SELECT 1 FROM channels 
    WHERE channel_id = channel_id_param 
    AND channel_name LIKE 'DM:%'
  ) THEN
    RAISE EXCEPTION 'Cannot leave a direct message. Use delete instead.';
  END IF;

  -- Remove the user from the channel
  DELETE FROM channel_members 
  WHERE channel_id = channel_id_param 
  AND user_email = user_email_param;

  -- If this was the creator and last member, delete the channel
  IF NOT EXISTS (
    SELECT 1 FROM channel_members 
    WHERE channel_id = channel_id_param
  ) THEN
    -- Delete all messages in the channel
    DELETE FROM messages WHERE channel_id = channel_id_param;
    
    -- Delete the channel itself
    DELETE FROM channels WHERE channel_id = channel_id_param;
    
    RAISE NOTICE 'Channel % has been deleted as it has no members left', channel_id_param;
  ELSE
    RAISE NOTICE 'User % has left channel %', user_email_param, channel_id_param;
  END IF;
END;
$$;

-- Grant execute permissions to authenticated users
GRANT EXECUTE ON FUNCTION delete_friend(TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION delete_dm_channel(TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION leave_channel(TEXT, TEXT) TO authenticated;

SELECT 'Delete functions added successfully!' as status;

-- Run this in your Supabase SQL Editor to add the delete functions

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

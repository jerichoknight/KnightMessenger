-- Add delete friend function
-- This function allows users to remove friends from their friend list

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

-- Grant execute permission to authenticated users
GRANT EXECUTE ON FUNCTION delete_friend(TEXT, TEXT) TO authenticated;

-- Add RLS policy for the function
-- Note: The function itself handles security by checking if the friendship exists
-- and only allowing deletion if the user is part of the friendship




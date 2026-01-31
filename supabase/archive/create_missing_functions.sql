-- Create missing functions that might be needed
-- Run this in Supabase SQL Editor

-- Create the add_member_by_email function if it doesn't exist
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

-- Create other potentially missing functions
CREATE OR REPLACE FUNCTION public.list_friends()
RETURNS TABLE(friend_id uuid, email text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Simple implementation - return empty for now
  RETURN QUERY SELECT NULL::uuid, NULL::text WHERE false;
END;
$$;

CREATE OR REPLACE FUNCTION public.list_incoming_requests()
RETURNS TABLE(request_id text, sender_id uuid, full_name text, email text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Simple implementation - return empty for now
  RETURN QUERY SELECT NULL::text, NULL::uuid, NULL::text, NULL::text WHERE false;
END;
$$;

CREATE OR REPLACE FUNCTION public.search_users(query text)
RETURNS TABLE(user_id uuid, full_name text, email text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Simple implementation - return empty for now
  RETURN QUERY SELECT NULL::uuid, NULL::text, NULL::text WHERE false;
END;
$$;

CREATE OR REPLACE FUNCTION public.respond_friend_request(request_id text, approve boolean)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Simple implementation - do nothing for now
  RETURN;
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION public.add_member_by_email(uuid, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_friends() TO authenticated;
GRANT EXECUTE ON FUNCTION public.list_incoming_requests() TO authenticated;
GRANT EXECUTE ON FUNCTION public.search_users(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.respond_friend_request(text, boolean) TO authenticated;

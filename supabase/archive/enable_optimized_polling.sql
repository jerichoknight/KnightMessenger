-- ENABLE OPTIMIZED POLLING (Alternative to real-time)
-- Run this in Supabase SQL Editor after rebuild_database.sql

-- Create a function to get recent messages efficiently
CREATE OR REPLACE FUNCTION public.get_recent_messages(target_group_id uuid, since_timestamp timestamptz DEFAULT NULL)
RETURNS TABLE(
    id bigint,
    group_id uuid,
    user_id uuid,
    content text,
    created_at timestamptz,
    author_name text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        m.id,
        m.group_id,
        m.user_id,
        m.content,
        m.created_at,
        COALESCE(p.full_name, 'User ' || substring(m.user_id::text, 1, 8)) as author_name
    FROM public.messages m
    LEFT JOIN public.profiles p ON m.user_id = p.id
    WHERE m.group_id = target_group_id
    AND (since_timestamp IS NULL OR m.created_at > since_timestamp)
    ORDER BY m.created_at DESC
    LIMIT 50;
END;
$$;

-- Create a function to get message count for a group
CREATE OR REPLACE FUNCTION public.get_message_count(target_group_id uuid)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    message_count bigint;
BEGIN
    SELECT COUNT(*) INTO message_count
    FROM public.messages
    WHERE group_id = target_group_id;
    
    RETURN message_count;
END;
$$;

-- Create a function to get latest message timestamp for a group
CREATE OR REPLACE FUNCTION public.get_latest_message_timestamp(target_group_id uuid)
RETURNS timestamptz
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    latest_timestamp timestamptz;
BEGIN
    SELECT MAX(created_at) INTO latest_timestamp
    FROM public.messages
    WHERE group_id = target_group_id;
    
    RETURN latest_timestamp;
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION public.get_recent_messages(uuid, timestamptz) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_message_count(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_latest_message_timestamp(uuid) TO authenticated;

-- Create additional indexes for better polling performance
CREATE INDEX IF NOT EXISTS idx_messages_group_created_at_desc ON public.messages(group_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_messages_created_at ON public.messages(created_at DESC);

SELECT 'Optimized polling functions created successfully!' as status;
SELECT 'Polling mode will provide near real-time performance' as note;

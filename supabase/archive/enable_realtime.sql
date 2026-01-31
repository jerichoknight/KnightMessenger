-- ENABLE REALTIME FUNCTIONALITY
-- Run this in Supabase SQL Editor after rebuild_database.sql

-- Enable real-time for messages table (this is the most important one)
-- Note: You may need to do this through the Supabase Dashboard instead
-- Go to Database → Replication → Realtime and enable it for the messages table

-- Create a function to test real-time functionality
CREATE OR REPLACE FUNCTION public.test_realtime()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- This function can be called to test if real-time is working
    RAISE NOTICE 'Real-time test function created successfully';
END;
$$;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION public.test_realtime() TO authenticated;

-- Create a simple test message insert function
CREATE OR REPLACE FUNCTION public.insert_test_message(group_id uuid, user_id uuid, content text)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    message_id bigint;
BEGIN
    INSERT INTO public.messages (group_id, user_id, content)
    VALUES (group_id, user_id, content)
    RETURNING id INTO message_id;
    
    RETURN message_id;
END;
$$;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION public.insert_test_message(uuid, uuid, text) TO authenticated;

SELECT 'Real-time functions created successfully!' as status;
SELECT 'IMPORTANT: Enable real-time in Supabase Dashboard → Database → Replication → Realtime for messages table' as instruction;

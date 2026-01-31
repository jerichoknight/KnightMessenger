-- Test if the delete functions exist
-- Run this in Supabase SQL Editor to check

-- Check if delete_friend function exists
SELECT 
  routine_name, 
  routine_type 
FROM information_schema.routines 
WHERE routine_name IN ('delete_friend', 'delete_dm_channel', 'leave_channel')
AND routine_schema = 'public';

-- If the above returns no rows, the functions don't exist yet
-- You need to run the apply_delete_functions.sql script




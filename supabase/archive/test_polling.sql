-- Test optimized polling functionality
-- Run this in Supabase SQL Editor after enable_optimized_polling.sql

-- Test 1: Create a test group
INSERT INTO public.groups (name, description, created_by) 
VALUES ('Test Polling Group', 'Testing optimized polling', auth.uid())
RETURNING id, name;

-- Test 2: Add current user as member (if auth.uid() works)
-- Note: This might fail in SQL editor, but will work in the app
INSERT INTO public.group_members (group_id, user_id, role)
SELECT id, auth.uid(), 'admin'
FROM public.groups 
WHERE name = 'Test Polling Group'
RETURNING group_id, user_id, role;

-- Test 3: Test the optimized functions
SELECT 'Testing optimized polling functions...' as status;

-- Test get_recent_messages function
SELECT * FROM public.get_recent_messages(
    (SELECT id FROM public.groups WHERE name = 'Test Polling Group' LIMIT 1)
);

-- Test get_message_count function
SELECT public.get_message_count(
    (SELECT id FROM public.groups WHERE name = 'Test Polling Group' LIMIT 1)
) as message_count;

-- Test get_latest_message_timestamp function
SELECT public.get_latest_message_timestamp(
    (SELECT id FROM public.groups WHERE name = 'Test Polling Group' LIMIT 1)
) as latest_timestamp;

SELECT 'Optimized polling test completed!' as status;

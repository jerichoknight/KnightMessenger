-- Test if functions exist and work
-- Run this in Supabase SQL editor

-- Test 1: Check if functions exist
SELECT 'Functions that exist:' as test;
SELECT routine_name, routine_type 
FROM information_schema.routines 
WHERE routine_name IN ('create_group', 'get_user_groups', 'add_group_member', 'get_group_messages', 'send_message')
AND routine_schema = 'public'
ORDER BY routine_name;

-- Test 2: Check function parameters
SELECT 'get_user_groups function parameters:' as test;
SELECT parameter_name, data_type, parameter_mode
FROM information_schema.parameters 
WHERE specific_name IN (
    SELECT specific_name 
    FROM information_schema.routines 
    WHERE routine_name = 'get_user_groups' 
    AND routine_schema = 'public'
)
ORDER BY ordinal_position;

-- Test 3: Try calling get_user_groups function
SELECT 'Testing get_user_groups function:' as test;
SELECT * FROM public.get_user_groups('test@example.com');

-- Test 4: Try calling create_group function
SELECT 'Testing create_group function:' as test;
SELECT public.create_group('Test Channel', 'A test channel', 'test@example.com') as new_group_id;

-- Test 5: Check if tables exist
SELECT 'Tables that exist:' as test;
SELECT table_name 
FROM information_schema.tables 
WHERE table_name IN ('groups', 'group_members', 'messages')
AND table_schema = 'public'
ORDER BY table_name;

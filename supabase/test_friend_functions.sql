-- Test friend request functions
-- This script tests if the friend request functions are working properly

-- Test 1: Check if friend_requests table exists
SELECT 'friend_requests table exists' as test, count(*) as count FROM information_schema.tables WHERE table_name = 'friend_requests';

-- Test 2: Check if friend_edges table exists  
SELECT 'friend_edges table exists' as test, count(*) as count FROM information_schema.tables WHERE table_name = 'friend_edges';

-- Test 3: Check if functions exist
SELECT 'send_friend_request function exists' as test, count(*) as count FROM information_schema.routines WHERE routine_name = 'send_friend_request';

SELECT 'list_friends function exists' as test, count(*) as count FROM information_schema.routines WHERE routine_name = 'list_friends';

SELECT 'list_incoming_requests function exists' as test, count(*) as count FROM information_schema.routines WHERE routine_name = 'list_incoming_requests';

-- Test 4: Check current user
SELECT 'Current user' as test, auth.uid() as user_id;

-- Test 5: List any existing friends (should work even if empty)
SELECT 'Testing list_friends function' as test;
SELECT * FROM public.list_friends();

-- Test 6: List any incoming requests (should work even if empty)
SELECT 'Testing list_incoming_requests function' as test;
SELECT * FROM public.list_incoming_requests();

-- Test 7: Check if we can see friend_requests table structure
SELECT 'friend_requests structure' as test;
SELECT column_name, data_type FROM information_schema.columns WHERE table_name = 'friend_requests' ORDER BY ordinal_position;

-- Test 8: Check if we can see friend_edges table structure  
SELECT 'friend_edges structure' as test;
SELECT column_name, data_type FROM information_schema.columns WHERE table_name = 'friend_edges' ORDER BY ordinal_position;


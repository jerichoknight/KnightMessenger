-- Quick test to check if friend functions exist and work
-- Run this in Supabase SQL editor

-- Test 1: Check if functions exist
SELECT routine_name, routine_type 
FROM information_schema.routines 
WHERE routine_name IN ('list_friends', 'list_incoming_requests', 'send_friend_request', 'respond_friend_request')
AND routine_schema = 'public';

-- Test 2: Check if tables exist
SELECT table_name 
FROM information_schema.tables 
WHERE table_name IN ('friend_requests', 'friend_edges')
AND table_schema = 'public';

-- Test 3: Test list_friends function (should return empty if no friends)
SELECT 'Testing list_friends' as test;
SELECT * FROM public.list_friends();

-- Test 4: Test list_incoming_requests function (should return empty if no requests)
SELECT 'Testing list_incoming_requests' as test;
SELECT * FROM public.list_incoming_requests();

-- Test 5: Check current user
SELECT 'Current user ID' as test, auth.uid() as user_id;


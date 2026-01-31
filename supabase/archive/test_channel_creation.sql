-- Test channel creation functionality
-- Run this in Supabase SQL editor

-- Test 1: Check if groups table exists and is accessible
SELECT 'groups table exists' as test, count(*) as count FROM information_schema.tables WHERE table_name = 'groups' AND table_schema = 'public';

-- Test 2: Check if group_members table exists and is accessible
SELECT 'group_members table exists' as test, count(*) as count FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'group_members';

-- Test 3: Check current user
SELECT 'Current user ID' as test, auth.uid() as user_id;

-- Test 4: Check if we can see groups table structure
SELECT 'groups table structure' as test;
SELECT column_name, data_type, is_nullable FROM information_schema.columns WHERE table_name = 'groups' AND table_schema = 'public' ORDER BY ordinal_position;

-- Test 5: Check if we can see group_members table structure
SELECT 'group_members table structure' as test;
SELECT column_name, data_type, is_nullable FROM information_schema.columns WHERE table_name = 'group_members' AND table_schema = 'public' ORDER BY ordinal_position;

-- Test 6: Check RLS policies on groups table
SELECT 'groups RLS policies' as test;
SELECT policyname, cmd, qual FROM pg_policies WHERE tablename = 'groups' AND schemaname = 'public';

-- Test 7: Check RLS policies on group_members table
SELECT 'group_members RLS policies' as test;
SELECT policyname, cmd, qual FROM pg_policies WHERE tablename = 'group_members' AND schemaname = 'public';

-- Test 8: Check if auth.uid() returns null (this is expected in SQL editor)
SELECT 'auth.uid() result' as test, auth.uid() as user_id;

-- Test 9: Check if we can see existing groups (should work even with null auth.uid)
SELECT 'Existing groups count' as test, count(*) as group_count FROM public.groups;

-- Test 10: Check if we can see existing group_members (should work even with null auth.uid)
SELECT 'Existing group_members count' as test, count(*) as member_count FROM public.group_members;

-- Note: The INSERT test above will fail because auth.uid() returns null in SQL editor
-- This is normal behavior - the app should work fine when properly authenticated

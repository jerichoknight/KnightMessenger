-- Check if the schema has been applied correctly
-- Run this in Supabase SQL Editor to verify the current state

-- Check if RLS is enabled
SELECT schemaname, tablename, rowsecurity 
FROM pg_tables 
WHERE schemaname = 'public' 
AND tablename IN ('profiles', 'groups', 'group_members', 'messages', 'read_receipts');

-- Check existing policies
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
FROM pg_policies 
WHERE schemaname = 'public'
ORDER BY tablename, policyname;

-- Check if the problematic function still exists
SELECT proname, prosrc 
FROM pg_proc 
WHERE proname = 'is_group_member';

-- Test basic insert (this should work if schema is correct)
SELECT 'Testing basic insert...' as test;

-- Try to insert a test group (this will fail if RLS is wrong)
INSERT INTO public.groups (name, description, created_by) 
VALUES ('Test Group', 'Test Description', auth.uid())
RETURNING id, name;


-- Simple test without auth.uid() dependency
-- Run this in Supabase SQL Editor

-- Test 1: Check if we can query groups
SELECT COUNT(*) as total_groups FROM public.groups;

-- Test 2: Check if we can query group_members
SELECT COUNT(*) as total_members FROM public.group_members;

-- Test 3: Check if we can query messages
SELECT COUNT(*) as total_messages FROM public.messages;

-- Test 4: Check if we can query profiles
SELECT COUNT(*) as total_profiles FROM public.profiles;

-- Test 5: Show some sample data
SELECT id, name, created_by FROM public.groups LIMIT 5;

-- Test 6: Check if functions exist
SELECT proname, proargnames 
FROM pg_proc 
WHERE proname IN ('add_member_by_email', 'list_friends', 'search_users')
AND pronamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');

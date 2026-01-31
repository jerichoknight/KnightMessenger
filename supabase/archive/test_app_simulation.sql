-- Test what the application is trying to do
-- Run this in Supabase SQL Editor

-- First, let's see what users exist
SELECT id, email FROM auth.users LIMIT 5;

-- Check if there are any existing groups
SELECT id, name, created_by FROM public.groups LIMIT 5;

-- Check if there are any existing group members
SELECT group_id, user_id, role FROM public.group_members LIMIT 5;

-- Check if there are any existing profiles
SELECT id, full_name FROM public.profiles LIMIT 5;

-- Test if we can insert a group with a specific user ID (replace with actual user ID)
-- This will fail if you don't have a real user ID, but it will show us the error
SELECT 'Testing group insert with fake user ID...' as test;

-- Try to insert a group (this will likely fail, but we'll see the error)
INSERT INTO public.groups (name, description, created_by) 
VALUES ('Test Group', 'Test Description', '00000000-0000-0000-0000-000000000000'::uuid)
RETURNING id, name, created_by;


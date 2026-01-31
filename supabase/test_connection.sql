-- Test connection and basic functionality
-- Run this in Supabase SQL Editor to test if the database is working

-- Test 1: Check if we can insert into groups table
INSERT INTO public.groups (name, description, created_by) 
VALUES ('Test Group', 'Test Description', auth.uid())
RETURNING id, name;

-- Test 2: Check if we can insert into group_members table
-- (This will use the group ID from the previous insert)
INSERT INTO public.group_members (group_id, user_id, role)
SELECT id, auth.uid(), 'admin'
FROM public.groups 
WHERE name = 'Test Group'
RETURNING group_id, user_id, role;

-- Test 3: Check if we can query groups
SELECT * FROM public.groups WHERE created_by = auth.uid();

-- Test 4: Check if we can query group_members
SELECT * FROM public.group_members WHERE user_id = auth.uid();


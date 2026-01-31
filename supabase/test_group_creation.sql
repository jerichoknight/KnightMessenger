-- Test group creation functionality
-- Run this in Supabase SQL Editor to test if group creation works

-- Test 1: Create a test group
INSERT INTO public.groups (name, description, created_by) 
VALUES ('Test Channel', 'Test Description', auth.uid())
RETURNING id, name, created_by;

-- Test 2: Add current user as member
INSERT INTO public.group_members (group_id, user_id, role)
SELECT id, auth.uid(), 'admin'
FROM public.groups 
WHERE name = 'Test Channel' AND created_by = auth.uid()
RETURNING group_id, user_id, role;

-- Test 3: Verify the group was created and user is a member
SELECT g.id, g.name, g.created_by, gm.user_id, gm.role
FROM public.groups g
LEFT JOIN public.group_members gm ON g.id = gm.group_id
WHERE g.name = 'Test Channel' AND g.created_by = auth.uid();

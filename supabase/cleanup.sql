-- Cleanup script to remove old policies and functions before applying new schema
-- Run this first, then run schema_fixed.sql

-- Drop the problematic function
DROP FUNCTION IF EXISTS public.is_group_member(uuid);

-- Drop all existing policies
DROP POLICY IF EXISTS "Groups are viewable by members or creator" ON public.groups;
DROP POLICY IF EXISTS "Groups can be inserted by authenticated" ON public.groups;
DROP POLICY IF EXISTS "Group updates only by admins" ON public.groups;
DROP POLICY IF EXISTS "Group members are viewable by members" ON public.group_members;
DROP POLICY IF EXISTS "Admins can add members" ON public.group_members;
DROP POLICY IF EXISTS "Admins can remove members" ON public.group_members;
DROP POLICY IF EXISTS "Messages viewable by members" ON public.messages;
DROP POLICY IF EXISTS "Members can send messages" ON public.messages;
DROP POLICY IF EXISTS "Authors or admins can edit messages" ON public.messages;
DROP POLICY IF EXISTS "Authors or admins can delete messages" ON public.messages;
DROP POLICY IF EXISTS "Read receipts viewable by members" ON public.read_receipts;
DROP POLICY IF EXISTS "Users can insert their own read receipts" ON public.read_receipts;
DROP POLICY IF EXISTS "Users can update their own read receipts" ON public.read_receipts;

-- Drop any other policies that might exist
DROP POLICY IF EXISTS "Members see read receipts" ON public.read_receipts;
DROP POLICY IF EXISTS "Users insert their own receipts" ON public.read_receipts;
DROP POLICY IF EXISTS "Users update their own receipts" ON public.read_receipts;

-- Drop triggers
DROP TRIGGER IF EXISTS set_group_creator_before ON public.groups;

-- Drop functions
DROP FUNCTION IF EXISTS public.set_group_creator();
DROP FUNCTION IF EXISTS public.add_member_by_email(uuid, text, text);

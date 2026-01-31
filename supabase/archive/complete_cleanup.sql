-- COMPLETE CLEANUP - Drops ALL policies and functions with CASCADE
-- Run this FIRST in Supabase SQL editor

-- Disable RLS on all tables first
ALTER TABLE public.profiles DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.groups DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.group_members DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages DISABLE ROW LEVEL SECURITY;
ALTER TABLE public.read_receipts DISABLE ROW LEVEL SECURITY;

-- Drop ALL policies (including ones we might not know about)
-- This will drop any policy that exists, regardless of name
DO $$ 
DECLARE
    r RECORD;
BEGIN
    -- Drop all policies on profiles
    FOR r IN (SELECT policyname FROM pg_policies WHERE tablename = 'profiles' AND schemaname = 'public') LOOP
        EXECUTE 'DROP POLICY IF EXISTS "' || r.policyname || '" ON public.profiles';
    END LOOP;
    
    -- Drop all policies on groups
    FOR r IN (SELECT policyname FROM pg_policies WHERE tablename = 'groups' AND schemaname = 'public') LOOP
        EXECUTE 'DROP POLICY IF EXISTS "' || r.policyname || '" ON public.groups';
    END LOOP;
    
    -- Drop all policies on group_members
    FOR r IN (SELECT policyname FROM pg_policies WHERE tablename = 'group_members' AND schemaname = 'public') LOOP
        EXECUTE 'DROP POLICY IF EXISTS "' || r.policyname || '" ON public.group_members';
    END LOOP;
    
    -- Drop all policies on messages
    FOR r IN (SELECT policyname FROM pg_policies WHERE tablename = 'messages' AND schemaname = 'public') LOOP
        EXECUTE 'DROP POLICY IF EXISTS "' || r.policyname || '" ON public.messages';
    END LOOP;
    
    -- Drop all policies on read_receipts
    FOR r IN (SELECT policyname FROM pg_policies WHERE tablename = 'read_receipts' AND schemaname = 'public') LOOP
        EXECUTE 'DROP POLICY IF EXISTS "' || r.policyname || '" ON public.read_receipts';
    END LOOP;
END $$;

-- Drop all functions with CASCADE to handle dependencies
DROP FUNCTION IF EXISTS public.is_group_member(uuid) CASCADE;
DROP FUNCTION IF EXISTS public.add_member_by_email(uuid, text, text) CASCADE;
DROP FUNCTION IF EXISTS public.set_group_creator() CASCADE;

-- Drop all triggers
DROP TRIGGER IF EXISTS set_group_creator_before ON public.groups;

-- Now we can safely run the no-recursion schema

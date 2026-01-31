-- Test delete permissions for the current user
-- Run this in Supabase SQL Editor to check if you can delete from tables

-- Test if you can select from messages table
SELECT COUNT(*) as message_count FROM messages LIMIT 1;

-- Test if you can select from channel_members table  
SELECT COUNT(*) as member_count FROM channel_members LIMIT 1;

-- Test if you can select from channels table
SELECT COUNT(*) as channel_count FROM channels LIMIT 1;

-- If any of these fail, there might be RLS (Row Level Security) issues
-- The user might not have permission to delete from these tables




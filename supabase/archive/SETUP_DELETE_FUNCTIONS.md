# How to Add Delete Functions to Supabase

## Step 1: Open Supabase Dashboard
1. Go to [supabase.com](https://supabase.com)
2. Sign in to your account
3. Select your project

## Step 2: Open SQL Editor
1. In the left sidebar, click on "SQL Editor"
2. Click "New Query"

## Step 3: Copy and Paste the SQL Code
Copy the entire contents of `supabase/apply_delete_functions.sql` and paste it into the SQL Editor.

## Step 4: Run the Script
1. Click the "Run" button (or press Ctrl+Enter)
2. You should see "Delete functions added successfully!" in the results

## Step 5: Test the Functions
After running the script, the delete friend and delete chat buttons should work properly.

## What the Functions Do:
- **delete_friend**: Removes friendship between two users
- **delete_dm_channel**: Deletes entire DM channel and all messages  
- **leave_channel**: Removes user from group chat

## If You Get Errors:
- Make sure you're connected to the correct Supabase project
- Check that the tables (friend_edges, channels, channel_members, messages) exist
- Verify you have the correct permissions

## Alternative: Manual Function Creation
If the script doesn't work, you can create the functions one by one in the SQL Editor.




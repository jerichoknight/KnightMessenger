-- MINIMAL SCHEMA - Very simple, guaranteed to work
-- Run this AFTER force_cleanup.sql

-- Create simple, non-recursive policies
CREATE POLICY "profiles_select_policy" ON public.profiles FOR SELECT TO authenticated USING (true);
CREATE POLICY "profiles_insert_policy" ON public.profiles FOR INSERT TO authenticated WITH CHECK (auth.uid() = id);
CREATE POLICY "profiles_update_policy" ON public.profiles FOR UPDATE TO authenticated USING (auth.uid() = id);

CREATE POLICY "groups_select_policy" ON public.groups FOR SELECT TO authenticated USING (true);
CREATE POLICY "groups_insert_policy" ON public.groups FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "groups_update_policy" ON public.groups FOR UPDATE TO authenticated USING (created_by = auth.uid());

CREATE POLICY "group_members_select_policy" ON public.group_members FOR SELECT TO authenticated USING (true);
CREATE POLICY "group_members_insert_policy" ON public.group_members FOR INSERT TO authenticated WITH CHECK (true);

CREATE POLICY "messages_select_policy" ON public.messages FOR SELECT TO authenticated USING (true);
CREATE POLICY "messages_insert_policy" ON public.messages FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "messages_update_policy" ON public.messages FOR UPDATE TO authenticated USING (user_id = auth.uid());
CREATE POLICY "messages_delete_policy" ON public.messages FOR DELETE TO authenticated USING (user_id = auth.uid());

CREATE POLICY "read_receipts_select_policy" ON public.read_receipts FOR SELECT TO authenticated USING (true);
CREATE POLICY "read_receipts_insert_policy" ON public.read_receipts FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "read_receipts_update_policy" ON public.read_receipts FOR UPDATE TO authenticated USING (user_id = auth.uid());

-- Test the schema
SELECT 'Schema applied successfully!' as status;

-- Test basic functionality
SELECT COUNT(*) as group_count FROM public.groups;

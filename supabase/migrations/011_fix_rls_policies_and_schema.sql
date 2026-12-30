-- Complete profile data left nullable by earlier schema versions.
UPDATE public.profiles
SET username = LOWER(SPLIT_PART(email, '@', 1))
WHERE username IS NULL;

ALTER TABLE public.profiles
  ALTER COLUMN username SET NOT NULL;

-- Replace earlier overlapping policies with one member-aware policy set.
DO $$
DECLARE
  policy_record RECORD;
BEGIN
  FOR policy_record IN
    SELECT schemaname, tablename, policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = ANY (ARRAY[
        'profiles',
        'adventures',
        'adventure_members',
        'timeline_entries',
        'npcs',
        'adventure_players',
        'npc_appearances',
        'character_mentions',
        'regions',
        'points_of_interest',
        'tasks',
        'region_mentions',
        'chapters',
        'characters',
        'sub_regions',
        'region_appearances'
      ])
  LOOP
    EXECUTE format(
      'DROP POLICY %I ON %I.%I',
      policy_record.policyname,
      policy_record.schemaname,
      policy_record.tablename
    );
  END LOOP;
END
$$;

CREATE OR REPLACE FUNCTION public.can_access_adventure(target_adventure_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.adventures a
    WHERE a.id = target_adventure_id
      AND (
        a.creator_id = (SELECT auth.uid())
        OR EXISTS (
          SELECT 1
          FROM public.adventure_members am
          WHERE am.adventure_id = a.id
            AND am.profile_id = (SELECT auth.uid())
        )
      )
  );
$$;

CREATE OR REPLACE FUNCTION public.can_edit_adventure(target_adventure_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.adventures a
    WHERE a.id = target_adventure_id
      AND (
        a.creator_id = (SELECT auth.uid())
        OR EXISTS (
          SELECT 1
          FROM public.adventure_members am
          WHERE am.adventure_id = a.id
            AND am.profile_id = (SELECT auth.uid())
            AND am.role IN ('creator', 'editor')
        )
      )
  );
$$;

REVOKE ALL ON FUNCTION public.can_access_adventure(UUID) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.can_edit_adventure(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.can_access_adventure(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION public.can_edit_adventure(UUID) TO authenticated;

CREATE POLICY "profiles_access_own" ON public.profiles
  FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = id)
  WITH CHECK ((SELECT auth.uid()) = id);

CREATE POLICY "adventures_select_access" ON public.adventures
  FOR SELECT TO authenticated
  USING (public.can_access_adventure(id));

CREATE POLICY "adventures_insert_creator" ON public.adventures
  FOR INSERT TO authenticated
  WITH CHECK (creator_id = (SELECT auth.uid()));

CREATE POLICY "adventures_update_editors" ON public.adventures
  FOR UPDATE TO authenticated
  USING (public.can_edit_adventure(id))
  WITH CHECK (public.can_edit_adventure(id));

CREATE POLICY "adventures_delete_creator" ON public.adventures
  FOR DELETE TO authenticated
  USING (creator_id = (SELECT auth.uid()));

CREATE POLICY "adventure_members_select_access" ON public.adventure_members
  FOR SELECT TO authenticated
  USING (public.can_access_adventure(adventure_id));

CREATE POLICY "adventure_members_insert_editors" ON public.adventure_members
  FOR INSERT TO authenticated
  WITH CHECK (public.can_edit_adventure(adventure_id));

CREATE POLICY "adventure_members_update_editors" ON public.adventure_members
  FOR UPDATE TO authenticated
  USING (public.can_edit_adventure(adventure_id))
  WITH CHECK (public.can_edit_adventure(adventure_id));

CREATE POLICY "adventure_members_delete_editors" ON public.adventure_members
  FOR DELETE TO authenticated
  USING (public.can_edit_adventure(adventure_id));

DO $$
DECLARE
  resource_table TEXT;
BEGIN
  FOREACH resource_table IN ARRAY ARRAY[
    'timeline_entries',
    'npcs',
    'adventure_players',
    'tasks',
    'chapters',
    'characters',
    'regions'
  ]
  LOOP
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR SELECT TO authenticated USING (public.can_access_adventure(adventure_id))',
      resource_table || '_select_access',
      resource_table
    );
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR INSERT TO authenticated WITH CHECK (public.can_edit_adventure(adventure_id))',
      resource_table || '_insert_editors',
      resource_table
    );
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR UPDATE TO authenticated USING (public.can_edit_adventure(adventure_id)) WITH CHECK (public.can_edit_adventure(adventure_id))',
      resource_table || '_update_editors',
      resource_table
    );
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR DELETE TO authenticated USING (public.can_edit_adventure(adventure_id))',
      resource_table || '_delete_editors',
      resource_table
    );
  END LOOP;
END
$$;

CREATE POLICY "npc_appearances_select_access" ON public.npc_appearances
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.npcs n
      WHERE n.id = npc_appearances.npc_id
        AND public.can_access_adventure(n.adventure_id)
    )
  );

CREATE POLICY "npc_appearances_insert_editors" ON public.npc_appearances
  FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.npcs n
      WHERE n.id = npc_appearances.npc_id
        AND public.can_edit_adventure(n.adventure_id)
    )
  );

CREATE POLICY "npc_appearances_update_editors" ON public.npc_appearances
  FOR UPDATE TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.npcs n
      WHERE n.id = npc_appearances.npc_id
        AND public.can_edit_adventure(n.adventure_id)
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.npcs n
      WHERE n.id = npc_appearances.npc_id
        AND public.can_edit_adventure(n.adventure_id)
    )
  );

CREATE POLICY "npc_appearances_delete_editors" ON public.npc_appearances
  FOR DELETE TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.npcs n
      WHERE n.id = npc_appearances.npc_id
        AND public.can_edit_adventure(n.adventure_id)
    )
  );

CREATE POLICY "character_mentions_select_access" ON public.character_mentions
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = character_mentions.task_id
        AND public.can_access_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = character_mentions.timeline_entry_id
        AND public.can_access_adventure(te.adventure_id)
    )
  );

CREATE POLICY "character_mentions_insert_editors" ON public.character_mentions
  FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = character_mentions.task_id
        AND public.can_edit_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = character_mentions.timeline_entry_id
        AND public.can_edit_adventure(te.adventure_id)
    )
  );

CREATE POLICY "character_mentions_update_editors" ON public.character_mentions
  FOR UPDATE TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = character_mentions.task_id
        AND public.can_edit_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = character_mentions.timeline_entry_id
        AND public.can_edit_adventure(te.adventure_id)
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = character_mentions.task_id
        AND public.can_edit_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = character_mentions.timeline_entry_id
        AND public.can_edit_adventure(te.adventure_id)
    )
  );

CREATE POLICY "character_mentions_delete_editors" ON public.character_mentions
  FOR DELETE TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = character_mentions.task_id
        AND public.can_edit_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = character_mentions.timeline_entry_id
        AND public.can_edit_adventure(te.adventure_id)
    )
  );

CREATE POLICY "region_mentions_select_access" ON public.region_mentions
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = region_mentions.task_id
        AND public.can_access_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = region_mentions.timeline_entry_id
        AND public.can_access_adventure(te.adventure_id)
    )
  );

CREATE POLICY "region_mentions_insert_editors" ON public.region_mentions
  FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = region_mentions.task_id
        AND public.can_edit_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = region_mentions.timeline_entry_id
        AND public.can_edit_adventure(te.adventure_id)
    )
  );

CREATE POLICY "region_mentions_update_editors" ON public.region_mentions
  FOR UPDATE TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = region_mentions.task_id
        AND public.can_edit_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = region_mentions.timeline_entry_id
        AND public.can_edit_adventure(te.adventure_id)
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = region_mentions.task_id
        AND public.can_edit_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = region_mentions.timeline_entry_id
        AND public.can_edit_adventure(te.adventure_id)
    )
  );

CREATE POLICY "region_mentions_delete_editors" ON public.region_mentions
  FOR DELETE TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.tasks t
      WHERE t.id = region_mentions.task_id
        AND public.can_edit_adventure(t.adventure_id)
    )
    OR EXISTS (
      SELECT 1
      FROM public.timeline_entries te
      WHERE te.id = region_mentions.timeline_entry_id
        AND public.can_edit_adventure(te.adventure_id)
    )
  );

DO $$
DECLARE
  region_child_table TEXT;
BEGIN
  FOREACH region_child_table IN ARRAY ARRAY[
    'points_of_interest',
    'sub_regions',
    'region_appearances'
  ]
  LOOP
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.regions r WHERE r.id = region_id AND public.can_access_adventure(r.adventure_id)))',
      region_child_table || '_select_access',
      region_child_table
    );
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR INSERT TO authenticated WITH CHECK (EXISTS (SELECT 1 FROM public.regions r WHERE r.id = region_id AND public.can_edit_adventure(r.adventure_id)))',
      region_child_table || '_insert_editors',
      region_child_table
    );
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR UPDATE TO authenticated USING (EXISTS (SELECT 1 FROM public.regions r WHERE r.id = region_id AND public.can_edit_adventure(r.adventure_id))) WITH CHECK (EXISTS (SELECT 1 FROM public.regions r WHERE r.id = region_id AND public.can_edit_adventure(r.adventure_id)))',
      region_child_table || '_update_editors',
      region_child_table
    );
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR DELETE TO authenticated USING (EXISTS (SELECT 1 FROM public.regions r WHERE r.id = region_id AND public.can_edit_adventure(r.adventure_id)))',
      region_child_table || '_delete_editors',
      region_child_table
    );
  END LOOP;
END
$$;

CREATE INDEX IF NOT EXISTS idx_adventure_members_profile_id
  ON public.adventure_members(profile_id);
CREATE INDEX IF NOT EXISTS idx_adventure_members_adventure_id
  ON public.adventure_members(adventure_id);
CREATE INDEX IF NOT EXISTS idx_adventures_creator_id
  ON public.adventures(creator_id);
CREATE INDEX IF NOT EXISTS idx_timeline_entries_adventure_id
  ON public.timeline_entries(adventure_id);
CREATE INDEX IF NOT EXISTS idx_npcs_adventure_id
  ON public.npcs(adventure_id);
CREATE INDEX IF NOT EXISTS idx_adventure_players_adventure_id
  ON public.adventure_players(adventure_id);

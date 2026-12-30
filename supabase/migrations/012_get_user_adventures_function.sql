CREATE OR REPLACE FUNCTION public.get_user_adventures(user_id UUID)
RETURNS TABLE (
  id UUID,
  title TEXT,
  description TEXT,
  creator_id UUID,
  created_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ,
  user_role TEXT
)
SECURITY DEFINER
SET search_path = public
LANGUAGE SQL
AS $$
  SELECT
    a.id,
    a.title,
    a.description,
    a.creator_id,
    a.created_at,
    a.updated_at,
    COALESCE(am.role, 'none') AS user_role
  FROM public.adventures a
  LEFT JOIN public.adventure_members am
    ON a.id = am.adventure_id
    AND am.profile_id = user_id
  WHERE user_id = (SELECT auth.uid())
    AND (a.creator_id = user_id OR am.profile_id = user_id);
$$;

-- Add chapter association to timeline entries.
ALTER TABLE public.timeline_entries
  ADD COLUMN IF NOT EXISTS chapter_id UUID REFERENCES public.chapters(id) ON DELETE SET NULL;

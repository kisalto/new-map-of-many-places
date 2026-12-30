-- Create chapters table (for organizing timeline entries)
CREATE TABLE IF NOT EXISTS public.chapters (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  adventure_id UUID NOT NULL REFERENCES public.adventures(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  status TEXT DEFAULT 'in_progress' CHECK (status IN ('not_started', 'in_progress', 'completed')),
  order_index INTEGER NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create characters table (NPCs and important characters)
CREATE TABLE IF NOT EXISTS public.characters (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  adventure_id UUID NOT NULL REFERENCES public.adventures(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  short_description TEXT,
  history TEXT,
  image_url TEXT,
  character_type TEXT NOT NULL DEFAULT 'npc'
    CHECK (character_type IN ('player', 'npc', 'ally', 'enemy', 'neutral')),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Add the newer descriptive field to the regions table created earlier.
ALTER TABLE public.regions
  ADD COLUMN IF NOT EXISTS short_description TEXT;

-- Create subregions table (places within regions)
CREATE TABLE IF NOT EXISTS public.sub_regions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  region_id UUID NOT NULL REFERENCES public.regions(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  image_url TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.tasks
  ADD CONSTRAINT tasks_chapter_id_fkey
  FOREIGN KEY (chapter_id) REFERENCES public.chapters(id) ON DELETE CASCADE;

-- Enable Row Level Security
ALTER TABLE public.chapters ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.characters ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.regions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sub_regions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.character_mentions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.region_mentions ENABLE ROW LEVEL SECURITY;

-- Drop existing policies before creating new ones to avoid "already exists" errors

-- Drop existing policies for chapters
DROP POLICY IF EXISTS "chapters_select_own" ON public.chapters;
DROP POLICY IF EXISTS "chapters_insert_own" ON public.chapters;
DROP POLICY IF EXISTS "chapters_update_own" ON public.chapters;
DROP POLICY IF EXISTS "chapters_delete_own" ON public.chapters;

-- RLS Policies for chapters
CREATE POLICY "chapters_select_own" ON public.chapters FOR SELECT 
  USING (EXISTS (SELECT 1 FROM public.adventures WHERE adventures.id = chapters.adventure_id AND adventures.creator_id = auth.uid()));
CREATE POLICY "chapters_insert_own" ON public.chapters FOR INSERT 
  WITH CHECK (EXISTS (SELECT 1 FROM public.adventures WHERE adventures.id = chapters.adventure_id AND adventures.creator_id = auth.uid()));
CREATE POLICY "chapters_update_own" ON public.chapters FOR UPDATE 
  USING (EXISTS (SELECT 1 FROM public.adventures WHERE adventures.id = chapters.adventure_id AND adventures.creator_id = auth.uid()));
CREATE POLICY "chapters_delete_own" ON public.chapters FOR DELETE 
  USING (EXISTS (SELECT 1 FROM public.adventures WHERE adventures.id = chapters.adventure_id AND adventures.creator_id = auth.uid()));

-- Drop existing policies for characters
DROP POLICY IF EXISTS "characters_select_own" ON public.characters;
DROP POLICY IF EXISTS "characters_insert_own" ON public.characters;
DROP POLICY IF EXISTS "characters_update_own" ON public.characters;
DROP POLICY IF EXISTS "characters_delete_own" ON public.characters;

-- RLS Policies for characters
CREATE POLICY "characters_select_own" ON public.characters FOR SELECT 
  USING (EXISTS (SELECT 1 FROM public.adventures WHERE adventures.id = characters.adventure_id AND adventures.creator_id = auth.uid()));
CREATE POLICY "characters_insert_own" ON public.characters FOR INSERT 
  WITH CHECK (EXISTS (SELECT 1 FROM public.adventures WHERE adventures.id = characters.adventure_id AND adventures.creator_id = auth.uid()));
CREATE POLICY "characters_update_own" ON public.characters FOR UPDATE 
  USING (EXISTS (SELECT 1 FROM public.adventures WHERE adventures.id = characters.adventure_id AND adventures.creator_id = auth.uid()));
CREATE POLICY "characters_delete_own" ON public.characters FOR DELETE 
  USING (EXISTS (SELECT 1 FROM public.adventures WHERE adventures.id = characters.adventure_id AND adventures.creator_id = auth.uid()));

-- Policies are consolidated in the final RLS migration.

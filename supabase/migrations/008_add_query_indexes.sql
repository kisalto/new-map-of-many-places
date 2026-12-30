-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_tasks_chapter_id ON tasks(chapter_id);
CREATE INDEX IF NOT EXISTS idx_tasks_adventure_id ON tasks(adventure_id);
CREATE INDEX IF NOT EXISTS idx_characters_adventure_id ON characters(adventure_id);
CREATE INDEX IF NOT EXISTS idx_sub_regions_region_id ON sub_regions(region_id);
CREATE INDEX IF NOT EXISTS idx_character_mentions_task_id ON character_mentions(task_id);
CREATE INDEX IF NOT EXISTS idx_region_mentions_task_id ON region_mentions(task_id);

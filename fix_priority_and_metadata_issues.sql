-- Fix priority constraint and metadata column issues
-- Run this script in your Supabase SQL Editor

-- 1. Fix the tasks priority constraint to accept both formats
-- First, drop the existing constraint if it exists
ALTER TABLE tasks DROP CONSTRAINT IF EXISTS tasks_priority_check;

-- Add a new constraint that accepts both lowercase and capitalized values
ALTER TABLE tasks ADD CONSTRAINT tasks_priority_check 
  CHECK (priority IN ('low', 'medium', 'high', 'urgent', 'Low', 'Medium', 'High', 'Urgent'));

-- 2. Add missing metadata column to chat_messages table
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS metadata jsonb DEFAULT '{}';

-- 3. Create index for metadata column for better performance
CREATE INDEX IF NOT EXISTS idx_chat_messages_metadata ON chat_messages USING gin(metadata);

-- 4. Update existing tasks to normalize priority values (optional)
UPDATE tasks SET priority = LOWER(priority) WHERE priority IN ('Low', 'Medium', 'High', 'Urgent');

-- 5. Verify the changes
SELECT 
  'tasks_priority_check' as constraint_name,
  conname,
  pg_get_constraintdef(oid) as definition
FROM pg_constraint 
WHERE conname = 'tasks_priority_check';

-- Check if metadata column exists
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'chat_messages' AND column_name = 'metadata';
-- Fix chat system issues: constraint violations and missing columns
-- This addresses the 400 Bad Request errors for chat_typing_indicators and chat_messages

-- First, let's update the chat_messages table to support all required fields
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS content text;
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS reply_to uuid REFERENCES chat_messages(id);
ALTER TABLE chat_messages ADD COLUMN IF NOT EXISTS metadata jsonb;

-- Update the message_type constraint to include 'text' as a valid value
ALTER TABLE chat_messages DROP CONSTRAINT IF EXISTS chat_messages_message_type_check;
ALTER TABLE chat_messages ADD CONSTRAINT chat_messages_message_type_check 
  CHECK (message_type IN ('message', 'system', 'text'));

-- Copy existing message content to content column if it's empty
UPDATE chat_messages SET content = message WHERE content IS NULL AND message IS NOT NULL;

-- Make content column NOT NULL after updating existing records
-- But first check if we have any records without content
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM chat_messages WHERE content IS NULL) THEN
    ALTER TABLE chat_messages ALTER COLUMN content SET NOT NULL;
  END IF;
END $$;

-- Create indexes for new columns
CREATE INDEX IF NOT EXISTS idx_chat_messages_reply_to ON chat_messages(reply_to);
CREATE INDEX IF NOT EXISTS idx_chat_messages_metadata ON chat_messages USING gin(metadata);

-- Fix the chat_typing_indicators table to ensure proper upsert support
-- The on_conflict parameter suggests we need proper unique constraints
ALTER TABLE chat_typing_indicators DROP CONSTRAINT IF EXISTS chat_typing_indicators_room_id_user_id_key;
ALTER TABLE chat_typing_indicators ADD CONSTRAINT chat_typing_indicators_room_id_user_id_key 
  UNIQUE(room_id, user_id);

-- Ensure the table has all required columns
ALTER TABLE chat_typing_indicators ADD COLUMN IF NOT EXISTS is_typing boolean DEFAULT false;
ALTER TABLE chat_typing_indicators ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT now();

-- Create or replace the function to handle typing indicator updates
CREATE OR REPLACE FUNCTION update_typing_indicator_timestamp()
RETURNS trigger AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Drop and recreate the trigger
DROP TRIGGER IF EXISTS update_typing_indicator_timestamp ON chat_typing_indicators;
CREATE TRIGGER update_typing_indicator_timestamp
  BEFORE UPDATE ON chat_typing_indicators
  FOR EACH ROW
  EXECUTE FUNCTION update_typing_indicator_timestamp();

-- Verify the tables have the correct structure
SELECT 
  table_name,
  column_name,
  data_type,
  is_nullable,
  column_default
FROM information_schema.columns 
WHERE table_schema = 'public' 
  AND table_name IN ('chat_messages', 'chat_typing_indicators')
ORDER BY table_name, ordinal_position;

-- Show constraints
SELECT 
  tc.table_name,
  tc.constraint_name,
  tc.constraint_type,
  cc.check_clause
FROM information_schema.table_constraints tc
LEFT JOIN information_schema.check_constraints cc ON tc.constraint_name = cc.constraint_name
WHERE tc.table_schema = 'public' 
  AND tc.table_name IN ('chat_messages', 'chat_typing_indicators')
ORDER BY tc.table_name, tc.constraint_name;
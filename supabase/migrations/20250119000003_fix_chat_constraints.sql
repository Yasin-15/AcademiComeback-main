-- Fix chat system constraint violations and missing columns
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
ALTER TABLE chat_typing_indicators ADD COLUMN IF NOT EXISTS started_at timestamptz;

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